package com.netfuse.netfuse.net

import android.net.Network
import android.util.Log
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import java.io.BufferedInputStream
import java.net.Inet4Address
import java.net.InetSocketAddress
import java.net.Socket
import java.util.ArrayDeque
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import javax.net.ssl.SNIHostName
import javax.net.ssl.SSLSocket
import javax.net.ssl.SSLSocketFactory

/**
 * Active real-hardware multi-link speed engine.
 *
 * Uses raw TCP sockets explicitly bound via [Network.bindSocket] + [VpnService.protect]
 * wrapped directly in TLS 1.3 [SSLSocket] (bypassing Android's global HttpURLConnection
 * keep-alive pool which ignores per-Network binding!). This guarantees Wi-Fi streams stay
 * 100% on Wi-Fi and Cellular 5G streams stay 100% on Cellular simultaneously at 10 Hz.
 */
class SpeedTestEngine(
    private val registry: LinkRegistry,
) {
    enum class Phase { IDLE, DOWNLOAD, UPLOAD }

    data class Tick(
        val phase: Phase,
        val perLinkDownMbps: Map<String, Double>,
        val perLinkUpMbps: Map<String, Double>,
        val totalDownMbps: Double,
        val totalUpMbps: Double,
        val deltaBytesByLink: Map<String, Long>,
    )

    companion object {
        private const val SPEED_HOST = "speed.cloudflare.com"
        private const val SPEED_PORT = 443
    }

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var activeJob: Job? = null
    private val running = AtomicBoolean(false)
    private val dnsCache = ConcurrentHashMap<Network, java.net.InetAddress>()

    @Volatile
    var currentPhase: Phase = Phase.IDLE
        private set

    fun isRunning(): Boolean = running.get()

    fun stop() {
        running.set(false)
        currentPhase = Phase.IDLE
        activeJob?.cancel()
        activeJob = null
    }

    /**
     * Lightweight, byte-capped automatic real-time probe used to keep live download/upload
     * telemetry fresh while the user views Home without waiting for a manual button tap.
     */
    fun startMicroProbe(
        targets: List<ManagedPath>,
        protectSocket: ((Socket) -> Boolean)?,
        downloadMs: Long = 1_500L,
        uploadMs: Long = 1_000L,
        onTick: (Tick) -> Unit,
        onFinished: (finalDown: Map<String, Double>, finalUp: Map<String, Double>, hadAnyTraffic: Boolean) -> Unit,
    ) {
        if (running.get() || targets.isEmpty()) return
        running.set(true)
        activeJob = scope.launch {
            val finalDown = ConcurrentHashMap<String, Double>()
            val finalUp = ConcurrentHashMap<String, Double>()
            var hadTraffic = false

            try {
                currentPhase = Phase.DOWNLOAD
                val dlCaps = targets.associate { p ->
                    p.id to if (p.unmetered) 5L * 1024L * 1024L else 2L * 1024L * 1024L
                }
                val dlTotals = runPhase(
                    phase = Phase.DOWNLOAD,
                    targets = targets,
                    durationMs = downloadMs,
                    streamsPerLink = 2,
                    protectSocket = protectSocket,
                    maxBytesByLink = dlCaps,
                    requestBytes = 2_000_000,
                    rampSkipNs = 300_000_000L,
                    onTick = onTick,
                )
                for ((id, mbps) in dlTotals) {
                    if (mbps > 0.05) {
                        finalDown[id] = mbps
                        hadTraffic = true
                    }
                }

                if (!isActive || !running.get()) return@launch
                delay(120L)

                currentPhase = Phase.UPLOAD
                val ulCaps = targets.associate { p ->
                    p.id to if (p.unmetered) 2L * 1024L * 1024L else 768L * 1024L
                }
                val ulTotals = runPhase(
                    phase = Phase.UPLOAD,
                    targets = targets,
                    durationMs = uploadMs,
                    streamsPerLink = 2,
                    protectSocket = protectSocket,
                    maxBytesByLink = ulCaps,
                    requestBytes = 512 * 1024,
                    rampSkipNs = 250_000_000L,
                    onTick = onTick,
                )
                for ((id, mbps) in ulTotals) {
                    if (mbps > 0.05) {
                        finalUp[id] = mbps
                        hadTraffic = true
                    }
                }
            } catch (_: CancellationException) {
                // Cancelled cleanly
            } finally {
                running.set(false)
                currentPhase = Phase.IDLE
                onFinished(finalDown.toMap(), finalUp.toMap(), hadTraffic)
            }
        }
    }

    data class SpeedTestSummary(
        val downByLink: Map<String, Double>,
        val upByLink: Map<String, Double>,
        val totalDownMbps: Double,
        val totalUpMbps: Double,
        val hadAnyTraffic: Boolean,
    )

    suspend fun measureSync(
        targets: List<ManagedPath>,
        protectSocket: ((Socket) -> Boolean)?,
        downloadMs: Long = 3_000L,
        uploadMs: Long = 2_000L,
        onTick: (Tick) -> Unit,
    ): SpeedTestSummary {
        if (targets.isEmpty()) {
            return SpeedTestSummary(emptyMap(), emptyMap(), 0.0, 0.0, false)
        }
        val deferred = CompletableDeferred<SpeedTestSummary>()
        val lastDown = ConcurrentHashMap<String, Double>()
        val lastUp = ConcurrentHashMap<String, Double>()
        start(
            targets = targets,
            protectSocket = protectSocket,
            downloadMs = downloadMs,
            uploadMs = uploadMs,
            onTick = { tick ->
                for ((id, v) in tick.perLinkDownMbps) {
                    if (v > 0.05) lastDown[id] = v
                }
                for ((id, v) in tick.perLinkUpMbps) {
                    if (v > 0.05) lastUp[id] = v
                }
                onTick(tick)
            },
            onFinished = { dl, ul, hadTraffic ->
                val resolvedDown = if (dl.isNotEmpty()) dl else lastDown.toMap()
                val resolvedUp = if (ul.isNotEmpty()) ul else lastUp.toMap()
                deferred.complete(
                    SpeedTestSummary(
                        downByLink = resolvedDown,
                        upByLink = resolvedUp,
                        totalDownMbps = resolvedDown.values.sum(),
                        totalUpMbps = resolvedUp.values.sum(),
                        hadAnyTraffic = hadTraffic || resolvedDown.values.any { it > 0.05 } || resolvedUp.values.any { it > 0.05 },
                    ),
                )
            },
        )
        return withTimeoutOrNull(downloadMs + uploadMs + 12_000L) {
            deferred.await()
        } ?: run {
            stop()
            val resolvedDown = lastDown.toMap()
            val resolvedUp = lastUp.toMap()
            SpeedTestSummary(
                downByLink = resolvedDown,
                upByLink = resolvedUp,
                totalDownMbps = resolvedDown.values.sum(),
                totalUpMbps = resolvedUp.values.sum(),
                hadAnyTraffic = resolvedDown.values.any { it > 0.05 } || resolvedUp.values.any { it > 0.05 },
            )
        }
    }

    fun start(
        targets: List<ManagedPath>,
        protectSocket: ((Socket) -> Boolean)?,
        downloadMs: Long = 5_500L,
        uploadMs: Long = 4_000L,
        onTick: (Tick) -> Unit,
        onFinished: (finalDown: Map<String, Double>, finalUp: Map<String, Double>, hadAnyTraffic: Boolean) -> Unit,
    ) {
        stop()
        if (targets.isEmpty()) {
            onFinished(emptyMap(), emptyMap(), false)
            return
        }
        running.set(true)
        activeJob = scope.launch {
            val finalDown = ConcurrentHashMap<String, Double>()
            val finalUp = ConcurrentHashMap<String, Double>()
            var hadTraffic = false

            try {
                // Phase 1: Parallel Download across all target links simultaneously
                currentPhase = Phase.DOWNLOAD
                val dlTotals = runPhase(
                    phase = Phase.DOWNLOAD,
                    targets = targets,
                    durationMs = downloadMs,
                    streamsPerLink = 4,
                    protectSocket = protectSocket,
                    onTick = onTick,
                )
                for ((id, mbps) in dlTotals) {
                    finalDown[id] = mbps
                    if (mbps > 0.05) hadTraffic = true
                }

                if (!isActive || !running.get()) return@launch
                delay(200L)

                // Phase 2: Parallel Upload across all target links simultaneously
                currentPhase = Phase.UPLOAD
                val ulTotals = runPhase(
                    phase = Phase.UPLOAD,
                    targets = targets,
                    durationMs = uploadMs,
                    streamsPerLink = 3,
                    protectSocket = protectSocket,
                    onTick = onTick,
                )
                for ((id, mbps) in ulTotals) {
                    finalUp[id] = mbps
                    if (mbps > 0.05) hadTraffic = true
                }
            } catch (_: CancellationException) {
                // Cancelled cleanly
            } finally {
                running.set(false)
                currentPhase = Phase.IDLE
                onFinished(finalDown.toMap(), finalUp.toMap(), hadTraffic)
            }
        }
    }

    private suspend fun runPhase(
        phase: Phase,
        targets: List<ManagedPath>,
        durationMs: Long,
        streamsPerLink: Int,
        protectSocket: ((Socket) -> Boolean)?,
        maxBytesByLink: Map<String, Long> = emptyMap(),
        requestBytes: Int = 25_000_000,
        rampSkipNs: Long = 700_000_000L,
        onTick: (Tick) -> Unit,
    ): Map<String, Double> = coroutineScope {
        val counters = targets.associate { it.id to AtomicLong(0L) }
        val lastReported = targets.associate { it.id to AtomicLong(0L) }
        val windows = targets.associate { it.id to ArrayDeque<Pair<Long, Long>>() }
        val steadySamples = targets.associate { it.id to mutableListOf<Double>() }
        val phaseRunning = AtomicBoolean(true)
        val startNs = System.nanoTime()

        // Resolve speed host separately on each physical Network (cached per Network instance for zero-lag retries)
        val resolvedByLink = ConcurrentHashMap<String, java.net.InetAddress>()
        targets.map { path ->
            async(Dispatchers.IO) {
                val net = path.network ?: return@async
                val cached = dnsCache[net]
                if (cached != null) {
                    resolvedByLink[path.id] = cached
                    return@async
                }
                runCatching {
                    val all = net.getAllByName(SPEED_HOST)
                    val preferred = all.firstOrNull { it is Inet4Address } ?: all.firstOrNull()
                    if (preferred != null) {
                        dnsCache[net] = preferred
                        resolvedByLink[path.id] = preferred
                        DiagnosticsCollector.log(
                            "INFO",
                            "SpeedTest",
                            "Resolved $SPEED_HOST on ${path.id} (${path.displayName}) -> ${preferred.hostAddress}",
                        )
                    }
                }.onFailure { err ->
                    DiagnosticsCollector.log(
                        "WARN",
                        "SpeedTest",
                        "DNS resolve failed on ${path.id}: ${err.javaClass.simpleName}",
                    )
                }
            }
        }.awaitAll()

        // Launch parallel strictly-bound raw TLS streams per link
        val workers = targets.flatMap { path ->
            val counter = counters.getValue(path.id)
            val net = path.network
            val addr = resolvedByLink[path.id]
            val capBytes = maxBytesByLink[path.id] ?: Long.MAX_VALUE
            (0 until streamsPerLink).map { streamIdx ->
                async(Dispatchers.IO) {
                    if (net == null || addr == null) return@async
                    var consecutiveErrors = 0
                    while (isActive &&
                        phaseRunning.get() &&
                        running.get() &&
                        path.isBudgetOk() &&
                        counter.get() < capBytes
                    ) {
                        try {
                            if (phase == Phase.DOWNLOAD) {
                                streamRawTlsDownload(
                                    net,
                                    addr,
                                    protectSocket,
                                    counter,
                                    phaseRunning,
                                    capBytes,
                                    requestBytes,
                                )
                            } else {
                                streamRawTlsUpload(
                                    net,
                                    addr,
                                    protectSocket,
                                    counter,
                                    phaseRunning,
                                    capBytes,
                                    if (requestBytes < 8 * 1024 * 1024) requestBytes else 8 * 1024 * 1024,
                                )
                            }
                            consecutiveErrors = 0
                        } catch (err: Throwable) {
                            if (!phaseRunning.get() || !running.get()) break
                            dnsCache.remove(net)
                            consecutiveErrors++
                            if (consecutiveErrors == 1 && streamIdx == 0) {
                                val msg = "${phase.name} worker error on ${path.id}: ${err.javaClass.simpleName}: ${err.message}"
                                DiagnosticsCollector.log("WARN", "SpeedTest", msg)
                                Log.w("NetFuse", msg)
                            }
                            delay(150L)
                        }
                    }
                }
            }
        }

        // 10 Hz (100 ms) sliding-window speedometer sampler (450 ms window for crisp real-time needle)
        val windowNs = 450_000_000L
        val endMs = System.currentTimeMillis() + durationMs

        while (isActive && running.get() && System.currentTimeMillis() < endMs) {
            delay(100L)
            val nowNs = System.nanoTime()
            val downMap = LinkedHashMap<String, Double>()
            val upMap = LinkedHashMap<String, Double>()
            val deltaMap = LinkedHashMap<String, Long>()
            var allHitCap = maxBytesByLink.isNotEmpty()

            for (path in targets) {
                val curTotal = counters.getValue(path.id).get()
                val cap = maxBytesByLink[path.id] ?: Long.MAX_VALUE
                if (curTotal < cap) allHitCap = false
                val prevRep = lastReported.getValue(path.id).getAndSet(curTotal)
                val delta = (curTotal - prevRep).coerceAtLeast(0L)
                deltaMap[path.id] = delta

                val q = windows.getValue(path.id)
                q.addLast(nowNs to curTotal)
                while (q.size > 2 && (nowNs - q.first().first) > windowNs) {
                    q.removeFirst()
                }
                val oldest = q.first()
                val dtSec = ((nowNs - oldest.first) / 1_000_000_000.0).coerceAtLeast(0.08)
                val winBytes = (curTotal - oldest.second).coerceAtLeast(0L)
                val instantMbps = (winBytes * 8.0) / (dtSec * 1_000_000.0)

                // Collect steady-state samples after TCP slow-start ramp
                if ((nowNs - startNs) > rampSkipNs && instantMbps > 0.01) {
                    steadySamples.getValue(path.id).add(instantMbps)
                }

                // Avoid flashing 0.0 Mbps during initial TLS handshake before first byte arrives
                if (phase == Phase.DOWNLOAD) {
                    downMap[path.id] = if (curTotal == 0L) path.downMbps else instantMbps
                    upMap[path.id] = path.upMbps
                } else {
                    downMap[path.id] = path.downMbps
                    upMap[path.id] = if (curTotal == 0L) path.upMbps else instantMbps
                }
            }

            onTick(
                Tick(
                    phase = phase,
                    perLinkDownMbps = downMap,
                    perLinkUpMbps = upMap,
                    totalDownMbps = downMap.values.sum(),
                    totalUpMbps = upMap.values.sum(),
                    deltaBytesByLink = deltaMap,
                ),
            )
            if (allHitCap && (nowNs - startNs) > rampSkipNs + 200_000_000L) {
                break
            }
        }

        phaseRunning.set(false)
        workers.forEach { it.cancel() }
        runCatching { workers.awaitAll() }

        val elapsedSec = ((System.nanoTime() - startNs) / 1_000_000_000.0).coerceAtLeast(0.5)
        targets.associate { path ->
            val samples = steadySamples.getValue(path.id)
            val totalBytes = counters.getValue(path.id).get()
            val overallAvg = (totalBytes * 8.0) / (elapsedSec * 1_000_000.0)
            // Use 75th-percentile of post-ramp steady samples (matches M-Lab / Ookla speed reporting)
            val finalMbps = if (samples.size >= 4) {
                val sorted = samples.sorted()
                sorted[(sorted.size * 3 / 4).coerceIn(0, sorted.lastIndex)]
            } else {
                overallAvg
            }
            DiagnosticsCollector.log(
                "INFO",
                "SpeedTest",
                "${phase.name} ${path.id} (${path.displayName}): bytes=$totalBytes final=${"%.2f".format(finalMbps)} Mbps",
            )
            path.id to finalMbps
        }
    }

    private fun openBoundTlsSocket(
        network: Network,
        addr: java.net.InetAddress,
        protectSocket: ((Socket) -> Boolean)?,
    ): SSLSocket {
        val raw = Socket()
        protectSocket?.invoke(raw)
        network.bindSocket(raw)
        raw.tcpNoDelay = true
        raw.soTimeout = 3000
        runCatching { raw.receiveBufferSize = 1024 * 1024 }
        runCatching { raw.sendBufferSize = 512 * 1024 }
        raw.connect(InetSocketAddress(addr, SPEED_PORT), 2500)

        val sslFactory = SSLSocketFactory.getDefault() as SSLSocketFactory
        val ssl = sslFactory.createSocket(raw, SPEED_HOST, SPEED_PORT, true) as SSLSocket
        ssl.soTimeout = 3000
        runCatching {
            val params = ssl.sslParameters
            params.serverNames = listOf(SNIHostName(SPEED_HOST))
            ssl.sslParameters = params
        }
        ssl.startHandshake()
        return ssl
    }

    private fun streamRawTlsDownload(
        network: Network,
        addr: java.net.InetAddress,
        protectSocket: ((Socket) -> Boolean)?,
        counter: AtomicLong,
        keepGoing: AtomicBoolean,
        capBytes: Long = Long.MAX_VALUE,
        requestBytes: Int = 25_000_000,
    ) {
        val ssl = openBoundTlsSocket(network, addr, protectSocket)
        try {
            val out = ssl.outputStream
            val input = BufferedInputStream(ssl.inputStream, 65_536)
            val buf = ByteArray(65_536)

            // Reuse this pinned TLS socket for back-to-back downloads without slow-start stalls
            while (keepGoing.get() && running.get() && counter.get() < capBytes) {
                val req = "GET /__down?bytes=$requestBytes HTTP/1.1\r\n" +
                    "Host: $SPEED_HOST\r\n" +
                    "User-Agent: NetFuse/1.0\r\n" +
                    "Accept: */*\r\n" +
                    "Connection: keep-alive\r\n\r\n"
                out.write(req.toByteArray(Charsets.US_ASCII))
                out.flush()

                // Parse status line + headers
                val statusLine = readAsciiLine(input) ?: break
                if (!statusLine.contains("200")) break

                var contentLength = -1L
                var isChunked = false
                while (true) {
                    val line = readAsciiLine(input) ?: return
                    if (line.isEmpty()) break
                    val lower = line.lowercase()
                    if (lower.startsWith("content-length:")) {
                        contentLength = lower.removePrefix("content-length:").trim().toLongOrNull() ?: -1L
                    } else if (lower.startsWith("transfer-encoding:") && lower.contains("chunked")) {
                        isChunked = true
                    }
                }

                if (contentLength > 0L) {
                    var remaining = contentLength
                    while (remaining > 0L && keepGoing.get() && running.get() && counter.get() < capBytes) {
                        val toRead = minOf(buf.size.toLong(), remaining).toInt()
                        val n = input.read(buf, 0, toRead)
                        if (n <= 0) return
                        remaining -= n
                        counter.addAndGet(n.toLong())
                    }
                } else if (isChunked) {
                    while (keepGoing.get() && running.get() && counter.get() < capBytes) {
                        val sizeLine = readAsciiLine(input)?.trim() ?: return
                        val chunkSize = sizeLine.substringBefore(';').toIntOrNull(16) ?: return
                        if (chunkSize == 0) {
                            readAsciiLine(input) // trailing CRLF
                            break
                        }
                        var rem = chunkSize
                        while (rem > 0 && keepGoing.get() && running.get() && counter.get() < capBytes) {
                            val n = input.read(buf, 0, minOf(buf.size, rem))
                            if (n <= 0) return
                            rem -= n
                            counter.addAndGet(n.toLong())
                        }
                        readAsciiLine(input) // chunk CRLF
                    }
                } else {
                    while (keepGoing.get() && running.get() && counter.get() < capBytes) {
                        val n = input.read(buf)
                        if (n <= 0) break
                        counter.addAndGet(n.toLong())
                    }
                    break
                }
            }
        } finally {
            runCatching { ssl.close() }
        }
    }

    private fun streamRawTlsUpload(
        network: Network,
        addr: java.net.InetAddress,
        protectSocket: ((Socket) -> Boolean)?,
        counter: AtomicLong,
        keepGoing: AtomicBoolean,
        capBytes: Long = Long.MAX_VALUE,
        uploadBytes: Int = 8 * 1024 * 1024,
    ) {
        val ssl = openBoundTlsSocket(network, addr, protectSocket)
        try {
            val totalToSend = uploadBytes.coerceAtLeast(65_536)
            val req = "POST /__up HTTP/1.1\r\n" +
                "Host: $SPEED_HOST\r\n" +
                "User-Agent: NetFuse/1.0\r\n" +
                "Content-Type: application/octet-stream\r\n" +
                "Content-Length: $totalToSend\r\n" +
                "Connection: close\r\n\r\n"
            val out = ssl.outputStream
            out.write(req.toByteArray(Charsets.US_ASCII))
            val chunk = ByteArray(65_536) { (it and 0xFF).toByte() }
            var sent = 0
            while (sent < totalToSend && keepGoing.get() && running.get() && counter.get() < capBytes) {
                val toWrite = minOf(chunk.size, totalToSend - sent)
                out.write(chunk, 0, toWrite)
                sent += toWrite
                counter.addAndGet(toWrite.toLong())
            }
            out.flush()
            runCatching { readAsciiLine(BufferedInputStream(ssl.inputStream, 4096)) }
        } finally {
            runCatching { ssl.close() }
        }
    }

    private fun readAsciiLine(input: BufferedInputStream): String? {
        val sb = StringBuilder(64)
        var prev = -1
        while (true) {
            val b = input.read()
            if (b == -1) return if (sb.isEmpty()) null else sb.toString()
            if (b == '\n'.code) {
                if (prev == '\r'.code && sb.isNotEmpty()) {
                    sb.setLength(sb.length - 1)
                }
                return sb.toString()
            }
            sb.append(b.toChar())
            prev = b
            if (sb.length > 4096) return sb.toString()
        }
    }
}
