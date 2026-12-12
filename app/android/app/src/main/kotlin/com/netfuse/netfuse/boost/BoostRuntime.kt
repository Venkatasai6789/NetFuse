package com.netfuse.netfuse.boost

import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat
import com.netfuse.netfuse.bridge.boost.BoostJobKind
import com.netfuse.netfuse.bridge.boost.BoostJobSnapshot
import com.netfuse.netfuse.bridge.boost.BoostJobStatus
import com.netfuse.netfuse.bridge.boost.HttpDownloadRequest
import com.netfuse.netfuse.bridge.boost.TorrentRequest
import com.netfuse.netfuse.net.SharedNetworkRuntime
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList

interface BoostHttpRunner {
    fun start(
        job: BoostJobSnapshot,
        request: HttpDownloadRequest,
        onUpdate: (BoostJobSnapshot) -> Unit,
    )
    fun pause(jobId: String)
    fun resume(
        job: BoostJobSnapshot,
        onUpdate: (BoostJobSnapshot) -> Unit,
    )
    fun cancel(jobId: String, deleteFiles: Boolean)
    fun setAllowCellular(jobId: String, allow: Boolean)
    fun pauseAll()
}

interface BoostTorrentRunner {
    fun start(
        job: BoostJobSnapshot,
        request: TorrentRequest,
        onUpdate: (BoostJobSnapshot) -> Unit,
    )
    fun pause(jobId: String)
    fun resume(
        job: BoostJobSnapshot,
        onUpdate: (BoostJobSnapshot) -> Unit,
    )
    fun cancel(jobId: String, deleteFiles: Boolean)
    fun selectFiles(jobId: String, fileIndices: List<Int>, startStream: Boolean)
    fun setAllowCellular(jobId: String, allow: Boolean)
    fun setSeedOnWifi(jobId: String, enabled: Boolean)
    fun setKeepOffline(jobId: String, enabled: Boolean)
    fun pauseAll()
}

/**
 * Shared singleton holding active Boost transfer state and pluggable HTTP/Torrent runners.
 */
object BoostRuntime {
    private val jobs = ConcurrentHashMap<String, BoostJobSnapshot>()
    private val httpRequests = ConcurrentHashMap<String, HttpDownloadRequest>()
    val jobListeners = CopyOnWriteArrayList<(BoostJobSnapshot) -> Unit>()

    @Volatile
    var httpRunner: BoostHttpRunner? = null

    @Volatile
    var torrentRunner: BoostTorrentRunner? = null

    fun listJobs(): List<BoostJobSnapshot> =
        jobs.values.sortedByDescending { it.createdAtMs }

    fun getJob(id: String): BoostJobSnapshot? = jobs[id]

    fun publish(snapshot: BoostJobSnapshot) {
        jobs[snapshot.id] = snapshot
        jobListeners.forEach { it(snapshot) }
    }

    fun hasActiveJobs(): Boolean = jobs.values.any {
        it.status == BoostJobStatus.RUNNING ||
            it.status == BoostJobStatus.QUEUED ||
            it.status == BoostJobStatus.RESOLVING_METADATA
    }

    fun enqueueHttp(context: Context, request: HttpDownloadRequest): BoostJobSnapshot {
        SharedModeCoordinator.get(context).switchMode(BoostAppMode.ON_DEVICE_BOOST)
        SharedNetworkRuntime.ensureStarted(context.applicationContext).scanCurrentNetworks()
        val effectiveAllowCell = request.allowCellular ||
            SharedNetworkRuntime.registry.all().any {
                it.transport == com.netfuse.netfuse.bridge.LinkTransport.CELLULAR &&
                    it.role == com.netfuse.netfuse.bridge.LinkRole.AGGREGATE
            }
        val effectiveReq = if (effectiveAllowCell == request.allowCellular) {
            request
        } else {
            HttpDownloadRequest(
                url = request.url,
                fileName = request.fileName,
                headers = request.headers,
                allowCellular = true,
                streamMode = request.streamMode,
            )
        }
        val now = System.currentTimeMillis()
        val id = "http-${UUID.randomUUID().toString().take(8)}"
        val title = effectiveReq.fileName?.takeIf { it.isNotBlank() }
            ?: deriveTitleFromUrl(effectiveReq.url, "Download")
        val initial = BoostJobSnapshot(
            id = id,
            title = title,
            kind = if (effectiveReq.streamMode) BoostJobKind.HTTP_STREAM else BoostJobKind.HTTP_DOWNLOAD,
            status = BoostJobStatus.QUEUED,
            sourceUrl = effectiveReq.url,
            localPath = null,
            publicUri = null,
            streamUrl = if (effectiveReq.streamMode) effectiveReq.url else null,
            totalBytes = 0L,
            downloadedBytes = 0L,
            downMbps = 0.0,
            upMbps = 0.0,
            etaSeconds = null,
            linkRatesMbps = emptyMap(),
            linkBytes = emptyMap(),
            allowCellular = effectiveAllowCell,
            seedOnWifi = false,
            keepOffline = !effectiveReq.streamMode,
            errorCode = null,
            files = emptyList(),
            createdAtMs = now,
            updatedAtMs = now,
        )
        httpRequests[id] = effectiveReq
        publish(initial)
        ensureServiceStarted(context)
        httpRunner?.start(initial, effectiveReq) { updated ->
            publish(updated)
            BoostService.instance?.refreshNotification()
        }
        return jobs[id] ?: initial
    }

    fun enqueueTorrent(context: Context, request: TorrentRequest): BoostJobSnapshot {
        SharedModeCoordinator.get(context).switchMode(BoostAppMode.ON_DEVICE_BOOST)
        SharedNetworkRuntime.ensureStarted(context.applicationContext).scanCurrentNetworks()
        val effectiveAllowCell = request.allowCellular ||
            SharedNetworkRuntime.registry.all().any {
                it.transport == com.netfuse.netfuse.bridge.LinkTransport.CELLULAR &&
                    it.role == com.netfuse.netfuse.bridge.LinkRole.AGGREGATE
            }
        val effectiveReq = if (effectiveAllowCell == request.allowCellular) {
            request
        } else {
            TorrentRequest(
                magnetOrPath = request.magnetOrPath,
                torrentBytes = request.torrentBytes,
                fileName = request.fileName,
                allowCellular = true,
                streamMode = request.streamMode,
                seedOnWifi = request.seedOnWifi,
                keepOffline = request.keepOffline,
            )
        }
        val now = System.currentTimeMillis()
        val id = "tor-${UUID.randomUUID().toString().take(8)}"
        val title = effectiveReq.fileName?.takeIf { it.isNotBlank() }
            ?: deriveTitleFromUrl(effectiveReq.magnetOrPath, "Torrent")
        val initial = BoostJobSnapshot(
            id = id,
            title = title,
            kind = if (effectiveReq.streamMode) BoostJobKind.TORRENT_STREAM else BoostJobKind.TORRENT_DOWNLOAD,
            status = BoostJobStatus.RESOLVING_METADATA,
            sourceUrl = effectiveReq.magnetOrPath,
            localPath = null,
            publicUri = null,
            streamUrl = null,
            totalBytes = 0L,
            downloadedBytes = 0L,
            downMbps = 0.0,
            upMbps = 0.0,
            etaSeconds = null,
            linkRatesMbps = emptyMap(),
            linkBytes = emptyMap(),
            allowCellular = effectiveAllowCell,
            seedOnWifi = effectiveReq.seedOnWifi,
            keepOffline = effectiveReq.keepOffline,
            errorCode = null,
            files = emptyList(),
            createdAtMs = now,
            updatedAtMs = now,
        )
        publish(initial)
        ensureServiceStarted(context)
        torrentRunner?.start(initial, effectiveReq) { updated ->
            publish(updated)
            BoostService.instance?.refreshNotification()
        }
        return jobs[id] ?: initial
    }

    fun pauseJob(jobId: String) {
        val job = jobs[jobId] ?: return
        if (job.kind == BoostJobKind.HTTP_DOWNLOAD || job.kind == BoostJobKind.HTTP_STREAM) {
            httpRunner?.pause(jobId)
        } else {
            torrentRunner?.pause(jobId)
        }
        publish(
            job.copy(
                status = BoostJobStatus.PAUSED,
                downMbps = 0.0,
                upMbps = 0.0,
                updatedAtMs = System.currentTimeMillis(),
            ),
        )
    }

    fun resumeJob(context: Context, jobId: String) {
        val job = jobs[jobId] ?: return
        SharedModeCoordinator.get(context).switchMode(BoostAppMode.ON_DEVICE_BOOST)
        SharedNetworkRuntime.ensureStarted(context.applicationContext).scanCurrentNetworks()
        ensureServiceStarted(context)
        if (job.kind == BoostJobKind.HTTP_DOWNLOAD || job.kind == BoostJobKind.HTTP_STREAM) {
            httpRunner?.resume(job) { updated ->
                publish(updated)
                BoostService.instance?.refreshNotification()
            }
        } else {
            torrentRunner?.resume(job) { updated ->
                publish(updated)
                BoostService.instance?.refreshNotification()
            }
        }
    }

    fun cancelJob(jobId: String, deleteFiles: Boolean) {
        val job = jobs[jobId] ?: return
        if (job.kind == BoostJobKind.HTTP_DOWNLOAD || job.kind == BoostJobKind.HTTP_STREAM) {
            httpRunner?.cancel(jobId, deleteFiles)
        } else {
            torrentRunner?.cancel(jobId, deleteFiles)
        }
        publish(
            job.copy(
                status = BoostJobStatus.CANCELLED,
                downMbps = 0.0,
                upMbps = 0.0,
                updatedAtMs = System.currentTimeMillis(),
            ),
        )
        if (!hasActiveJobs()) {
            BoostService.instance?.stopWhenIdle()
        }
    }

    fun selectTorrentFiles(jobId: String, fileIndices: List<Int>, startStream: Boolean) {
        torrentRunner?.selectFiles(jobId, fileIndices, startStream)
    }

    fun setAllowCellular(jobId: String, allow: Boolean) {
        val job = jobs[jobId] ?: return
        if (job.kind == BoostJobKind.HTTP_DOWNLOAD || job.kind == BoostJobKind.HTTP_STREAM) {
            httpRunner?.setAllowCellular(jobId, allow)
        } else {
            torrentRunner?.setAllowCellular(jobId, allow)
        }
        publish(job.copy(allowCellular = allow, updatedAtMs = System.currentTimeMillis()))
    }

    fun syncCellularRole(allow: Boolean) {
        for (job in jobs.values) {
            if (job.status == BoostJobStatus.RUNNING ||
                job.status == BoostJobStatus.QUEUED ||
                job.status == BoostJobStatus.RESOLVING_METADATA ||
                job.status == BoostJobStatus.PAUSED
            ) {
                setAllowCellular(job.id, allow)
            }
        }
    }

    fun setSeedOnWifi(jobId: String, enabled: Boolean) {
        val job = jobs[jobId] ?: return
        torrentRunner?.setSeedOnWifi(jobId, enabled)
        publish(job.copy(seedOnWifi = enabled, updatedAtMs = System.currentTimeMillis()))
    }

    fun setKeepOffline(jobId: String, enabled: Boolean) {
        val job = jobs[jobId] ?: return
        torrentRunner?.setKeepOffline(jobId, enabled)
        publish(job.copy(keepOffline = enabled, updatedAtMs = System.currentTimeMillis()))
    }

    fun pauseAllActiveJobs(errorCode: String? = null) {
        httpRunner?.pauseAll()
        torrentRunner?.pauseAll()
        val now = System.currentTimeMillis()
        for ((id, job) in jobs) {
            if (job.status == BoostJobStatus.RUNNING ||
                job.status == BoostJobStatus.QUEUED ||
                job.status == BoostJobStatus.RESOLVING_METADATA
            ) {
                jobs[id] = job.copy(
                    status = BoostJobStatus.PAUSED,
                    downMbps = 0.0,
                    upMbps = 0.0,
                    errorCode = errorCode ?: job.errorCode,
                    updatedAtMs = now,
                ).also { updated ->
                    jobListeners.forEach { it(updated) }
                }
            }
        }
        BoostService.instance?.stopWhenIdle()
    }

    private fun ensureServiceStarted(context: Context) {
        val intent = Intent(context, BoostService::class.java).apply {
            action = BoostService.ACTION_START
        }
        ContextCompat.startForegroundService(context, intent)
    }

    private fun deriveTitleFromUrl(raw: String, fallback: String): String {
        val trimmed = raw.trim()
        if (trimmed.startsWith("magnet:", ignoreCase = true)) {
            val dn = Regex("[?&]dn=([^&]+)").find(trimmed)?.groupValues?.getOrNull(1)
            if (!dn.isNullOrBlank()) {
                return runCatching { java.net.URLDecoder.decode(dn, "UTF-8") }.getOrDefault(dn)
            }
        }
        val segment = trimmed.substringBefore('?').substringAfterLast('/').trim()
        return if (segment.isNotEmpty() && segment.length <= 96) segment else fallback
    }
}

private fun BoostJobSnapshot.copy(
    status: BoostJobStatus = this.status,
    downMbps: Double = this.downMbps,
    upMbps: Double = this.upMbps,
    allowCellular: Boolean = this.allowCellular,
    seedOnWifi: Boolean = this.seedOnWifi,
    keepOffline: Boolean = this.keepOffline,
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
