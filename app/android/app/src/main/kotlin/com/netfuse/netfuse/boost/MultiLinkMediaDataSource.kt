package com.netfuse.netfuse.boost

import android.net.Uri
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.BaseDataSource
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.bridge.LinkTransport
import com.netfuse.netfuse.net.SharedNetworkRuntime
import okhttp3.Request
import okhttp3.Response
import java.io.IOException
import java.io.InputStream

/**
 * Custom Media3 [DataSource] implementing MP-DASH deadline-aware multi-link fetching
 * across Wi-Fi and Cellular, while bypassing [NetworkHttpPool] for `127.0.0.1` loopback
 * sequential torrent streams.
 */
@OptIn(UnstableApi::class)
class MultiLinkMediaDataSource(
    private val httpPool: NetworkHttpPool,
    private val headersProvider: () -> Map<String, String>,
    private val allowCellularProvider: () -> Boolean,
    private val bufferedMsProvider: () -> Long,
) : BaseDataSource(true) {

    class Factory(
        private val httpPool: NetworkHttpPool,
        private val headersProvider: () -> Map<String, String>,
        private val allowCellularProvider: () -> Boolean,
        private val bufferedMsProvider: () -> Long,
    ) : DataSource.Factory {
        override fun createDataSource(): DataSource = MultiLinkMediaDataSource(
            httpPool = httpPool,
            headersProvider = headersProvider,
            allowCellularProvider = allowCellularProvider,
            bufferedMsProvider = bufferedMsProvider,
        )
    }

    private var dataSpec: DataSpec? = null
    private var response: Response? = null
    private var inputStream: InputStream? = null
    private var opened = false
    private var bytesRemaining: Long = C.LENGTH_UNSET.toLong()
    private var activeLinkId: String? = null

    override fun open(dataSpec: DataSpec): Long {
        this.dataSpec = dataSpec
        transferInitializing(dataSpec)
        val url = dataSpec.uri.toString()

        val client = if (MediaLinkScheduler.isLoopbackUri(url)) {
            activeLinkId = null
            httpPool.loopbackClient()
        } else {
            val chosen = pickNetworkClient()
            activeLinkId = chosen.first
            chosen.second
        }

        val reqBuilder = Request.Builder().url(url)
        for ((k, v) in headersProvider()) {
            reqBuilder.header(k, v)
        }
        for ((k, v) in dataSpec.httpRequestHeaders) {
            reqBuilder.header(k, v)
        }
        if (dataSpec.position > 0 || dataSpec.length != C.LENGTH_UNSET.toLong()) {
            val end = if (dataSpec.length != C.LENGTH_UNSET.toLong()) {
                (dataSpec.position + dataSpec.length - 1).toString()
            } else {
                ""
            }
            reqBuilder.header("Range", "bytes=${dataSpec.position}-$end")
        }

        val resp = try {
            client.newCall(reqBuilder.build()).execute()
        } catch (e: IOException) {
            // Fallback once to another active network if primary socket dropped mid-handoff
            val fallback = fallbackClient(activeLinkId)
            if (fallback != null) {
                activeLinkId = fallback.first
                fallback.second.newCall(reqBuilder.build()).execute()
            } else {
                throw e
            }
        }

        response = resp
        if (!resp.isSuccessful) {
            val code = resp.code
            resp.close()
            throw IOException("HTTP $code")
        }

        val body = resp.body ?: run {
            resp.close()
            throw IOException("Empty response body")
        }
        inputStream = body.byteStream()
        opened = true
        transferStarted(dataSpec)

        val contentLen = body.contentLength()
        bytesRemaining = if (dataSpec.length != C.LENGTH_UNSET.toLong()) {
            dataSpec.length
        } else if (contentLen >= 0L) {
            contentLen
        } else {
            C.LENGTH_UNSET.toLong()
        }
        return bytesRemaining
    }

    override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
        if (length == 0) return 0
        if (bytesRemaining == 0L) return C.RESULT_END_OF_INPUT
        val stream = inputStream ?: return C.RESULT_END_OF_INPUT
        val toRead = if (bytesRemaining == C.LENGTH_UNSET.toLong()) {
            length
        } else {
            minOf(length.toLong(), bytesRemaining).toInt()
        }
        val read = stream.read(buffer, offset, toRead)
        if (read == -1) return C.RESULT_END_OF_INPUT
        if (bytesRemaining != C.LENGTH_UNSET.toLong()) {
            bytesRemaining -= read
        }
        activeLinkId?.let { id ->
            SharedNetworkRuntime.registry.recordBytes(id, read.toLong())
        }
        bytesTransferred(read)
        return read
    }

    override fun getUri(): Uri? = dataSpec?.uri

    override fun close() {
        runCatching { inputStream?.close() }
        runCatching { response?.close() }
        inputStream = null
        response = null
        if (opened) {
            opened = false
            transferEnded()
        }
    }

    private fun pickNetworkClient(): Pair<String?, okhttp3.OkHttpClient> {
        val ready = SharedNetworkRuntime.registry.all()
            .filter { it.network != null && it.state == "ready" && it.role != LinkRole.DISABLED }
        val wifi = ready.firstOrNull { it.transport != LinkTransport.CELLULAR && it.isBudgetOk() }
        val cell = ready.firstOrNull { it.transport == LinkTransport.CELLULAR }
        val decision = MediaLinkScheduler.chooseLinkForSegment(
            bufferedMs = bufferedMsProvider(),
            wifiLinkId = wifi?.id,
            cellularLinkId = cell?.id,
            allowCellular = allowCellularProvider(),
            cellularBudgetOk = cell?.isBudgetOk() ?: false,
        )
        val picked = ready.firstOrNull { it.id == decision.primaryLinkId } ?: wifi ?: cell
        val net = picked?.network
        return if (net != null) {
            picked.id to httpPool.clientFor(net)
        } else {
            null to httpPool.loopbackClient()
        }
    }

    private fun fallbackClient(excludeId: String?): Pair<String, okhttp3.OkHttpClient>? {
        val allowCell = allowCellularProvider()
        val alt = SharedNetworkRuntime.registry.all().firstOrNull { p ->
            p.id != excludeId &&
                p.network != null &&
                p.state == "ready" &&
                p.role != LinkRole.DISABLED &&
                p.isBudgetOk() &&
                (p.transport != LinkTransport.CELLULAR || allowCell)
        } ?: return null
        val net = alt.network ?: return null
        return alt.id to httpPool.clientFor(net)
    }
}
