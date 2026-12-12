package com.netfuse.netfuse.boost

import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.system.Os
import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.bridge.LinkTransport
import com.netfuse.netfuse.bridge.boost.BoostJobSnapshot
import com.netfuse.netfuse.bridge.boost.BoostJobStatus
import com.netfuse.netfuse.bridge.boost.HttpDownloadRequest
import com.netfuse.netfuse.net.ManagedPath
import com.netfuse.netfuse.net.SharedNetworkRuntime
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import okhttp3.Request
import java.io.File
import java.io.FileInputStream
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.channels.FileChannel
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong

/**
 * Multi-link HTTP/HTTPS range downloader with per-Network OkHttp pools,
 * Os.posix_fallocate pre-allocation, positional FileChannel.write, dynamic work-stealing,
 * straggler hedging, stall collapse, 401/403 IP-locked link fallback, and MediaStore export.
 */
class MultiLinkHttpDownloader(
    private val context: Context,
    private val httpPool: NetworkHttpPool = NetworkHttpPool(),
) : BoostHttpRunner {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val activeControllers = ConcurrentHashMap<String, ActiveHttpJob>()

    init {
        SharedNetworkRuntime.boostRatesProvider = {
            val combined = mutableMapOf<String, Pair<Double, Double>>()
            for ((k, v) in aggregateActiveLinkRates()) {
                combined[k] = v
            }
            val torRates = (BoostRuntime.torrentRunner as? TorrentBridgeManager)?.activeLinkRates()
            if (torRates != null) {
                for ((k, v) in torRates) {
                    val prev = combined[k] ?: (0.0 to 0.0)
                    combined[k] = (prev.first + v.first) to (prev.second + v.second)
                }
            }
            if (combined.isEmpty()) null else combined
        }
    }

    private class ActiveHttpJob(
        var snapshot: BoostJobSnapshot,
        val request: HttpDownloadRequest,
        val stagingFile: File,
        val onUpdate: (BoostJobSnapshot) -> Unit,
    ) {
        val paused = AtomicBoolean(false)
        val cancelled = AtomicBoolean(false)
        val excludedLinks = ConcurrentHashMap.newKeySet<String>()
        val perLinkBytes = ConcurrentHashMap<String, AtomicLong>()
        val lastSnapshotLinkBytes = ConcurrentHashMap<String, Long>()
        @Volatile var lastSnapshotNs: Long = System.nanoTime()
        val perLinkRateMbps = ConcurrentHashMap<String, Double>()
        val activeChunks = CopyOnWriteArrayList<ChunkState>()
        val pendingQueue = ArrayDeque<ChunkState>()
        val totalDownloaded = AtomicLong(0L)
        var eTagOrLastModified: String? = null
        var acceptRanges: Boolean = false
        var masterJob: Job? = null
        @Volatile var allowCellular: Boolean = request.allowCellular
    }

    override fun start(
        job: BoostJobSnapshot,
        request: HttpDownloadRequest,
        onUpdate: (BoostJobSnapshot) -> Unit,
    ) {
        val stagingDir = File(context.filesDir, "boost_staging").apply { mkdirs() }
        val safeName = sanitizeFileName(job.title)
        val stagingFile = File(stagingDir, "${job.id}_$safeName")
        val ctrl = ActiveHttpJob(job, request, stagingFile, onUpdate)
        activeControllers[job.id] = ctrl
        launchJob(ctrl, resuming = false)
    }

    override fun pause(jobId: String) {
        activeControllers[jobId]?.let { ctrl ->
            ctrl.paused.set(true)
            ctrl.masterJob?.cancel()
            ctrl.perLinkRateMbps.clear()
        }
    }

    override fun resume(job: BoostJobSnapshot, onUpdate: (BoostJobSnapshot) -> Unit) {
        val existing = activeControllers[job.id]
        if (existing != null) {
            existing.paused.set(false)
            existing.cancelled.set(false)
            existing.snapshot = job
            launchJob(existing, resuming = true)
            return
        }
        val stagingDir = File(context.filesDir, "boost_staging").apply { mkdirs() }
        val stagingFile = job.localPath?.let { File(it) }
            ?: File(stagingDir, "${job.id}_${sanitizeFileName(job.title)}")
        val req = HttpDownloadRequest(
            url = job.sourceUrl,
            fileName = job.title,
            headers = emptyMap(),
            allowCellular = job.allowCellular,
            streamMode = false,
        )
        val ctrl = ActiveHttpJob(job, req, stagingFile, onUpdate)
        activeControllers[job.id] = ctrl
        launchJob(ctrl, resuming = true)
    }

    override fun cancel(jobId: String, deleteFiles: Boolean) {
        activeControllers.remove(jobId)?.let { ctrl ->
            ctrl.cancelled.set(true)
            ctrl.masterJob?.cancel()
            if (deleteFiles) {
                runCatching { ctrl.stagingFile.delete() }
            }
        }
    }

    override fun setAllowCellular(jobId: String, allow: Boolean) {
        activeControllers[jobId]?.let { ctrl ->
            ctrl.allowCellular = allow
            if (allow) {
                val cellIds = SharedNetworkRuntime.registry.all()
                    .filter { it.transport == LinkTransport.CELLULAR }
                    .map { it.id }
                ctrl.excludedLinks.removeAll(cellIds.toSet())
                SharedNetworkRuntime.notifyTopologyUpdated()
            } else {
                val cellIds = SharedNetworkRuntime.registry.all()
                    .filter { it.transport == LinkTransport.CELLULAR }
                    .map { it.id }
                for (cid in cellIds) {
                    ctrl.excludedLinks.add(cid)
                    synchronized(ctrl.pendingQueue) {
                        ChunkScheduler.excludeLink(cid, ctrl.activeChunks, ctrl.pendingQueue)
                    }
                }
            }
        }
    }

    override fun pauseAll() {
        for (id in activeControllers.keys.toList()) {
            pause(id)
        }
    }

    private fun launchJob(ctrl: ActiveHttpJob, resuming: Boolean) {
        ctrl.masterJob?.cancel()
        ctrl.masterJob = scope.launch {
            try {
                val url = ctrl.request.url.trim()
                if (!url.startsWith("http://", true) && !url.startsWith("https://", true)) {
                    failJob(ctrl, "BST-001")
                    return@launch
                }
                val paths = permittedPaths(ctrl).sortedByDescending { it.downMbps }
                if (paths.isEmpty()) {
                    failJob(ctrl, "NET-001")
                    return@launch
                }

                val probe = paths.firstNotNullOfOrNull { probeRemote(url, ctrl.request.headers, it) }
                if (probe == null) {
                    failJob(ctrl, "BST-002")
                    return@launch
                }
                if (probe.statusCode in 400..599) {
                    failJob(ctrl, "BST-002")
                    return@launch
                }

                ctrl.acceptRanges = probe.acceptRanges && probe.totalBytes > 0L
                ctrl.eTagOrLastModified = probe.eTag
                val totalBytes = probe.totalBytes

                val raf = RandomAccessFile(ctrl.stagingFile, "rw")
                try {
                    if (totalBytes > 0L && (!resuming || raf.length() != totalBytes)) {
                        preallocate(raf, totalBytes)
                    }
                    val channel = raf.channel
                    if (resuming && ctrl.snapshot.downloadedBytes in 1 until totalBytes && ctrl.acceptRanges) {
                        // Continue remaining bytes cleanly on resume
                        val remStart = ChunkScheduler.align4k(ctrl.snapshot.downloadedBytes)
                        ctrl.totalDownloaded.set(remStart)
                        val weights = paths.map { LinkWeight(it.id, it.downMbps.coerceAtLeast(10.0)) }
                        val remChunks = ChunkScheduler.planWeightedWorkQueue(
                            totalBytes = totalBytes - remStart,
                            acceptRanges = true,
                            links = weights,
                        ).map { c ->
                            ChunkState(
                                id = c.id,
                                start = remStart + c.start,
                                stopAt = remStart + c.stopAt,
                                currentOffset = remStart + c.start,
                                assignedLinkId = c.assignedLinkId,
                            )
                        }
                        synchronized(ctrl.pendingQueue) {
                            ctrl.pendingQueue.clear()
                            ctrl.pendingQueue.addAll(remChunks)
                        }
                    } else {
                        ctrl.totalDownloaded.set(0L)
                        val weights = paths.map { LinkWeight(it.id, it.downMbps.coerceAtLeast(10.0)) }
                        val initialChunks = ChunkScheduler.planWeightedWorkQueue(
                            totalBytes = totalBytes,
                            acceptRanges = ctrl.acceptRanges,
                            links = weights,
                        )
                        synchronized(ctrl.pendingQueue) {
                            ctrl.pendingQueue.clear()
                            ctrl.pendingQueue.addAll(initialChunks)
                        }
                    }

                    publishRunning(ctrl, totalBytes)

                    val activeWorkers = CopyOnWriteArrayList<Job>()
                    val activeNetsByLink = ConcurrentHashMap<String, android.net.Network>()
                    fun spawnWorkersForPaths(candidatePaths: List<ManagedPath>) {
                        for (path in candidatePaths) {
                            val net = path.network ?: continue
                            val prev = activeNetsByLink[path.id]
                            if (prev == net) continue
                            activeNetsByLink[path.id] = net
                            val workerCount = 1
                            repeat(workerCount) {
                                activeWorkers += launch {
                                    runLinkWorker(ctrl, path, channel, totalBytes)
                                }
                            }
                        }
                    }

                    val telemetryJob = launch {
                        while (isActive && !ctrl.paused.get() && !ctrl.cancelled.get()) {
                            delay(250L)
                            enforceCellularBudgets(ctrl)
                            checkStallsAndRebalance(ctrl)
                            spawnWorkersForPaths(permittedPaths(ctrl).sortedByDescending { it.downMbps })
                            publishRunning(ctrl, totalBytes)
                        }
                    }

                    val topoListener: () -> Unit = {
                        if (!ctrl.paused.get() && !ctrl.cancelled.get()) {
                            spawnWorkersForPaths(permittedPaths(ctrl).sortedByDescending { it.downMbps })
                        }
                    }
                    SharedNetworkRuntime.addTopologyListener(topoListener)
                    try {
                        spawnWorkersForPaths(paths)
                        while (true) {
                            val batch = activeWorkers.toList()
                            if (batch.all { it.isCompleted }) break
                            batch.forEach { it.join() }
                        }
                    } finally {
                        SharedNetworkRuntime.removeTopologyListener(topoListener)
                    }
                    telemetryJob.cancel()

                    if (ctrl.cancelled.get() || ctrl.paused.get()) {
                        return@launch
                    }

                    val completedAll = if (totalBytes > 0L) {
                        ctrl.totalDownloaded.get() >= totalBytes ||
                            (ctrl.activeChunks.isEmpty() && synchronized(ctrl.pendingQueue) { ctrl.pendingQueue.isEmpty() })
                    } else {
                        true
                    }

                    if (!completedAll) {
                        failJob(ctrl, "BST-002")
                        return@launch
                    }

                    channel.force(true)
                    val publicUri = exportToPublicDownloads(ctrl.stagingFile, ctrl.snapshot.title)
                    val now = System.currentTimeMillis()
                    val finalSnap = ctrl.snapshot.copyWith(
                        status = BoostJobStatus.COMPLETED,
                        localPath = ctrl.stagingFile.absolutePath,
                        publicUri = publicUri?.toString(),
                        totalBytes = if (totalBytes > 0L) totalBytes else ctrl.totalDownloaded.get(),
                        downloadedBytes = if (totalBytes > 0L) totalBytes else ctrl.totalDownloaded.get(),
                        downMbps = 0.0,
                        etaSeconds = 0,
                        linkRatesMbps = emptyMap(),
                        linkBytes = ctrl.perLinkBytes.mapValues { it.value.get() },
                        updatedAtMs = now,
                    )
                    ctrl.snapshot = finalSnap
                    ctrl.onUpdate(finalSnap)
                    activeControllers.remove(ctrl.snapshot.id)
                } finally {
                    runCatching { raf.close() }
                }
            } catch (e: Throwable) {
                if (!ctrl.paused.get() && !ctrl.cancelled.get()) {
                    failJob(ctrl, "BST-004")
                }
            }
        }
    }

    private fun runLinkWorker(
        ctrl: ActiveHttpJob,
        path: ManagedPath,
        channel: FileChannel,
        totalBytes: Long,
    ) {
        val net = path.network ?: return
        val client = httpPool.clientFor(net)
        val buf = ByteArray(64 * 1024)
        var consecutiveErrors = 0

        while (!ctrl.paused.get() && !ctrl.cancelled.get() && !ctrl.excludedLinks.contains(path.id)) {
            if (path.transport == LinkTransport.CELLULAR && (!ctrl.allowCellular || !path.isBudgetOk())) {
                ctrl.excludedLinks.add(path.id)
                break
            }
            val chunk = nextChunkForLink(ctrl, path.id) ?: break
            ctrl.activeChunks.add(chunk)
            chunk.lastProgressAtMs = System.currentTimeMillis()
            var requeued = false

            try {
                val reqBuilder = Request.Builder().url(ctrl.request.url)
                for ((k, v) in ctrl.request.headers) {
                    if (!k.isNullOrBlank() && v != null) {
                        reqBuilder.header(k, v)
                    }
                }
                if (ctrl.acceptRanges && chunk.stopAt >= chunk.start) {
                    reqBuilder.header("Range", "bytes=${chunk.currentOffset}-${chunk.stopAt}")
                    ctrl.eTagOrLastModified?.let { reqBuilder.header("If-Range", it) }
                }

                client.newCall(reqBuilder.build()).execute().use { resp ->
                    if ((resp.code == 401 || resp.code == 403) && permittedPaths(ctrl).size > 1) {
                        android.util.Log.w("NetFuseHttp", "Excluding ${path.id} after HTTP ${resp.code}")
                        ctrl.excludedLinks.add(path.id)
                        synchronized(ctrl.pendingQueue) {
                            ChunkScheduler.excludeLink(path.id, ctrl.activeChunks, ctrl.pendingQueue)
                        }
                        requeued = true
                        return
                    }
                    if (!resp.isSuccessful) {
                        consecutiveErrors++
                        android.util.Log.w("NetFuseHttp", "Worker ${path.id} HTTP ${resp.code} attempt=$consecutiveErrors")
                        requeueChunk(ctrl, chunk)
                        requeued = true
                        if (consecutiveErrors >= 5) {
                            return
                        }
                        Thread.sleep((250L * consecutiveErrors).coerceAtMost(1200L))
                        return@use
                    }

                    val body = resp.body ?: run {
                        consecutiveErrors++
                        requeueChunk(ctrl, chunk)
                        requeued = true
                        if (consecutiveErrors >= 5) return
                        return@use
                    }
                    consecutiveErrors = 0
                    val stream = body.byteStream()
                    while (!ctrl.paused.get() && !ctrl.cancelled.get() && !ctrl.excludedLinks.contains(path.id)) {
                        val remaining = if (chunk.stopAt >= 0L) {
                            chunk.stopAt - chunk.currentOffset + 1L
                        } else {
                            Long.MAX_VALUE
                        }
                        if (remaining <= 0L) break

                        val toRead = minOf(buf.size.toLong(), remaining).toInt()
                        val read = stream.read(buf, 0, toRead)
                        if (read <= 0) break

                        val writePos = chunk.currentOffset
                        val byteBuf = ByteBuffer.wrap(buf, 0, read)
                        while (byteBuf.hasRemaining()) {
                            channel.write(byteBuf, writePos + byteBuf.position())
                        }
                        chunk.currentOffset += read.toLong()
                        chunk.lastProgressAtMs = System.currentTimeMillis()

                        ctrl.totalDownloaded.addAndGet(read.toLong())
                        ctrl.perLinkBytes.computeIfAbsent(path.id) { AtomicLong(0L) }.addAndGet(read.toLong())
                        SharedNetworkRuntime.registry.recordBytes(path.id, read.toLong())
                    }
                }
            } catch (t: Throwable) {
                consecutiveErrors++
                android.util.Log.w("NetFuseHttp", "Worker ${path.id} err=${t.javaClass.simpleName} attempt=$consecutiveErrors")
                if (!ctrl.paused.get() && !ctrl.cancelled.get() && chunk.remainingBytes() > 0L && !requeued) {
                    requeueChunk(ctrl, chunk)
                    requeued = true
                }
                if (consecutiveErrors >= 5) return
                runCatching { Thread.sleep((200L * consecutiveErrors).coerceAtMost(1000L)) }
            } finally {
                ctrl.activeChunks.remove(chunk)
                if (!requeued && !ctrl.paused.get() && !ctrl.cancelled.get() && chunk.remainingBytes() > 0L && chunk.stopAt >= chunk.start) {
                    requeueChunk(ctrl, chunk)
                }
            }
        }
    }

    private fun nextChunkForLink(ctrl: ActiveHttpJob, linkId: String): ChunkState? {
        synchronized(ctrl.pendingQueue) {
            val preferred = ctrl.pendingQueue.firstOrNull { it.assignedLinkId == linkId }
            if (preferred != null) {
                ctrl.pendingQueue.remove(preferred)
                return preferred
            }
            val any = ctrl.pendingQueue.removeFirstOrNull()
            if (any != null) {
                any.assignedLinkId = linkId
                return any
            }
        }
        val stolen = ChunkScheduler.stealFromStraggler(linkId, ctrl.activeChunks)
        if (stolen != null) return stolen
        return ChunkScheduler.createHedgeTask(linkId, ctrl.activeChunks)
    }

    private fun requeueChunk(ctrl: ActiveHttpJob, chunk: ChunkState) {
        if (chunk.remainingBytes() > 0L && !chunk.hedged) {
            synchronized(ctrl.pendingQueue) {
                ctrl.pendingQueue.addLast(
                    ChunkState(
                        id = "${chunk.id}_q",
                        start = chunk.currentOffset,
                        stopAt = chunk.stopAt,
                        assignedLinkId = null,
                    ),
                )
            }
        }
    }

    private fun enforceCellularBudgets(ctrl: ActiveHttpJob) {
        for (p in SharedNetworkRuntime.registry.all()) {
            if (p.transport == LinkTransport.CELLULAR && !p.isBudgetOk() && !ctrl.excludedLinks.contains(p.id)) {
                ctrl.excludedLinks.add(p.id)
                synchronized(ctrl.pendingQueue) {
                    ChunkScheduler.excludeLink(p.id, ctrl.activeChunks, ctrl.pendingQueue)
                }
            }
        }
    }

    private fun checkStallsAndRebalance(ctrl: ActiveHttpJob) {
        val stalled = ChunkScheduler.detectStalledWorkers(ctrl.activeChunks, System.currentTimeMillis())
        for (c in stalled) {
            ctrl.activeChunks.remove(c)
            requeueChunk(ctrl, c)
        }
    }

    private fun publishRunning(ctrl: ActiveHttpJob, totalBytes: Long) {
        val nowNs = System.nanoTime()
        val dtSec = ((nowNs - ctrl.lastSnapshotNs) / 1_000_000_000.0).coerceAtLeast(0.05)
        ctrl.lastSnapshotNs = nowNs
        for ((linkId, atomicTotal) in ctrl.perLinkBytes) {
            val cur = atomicTotal.get()
            val prev = ctrl.lastSnapshotLinkBytes.put(linkId, cur) ?: 0L
            val delta = (cur - prev).coerceAtLeast(0L)
            val instMbps = (delta * 8.0) / (dtSec * 1_000_000.0)
            val prevSmoothed = ctrl.perLinkRateMbps[linkId] ?: 0.0
            ctrl.perLinkRateMbps[linkId] = prevSmoothed * 0.35 + instMbps * 0.65
        }
        val rates = ctrl.perLinkRateMbps.filterValues { it >= 0.01 }
        val downMbps = rates.values.sum()
        val dl = ctrl.totalDownloaded.get().coerceAtMost(if (totalBytes > 0L) totalBytes else Long.MAX_VALUE)
        val eta = if (totalBytes > dl && downMbps > 0.05) {
            (((totalBytes - dl) * 8.0) / (downMbps * 1_000_000.0)).toLong()
        } else {
            null
        }
        val snap = ctrl.snapshot.copyWith(
            status = BoostJobStatus.RUNNING,
            totalBytes = totalBytes,
            downloadedBytes = dl,
            downMbps = downMbps,
            etaSeconds = eta,
            linkRatesMbps = rates.mapKeys { it.key as String? }.mapValues { it.value as Double? },
            linkBytes = ctrl.perLinkBytes.mapKeys { it.key as String? }.mapValues { it.value.get() as Long? },
            updatedAtMs = System.currentTimeMillis(),
        )
        ctrl.snapshot = snap
        ctrl.onUpdate(snap)
    }

    private fun failJob(ctrl: ActiveHttpJob, code: String) {
        val snap = ctrl.snapshot.copyWith(
            status = BoostJobStatus.FAILED,
            downMbps = 0.0,
            errorCode = code,
            updatedAtMs = System.currentTimeMillis(),
        )
        ctrl.snapshot = snap
        ctrl.onUpdate(snap)
        activeControllers.remove(ctrl.snapshot.id)
    }

    private fun permittedPaths(ctrl: ActiveHttpJob): List<ManagedPath> =
        SharedNetworkRuntime.registry.all().filter { path ->
            path.network != null &&
                path.state == "ready" &&
                path.role != LinkRole.DISABLED &&
                path.isBudgetOk() &&
                !ctrl.excludedLinks.contains(path.id) &&
                (path.transport != LinkTransport.CELLULAR || ctrl.allowCellular)
        }

    private data class ProbeMeta(
        val statusCode: Int,
        val totalBytes: Long,
        val acceptRanges: Boolean,
        val eTag: String?,
    )

    private fun probeRemote(
        url: String,
        headers: Map<String?, String?>,
        path: ManagedPath,
    ): ProbeMeta? {
        val net = path.network ?: return null
        val client = httpPool.clientFor(net)
        return runCatching {
            val req = Request.Builder().url(url).head().apply {
                for ((k, v) in headers) {
                    if (!k.isNullOrBlank() && v != null) header(k, v)
                }
            }.build()
            client.newCall(req).execute().use { r ->
                val len = r.header("Content-Length")?.toLongOrNull() ?: -1L
                val accept = r.header("Accept-Ranges")?.contains("bytes", ignoreCase = true) == true
                val etag = r.header("ETag") ?: r.header("Last-Modified")
                if (len > 0L && accept) {
                    return@use ProbeMeta(r.code, len, true, etag)
                }
                // Fallback 0-0 Range probe for servers that disallow HEAD
                val rangeReq = Request.Builder().url(url).header("Range", "bytes=0-0").apply {
                    for ((k, v) in headers) {
                        if (!k.isNullOrBlank() && v != null) header(k, v)
                    }
                }.build()
                client.newCall(rangeReq).execute().use { rr ->
                    val cr = rr.header("Content-Range")
                    val total = cr?.substringAfter('/')?.toLongOrNull()
                        ?: rr.header("Content-Length")?.toLongOrNull()
                        ?: -1L
                    ProbeMeta(
                        statusCode = rr.code,
                        totalBytes = total,
                        acceptRanges = rr.code == 206 || rr.header("Accept-Ranges")?.contains("bytes", true) == true,
                        eTag = rr.header("ETag") ?: rr.header("Last-Modified") ?: etag,
                    )
                }
            }
        }.getOrNull()
    }

    private fun preallocate(raf: RandomAccessFile, totalBytes: Long) {
        try {
            Os.posix_fallocate(raf.fd, 0L, totalBytes)
        } catch (_: Throwable) {
            raf.setLength(totalBytes)
        }
    }

    private fun exportToPublicDownloads(stagingFile: File, title: String): Uri? {
        if (!stagingFile.exists()) return null
        val resolver = context.contentResolver
        val cleanName = sanitizeFileName(title)
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, cleanName)
            put(MediaStore.MediaColumns.SIZE, stagingFile.length())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/NetFuse")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        }
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: return null
        runCatching {
            resolver.openOutputStream(uri)?.use { out ->
                FileInputStream(stagingFile).use { input ->
                    input.copyTo(out, bufferSize = 64 * 1024)
                }
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val done = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
                resolver.update(uri, done, null, null)
            }
            stagingFile.delete()
        }.onFailure {
            runCatching { resolver.delete(uri, null, null) }
            return null
        }
        return uri
    }

    private fun aggregateActiveLinkRates(): Map<String, Pair<Double, Double>> {
        val out = mutableMapOf<String, Pair<Double, Double>>()
        for (ctrl in activeControllers.values) {
            for ((linkId, mbps) in ctrl.perLinkRateMbps) {
                val prev = out[linkId] ?: (0.0 to 0.0)
                out[linkId] = (prev.first + mbps) to prev.second
            }
        }
        return out
    }

    private fun sanitizeFileName(raw: String): String =
        raw.replace(Regex("[^a-zA-Z0-9._-]"), "_").take(80).ifBlank { "netfuse_download.bin" }
}

private fun BoostJobSnapshot.copyWith(
    status: BoostJobStatus = this.status,
    localPath: String? = this.localPath,
    publicUri: String? = this.publicUri,
    totalBytes: Long = this.totalBytes,
    downloadedBytes: Long = this.downloadedBytes,
    downMbps: Double = this.downMbps,
    etaSeconds: Long? = this.etaSeconds,
    linkRatesMbps: Map<String?, Double?> = this.linkRatesMbps,
    linkBytes: Map<String?, Long?> = this.linkBytes,
    errorCode: String? = this.errorCode,
    updatedAtMs: Long = this.updatedAtMs,
): BoostJobSnapshot = BoostJobSnapshot(
    id = id,
    title = title,
    kind = kind,
    status = status,
    sourceUrl = sourceUrl,
    localPath = localPath,
    publicUri = publicUri,
    streamUrl = streamUrl,
    totalBytes = totalBytes,
    downloadedBytes = downloadedBytes,
    downMbps = downMbps,
    upMbps = upMbps,
    etaSeconds = etaSeconds,
    linkRatesMbps = linkRatesMbps,
    linkBytes = linkBytes,
    allowCellular = allowCellular,
    seedOnWifi = seedOnWifi,
    keepOffline = keepOffline,
    errorCode = errorCode,
    files = files,
    createdAtMs = createdAtMs,
    updatedAtMs = updatedAtMs,
)
