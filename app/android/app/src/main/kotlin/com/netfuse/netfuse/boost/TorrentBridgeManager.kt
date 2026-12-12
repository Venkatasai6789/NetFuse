package com.netfuse.netfuse.boost

import android.content.ContentValues
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import android.util.Log
import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.bridge.LinkTransport
import com.netfuse.netfuse.bridge.boost.BoostJobKind
import com.netfuse.netfuse.bridge.boost.BoostJobSnapshot
import com.netfuse.netfuse.bridge.boost.BoostJobStatus
import com.netfuse.netfuse.bridge.boost.TorrentFileEntry
import com.netfuse.netfuse.bridge.boost.TorrentRequest
import com.netfuse.netfuse.net.DiagnosticsCollector
import com.netfuse.netfuse.net.ManagedPath
import com.netfuse.netfuse.net.SharedNetworkRuntime
import org.json.JSONArray
import org.json.JSONObject
import torrentengine.EventListener
import torrentengine.SocketBinder
import torrentengine.Torrentengine
import java.io.File
import java.io.FileInputStream
import java.net.Inet4Address
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicInteger

/**
 * Kotlin bridge to `torrentengine.aar` (Go `anacrolix/torrent`).
 * Binds Go peer/tracker/DNS sockets across all active permitted Android Networks
 * (Wi-Fi + Mobile + USB/Ethernet + Bluetooth) via [ParcelFileDescriptor.fromFd],
 * resolves DNS via [Network.getAllByName], tracks per-link rates, and manages stream cache LRU.
 */
class TorrentBridgeManager(
    private val context: Context,
) : BoostTorrentRunner {

    companion object {
        private const val TAG = "NetFuseBoost"
        private const val MAX_STREAM_CACHE_BYTES = 4L * 1024L * 1024L * 1024L // 4 GB LRU cap
    }

    private data class ActiveTorrentJob(
        var snapshot: BoostJobSnapshot,
        val request: TorrentRequest,
        val onUpdate: (BoostJobSnapshot) -> Unit,
        var allowCellular: Boolean = request.allowCellular,
        var seedOnWifi: Boolean = request.seedOnWifi,
        var keepOffline: Boolean = request.keepOffline,
        var exported: Boolean = false,
        val lastLinkBytes: ConcurrentHashMap<String, Long> = ConcurrentHashMap(),
    )

    private val jobs = ConcurrentHashMap<String, ActiveTorrentJob>()
    private val rrCounter = AtomicInteger(0)

    @Volatile
    private var engineStarted = false

    private val dataDir: File by lazy {
        File(context.filesDir, "boost_torrents").apply { mkdirs() }
    }

    private val binder = object : SocketBinder {
        override fun activeLinks(): String {
            val allowAnyCell = jobs.values.any { it.allowCellular }
            val paths = permittedPaths(allowAnyCell)
            if (paths.size <= 1) return paths.joinToString(",") { it.id }
            val minSpeed = paths.minOf { it.downMbps.coerceAtLeast(5.0) }
            val weighted = ArrayList<String>()
            for (p in paths) {
                val ratio = if (p.downMbps >= 10.0) {
                    kotlin.math.round(p.downMbps / minSpeed).toInt().coerceIn(1, 5)
                } else {
                    1
                }
                repeat(ratio) { weighted.add(p.id) }
            }
            return weighted.joinToString(",")
        }

        override fun bindFdToLink(fd: Int, linkId: String): Boolean {
            val allowAnyCell = jobs.values.any { it.allowCellular }
            val path = permittedPaths(allowAnyCell).firstOrNull { it.id == linkId } ?: return false
            val net = path.network ?: return false
            return try {
                ParcelFileDescriptor.fromFd(fd).use { dup ->
                    net.bindSocket(dup.fileDescriptor)
                }
                true
            } catch (t: Throwable) {
                Log.w(TAG, "bindFdToLink($linkId) failed: ${t.javaClass.simpleName}")
                false
            }
        }

        override fun bindFd(fd: Int, isUdp: Boolean): String {
            val allowAnyCell = jobs.values.any { it.allowCellular }
            val candidates = permittedPaths(allowAnyCell)
            if (candidates.isEmpty()) return ""
            val picked = candidates[Math.floorMod(rrCounter.getAndIncrement(), candidates.size)]
            val net = picked.network ?: return ""
            return try {
                // fromFd duplicates the fd cleanly so closing the PFD does NOT close Go's socket fd.
                ParcelFileDescriptor.fromFd(fd).use { dup ->
                    net.bindSocket(dup.fileDescriptor)
                }
                picked.id
            } catch (t: Throwable) {
                Log.w(TAG, "bindFd failed on ${picked.id}: ${t.javaClass.simpleName}")
                ""
            }
        }

        override fun resolveHost(host: String): String {
            val clean = host.trim()
            if (clean.isEmpty()) return ""
            val allowAnyCell = jobs.values.any { it.allowCellular }
            val candidates = permittedPaths(allowAnyCell)
            for (path in candidates) {
                val net = path.network ?: continue
                val ips = runCatching { net.getAllByName(clean) }.getOrNull()
                if (!ips.isNullOrEmpty()) {
                    val sorted = ips.sortedByDescending { it is Inet4Address }
                    return sorted.mapNotNull { it.hostAddress }.joinToString(",")
                }
            }
            return runCatching {
                java.net.InetAddress.getAllByName(clean)
                    .mapNotNull { it.hostAddress }
                    .joinToString(",")
            }.getOrDefault("")
        }
    }

    private val listener = object : EventListener {
        override fun onTorrentEvent(jobId: String, eventJson: String) {
            val json = runCatching { JSONObject(eventJson) }.getOrNull() ?: return
            val type = json.optString("type")
            if (type == "log") {
                val msg = json.optString("message")
                Log.w(TAG, "[$jobId] $msg")
                DiagnosticsCollector.log("INFO", TAG, "[$jobId] $msg")
                return
            }
            val ctrl = jobs[jobId] ?: return
            when (type) {
                "metadataReady" -> handleMetadataReady(ctrl, json)
                "progress" -> handleProgress(ctrl, json, completed = false)
                "completed" -> handleProgress(ctrl, json, completed = true)
                "error" -> {
                    val code = json.optString("errorCode", "BST-003")
                    val msg = json.optString("message", "")
                    Log.e(TAG, "Torrent error [$jobId] $code: $msg")
                    DiagnosticsCollector.log("ERROR", TAG, "[$jobId] $code: $msg")
                    val failed = ctrl.snapshot.copyTorrent(
                        status = BoostJobStatus.FAILED,
                        downMbps = 0.0,
                        linkRatesMbps = emptyMap(),
                        errorCode = code,
                        updatedAtMs = System.currentTimeMillis(),
                    )
                    ctrl.snapshot = failed
                    ctrl.onUpdate(failed)
                }
            }
        }
    }

    @Synchronized
    private fun ensureStarted() {
        if (engineStarted) return
        val baseUrl = Torrentengine.startEngine(dataDir.absolutePath, binder, listener)
        Log.w(TAG, "Torrentengine started at $baseUrl (dataDir=${dataDir.absolutePath})")
        engineStarted = true
        evictStreamCacheIfNeeded()
    }

    fun activeLinkRates(): Map<String, Pair<Double, Double>> {
        val out = mutableMapOf<String, Pair<Double, Double>>()
        for (ctrl in jobs.values) {
            if (ctrl.snapshot.status != BoostJobStatus.RUNNING) continue
            for ((k, v) in ctrl.snapshot.linkRatesMbps) {
                if (k != null && v != null && v > 0.0) {
                    val prev = out[k] ?: (0.0 to 0.0)
                    out[k] = (prev.first + v) to prev.second
                }
            }
        }
        return out
    }

    override fun start(
        job: BoostJobSnapshot,
        request: TorrentRequest,
        onUpdate: (BoostJobSnapshot) -> Unit,
    ) {
        runCatching {
            ensureStarted()
            val ctrl = ActiveTorrentJob(job, request, onUpdate)
            jobs[job.id] = ctrl

            var rawBytes = request.torrentBytes
            var source = request.magnetOrPath.trim()
            if (rawBytes == null && source.startsWith("content://", ignoreCase = true)) {
                rawBytes = context.contentResolver.openInputStream(Uri.parse(source))?.use { it.readBytes() }
                source = ""
            }
            Torrentengine.addMagnetOrBytes(job.id, source, rawBytes, request.streamMode)
        }.onFailure { err ->
            Log.e(TAG, "Torrent start failed [${job.id}]: ${err.javaClass.simpleName}: ${err.message}")
            DiagnosticsCollector.log("ERROR", TAG, "Start failed [${job.id}]: ${err.javaClass.simpleName}")
            val failed = job.copyTorrent(
                status = BoostJobStatus.FAILED,
                errorCode = "BST-003",
                updatedAtMs = System.currentTimeMillis(),
            )
            onUpdate(failed)
        }
    }

    override fun pause(jobId: String) {
        runCatching { Torrentengine.pauseJob(jobId) }
    }

    override fun resume(job: BoostJobSnapshot, onUpdate: (BoostJobSnapshot) -> Unit) {
        val ctrl = jobs[job.id]
        if (ctrl != null) {
            ctrl.snapshot = job
            if (job.status == BoostJobStatus.FAILED || job.files.isEmpty()) {
                start(
                    job = job.copyTorrent(status = BoostJobStatus.RESOLVING_METADATA, errorCode = null),
                    request = ctrl.request,
                    onUpdate = onUpdate,
                )
            } else {
                runCatching { Torrentengine.resumeJob(job.id) }
            }
        } else {
            start(
                job = job.copyTorrent(status = BoostJobStatus.RESOLVING_METADATA, errorCode = null),
                request = TorrentRequest(
                    magnetOrPath = job.sourceUrl,
                    torrentBytes = null,
                    fileName = job.title,
                    allowCellular = job.allowCellular,
                    streamMode = job.kind == BoostJobKind.TORRENT_STREAM,
                    seedOnWifi = job.seedOnWifi,
                    keepOffline = job.keepOffline,
                ),
                onUpdate = onUpdate,
            )
        }
    }

    override fun cancel(jobId: String, deleteFiles: Boolean) {
        jobs.remove(jobId)
        runCatching { Torrentengine.removeJob(jobId, deleteFiles) }
    }

    override fun selectFiles(jobId: String, fileIndices: List<Int>, startStream: Boolean) {
        val ctrl = jobs[jobId] ?: return
        val arr = JSONArray()
        for (idx in fileIndices) arr.put(idx)
        runCatching {
            Torrentengine.selectFilesJson(jobId, arr.toString(), startStream)
            if (startStream && fileIndices.isNotEmpty()) {
                val url = Torrentengine.streamUrl(jobId, fileIndices.first().toLong())
                val updated = ctrl.snapshot.copyTorrent(
                    status = BoostJobStatus.RUNNING,
                    streamUrl = url,
                    updatedAtMs = System.currentTimeMillis(),
                )
                ctrl.snapshot = updated
                ctrl.onUpdate(updated)
            }
        }.onFailure { err ->
            Log.e(TAG, "selectFiles failed [$jobId]: ${err.message}")
        }
    }

    override fun setAllowCellular(jobId: String, allow: Boolean) {
        jobs[jobId]?.allowCellular = allow
    }

    override fun setSeedOnWifi(jobId: String, enabled: Boolean) {
        jobs[jobId]?.seedOnWifi = enabled
        runCatching { Torrentengine.setSeedOnWifi(jobId, enabled) }
    }

    override fun setKeepOffline(jobId: String, enabled: Boolean) {
        jobs[jobId]?.keepOffline = enabled
        if (enabled && jobs[jobId]?.snapshot?.status == BoostJobStatus.COMPLETED) {
            jobs[jobId]?.let { exportCompletedTorrentIfNeeded(it) }
        }
    }

    override fun pauseAll() {
        for (id in jobs.keys.toList()) {
            pause(id)
        }
    }

    private fun handleMetadataReady(ctrl: ActiveTorrentJob, json: JSONObject) {
        val files = parseFiles(json.optJSONArray("files"))
        val title = json.optString("title").ifBlank { ctrl.snapshot.title }
        val total = json.optLong("totalBytes", ctrl.snapshot.totalBytes)
        Log.w(TAG, "Metadata ready [${ctrl.snapshot.id}] title=$title files=${files.size} total=$total")

        if (files.size <= 1) {
            val idx = files.firstOrNull()?.index?.toInt() ?: 0
            val streamMode = ctrl.request.streamMode
            val updated = ctrl.snapshot.copyTorrent(
                title = title,
                totalBytes = total,
                files = files,
                status = BoostJobStatus.RUNNING,
                updatedAtMs = System.currentTimeMillis(),
            )
            ctrl.snapshot = updated
            ctrl.onUpdate(updated)
            selectFiles(ctrl.snapshot.id, listOf(idx), startStream = streamMode)
        } else {
            val awaiting = ctrl.snapshot.copyTorrent(
                title = title,
                totalBytes = total,
                files = files,
                status = BoostJobStatus.AWAITING_FILE_SELECTION,
                updatedAtMs = System.currentTimeMillis(),
            )
            ctrl.snapshot = awaiting
            ctrl.onUpdate(awaiting)
        }
    }

    private fun handleProgress(ctrl: ActiveTorrentJob, json: JSONObject, completed: Boolean) {
        val title = json.optString("title").ifBlank { ctrl.snapshot.title }
        val total = json.optLong("totalBytes", ctrl.snapshot.totalBytes)
        val dl = json.optLong("downloadedBytes", ctrl.snapshot.downloadedBytes)
        val downMbps = if (completed) 0.0 else json.optDouble("downMbps", 0.0)
        val streamUrl = json.optString("streamUrl").ifBlank { ctrl.snapshot.streamUrl ?: "" }
            .ifBlank { null }
        val parsedFiles = parseFiles(json.optJSONArray("files"))
        val files = if (parsedFiles.isNotEmpty()) parsedFiles else ctrl.snapshot.files

        val ratesJson = json.optJSONObject("linkRatesMbps")
        val linkRates = mutableMapOf<String?, Double?>()
        if (!completed && ratesJson != null) {
            for (k in ratesJson.keys()) {
                val v = ratesJson.optDouble(k, 0.0)
                if (v >= 0.01) linkRates[k] = v
            }
        }

        val bytesJson = json.optJSONObject("linkBytes")
        val linkBytes = mutableMapOf<String?, Long?>()
        if (bytesJson != null) {
            for (k in bytesJson.keys()) {
                val b = bytesJson.optLong(k, 0L)
                linkBytes[k] = b
                val prev = ctrl.lastLinkBytes[k] ?: 0L
                if (b > prev) {
                    SharedNetworkRuntime.registry.recordBytes(k, b - prev)
                    ctrl.lastLinkBytes[k] = b
                }
            }
        }

        val eta = if (!completed && total > dl && downMbps > 0.05) {
            (((total - dl) * 8.0) / (downMbps * 1_000_000.0)).toLong()
        } else if (completed) {
            0L
        } else {
            null
        }

        if (completed && !ctrl.exported && (ctrl.keepOffline || !ctrl.request.streamMode)) {
            exportCompletedTorrentIfNeeded(ctrl)
        }
        if (completed && ctrl.request.streamMode && !ctrl.keepOffline) {
            evictStreamCacheIfNeeded()
        }

        val updated = ctrl.snapshot.copyTorrent(
            title = title,
            status = if (completed) BoostJobStatus.COMPLETED else BoostJobStatus.RUNNING,
            streamUrl = streamUrl,
            totalBytes = total,
            downloadedBytes = dl,
            downMbps = downMbps,
            etaSeconds = eta,
            linkRatesMbps = linkRates,
            linkBytes = linkBytes,
            files = files,
            updatedAtMs = System.currentTimeMillis(),
        )
        ctrl.snapshot = updated
        ctrl.onUpdate(updated)
    }

    private fun exportCompletedTorrentIfNeeded(ctrl: ActiveTorrentJob) {
        if (ctrl.exported) return
        val dir = File(dataDir, ctrl.snapshot.title)
        val candidate = when {
            dir.isFile -> dir
            dir.isDirectory -> dir.walkTopDown().filter { it.isFile }.maxByOrNull { it.length() }
            else -> null
        } ?: return

        val resolver = context.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, candidate.name)
            put(MediaStore.MediaColumns.SIZE, candidate.length())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/NetFuse")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        }
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: return
        runCatching {
            resolver.openOutputStream(uri)?.use { out ->
                FileInputStream(candidate).use { input -> input.copyTo(out, bufferSize = 64 * 1024) }
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val done = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
                resolver.update(uri, done, null, null)
            }
            ctrl.exported = true
            ctrl.snapshot = ctrl.snapshot.copyTorrent(publicUri = uri.toString())
        }
    }

    private fun evictStreamCacheIfNeeded() {
        val entries = dataDir.listFiles()?.filter { it.exists() }?.sortedBy { it.lastModified() } ?: return
        var totalSize = entries.sumOf { folderSize(it) }
        val activeTitles = jobs.values.filter { it.keepOffline || !it.request.streamMode }
            .map { it.snapshot.title }.toSet()
        for (entry in entries) {
            if (totalSize <= MAX_STREAM_CACHE_BYTES) break
            if (entry.name in activeTitles) continue
            val sz = folderSize(entry)
            if (entry.deleteRecursively()) {
                totalSize -= sz
            }
        }
    }

    private fun folderSize(f: File): Long =
        if (f.isFile) f.length() else f.walkTopDown().filter { it.isFile }.sumOf { it.length() }

    private fun parseFiles(arr: JSONArray?): List<TorrentFileEntry> {
        if (arr == null) return emptyList()
        val out = ArrayList<TorrentFileEntry>(arr.length())
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            out += TorrentFileEntry(
                index = o.optLong("index", i.toLong()),
                path = o.optString("path", "File $i"),
                sizeBytes = o.optLong("sizeBytes", 0L),
                selected = o.optBoolean("selected", false),
                isVideo = o.optBoolean("isVideo", false),
            )
        }
        return out
    }

    private fun permittedPaths(allowCellular: Boolean): List<ManagedPath> =
        SharedNetworkRuntime.registry.all().filter { path ->
            path.network != null &&
                path.state == "ready" &&
                path.role != LinkRole.DISABLED &&
                path.isBudgetOk() &&
                (path.transport != LinkTransport.CELLULAR || allowCellular)
        }.sortedByDescending { it.downMbps }
}

private fun BoostJobSnapshot.copyTorrent(
    title: String = this.title,
    status: BoostJobStatus = this.status,
    publicUri: String? = this.publicUri,
    streamUrl: String? = this.streamUrl,
    totalBytes: Long = this.totalBytes,
    downloadedBytes: Long = this.downloadedBytes,
    downMbps: Double = this.downMbps,
    etaSeconds: Long? = this.etaSeconds,
    linkRatesMbps: Map<String?, Double?> = this.linkRatesMbps,
    linkBytes: Map<String?, Long?> = this.linkBytes,
    errorCode: String? = this.errorCode,
    files: List<TorrentFileEntry?> = this.files,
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
