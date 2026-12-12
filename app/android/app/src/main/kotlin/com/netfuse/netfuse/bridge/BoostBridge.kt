package com.netfuse.netfuse.bridge

import android.content.Context
import com.netfuse.netfuse.boost.BoostAppMode
import com.netfuse.netfuse.boost.BoostRuntime
import com.netfuse.netfuse.boost.SharedModeCoordinator
import com.netfuse.netfuse.bridge.boost.AppMode
import com.netfuse.netfuse.bridge.boost.BoostHostApi
import com.netfuse.netfuse.bridge.boost.BoostJobSnapshot
import com.netfuse.netfuse.bridge.boost.HttpDownloadRequest
import com.netfuse.netfuse.bridge.boost.TorrentRequest
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Kotlin implementation of generated Pigeon [BoostHostApi].
 */
class BoostBridge(
    private val context: Context,
) : BoostHostApi {

    override fun getAppMode(): AppMode =
        SharedModeCoordinator.get(context).currentMode().toPigeon()

    override suspend fun setAppMode(mode: AppMode): AppMode = withContext(Dispatchers.IO) {
        SharedModeCoordinator.get(context)
            .switchMode(BoostAppMode.fromPigeon(mode))
            .toPigeon()
    }

    override suspend fun listJobs(): List<BoostJobSnapshot> = withContext(Dispatchers.IO) {
        BoostRuntime.listJobs()
    }

    override suspend fun enqueueHttp(request: HttpDownloadRequest): BoostJobSnapshot =
        withContext(Dispatchers.IO) {
            BoostRuntime.enqueueHttp(context, request)
        }

    override suspend fun enqueueTorrent(request: TorrentRequest): BoostJobSnapshot =
        withContext(Dispatchers.IO) {
            BoostRuntime.enqueueTorrent(context, request)
        }

    override suspend fun pauseJob(jobId: String) = withContext(Dispatchers.IO) {
        BoostRuntime.pauseJob(jobId)
    }

    override suspend fun resumeJob(jobId: String) = withContext(Dispatchers.IO) {
        BoostRuntime.resumeJob(context, jobId)
    }

    override suspend fun cancelJob(jobId: String, deleteFiles: Boolean) =
        withContext(Dispatchers.IO) {
            BoostRuntime.cancelJob(jobId, deleteFiles)
        }

    override suspend fun selectTorrentFiles(
        jobId: String,
        fileIndices: List<Long>,
        startStream: Boolean,
    ) = withContext(Dispatchers.IO) {
        BoostRuntime.selectTorrentFiles(
            jobId = jobId,
            fileIndices = fileIndices.map { it.toInt() },
            startStream = startStream,
        )
    }

    override suspend fun setJobAllowCellular(jobId: String, allow: Boolean) =
        withContext(Dispatchers.IO) {
            BoostRuntime.setAllowCellular(jobId, allow)
        }

    override suspend fun setSeedOnWifi(jobId: String, enabled: Boolean) =
        withContext(Dispatchers.IO) {
            BoostRuntime.setSeedOnWifi(jobId, enabled)
        }

    override suspend fun setKeepOffline(jobId: String, enabled: Boolean) =
        withContext(Dispatchers.IO) {
            BoostRuntime.setKeepOffline(jobId, enabled)
        }
}
