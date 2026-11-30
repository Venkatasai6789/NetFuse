package com.netfuse.netfuse.tunnel

import android.net.Network
import android.net.VpnService
import android.os.ParcelFileDescriptor
import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.errors.ErrorMapper
import com.netfuse.netfuse.errors.TunnelError
import com.netfuse.netfuse.net.LinkRegistry
import com.netfuse.netfuse.net.ManagedPath
import com.netfuse.netfuse.net.NetworkOrchestrator
import com.netfuse.netfuse.sched.EarliestCompletionFirstScheduler
import com.netfuse.netfuse.sched.PacketScheduler
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.InetSocketAddress
import java.nio.ByteBuffer
import java.util.ArrayDeque
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import kotlin.concurrent.thread

/**
 * Multi-path hot-path tunnel engine (ARCH §7.5, Prompts 18–19):
 * - Dedicated TUN reader thread with pooled direct buffer (zero per-packet allocation in loop)
 * - IPv6 containment: drops captured IPv6 packets when IPv6 egress is disabled (ADR-0003)
 * - Per-path receiver thread decrypting ChaCha20-Poly1305 AEAD, anti-replay check, ReorderBuffer -> TUN write
 * - 300 ms HealthMonitor PROBE loop detecting link loss in < 1 s (3 missed probes)
 */
class TunnelEngine(
    private val vpnService: VpnService,
    private val registry: LinkRegistry,
    private val orchestrator: NetworkOrchestrator,
    private val onError: (TunnelError) -> Unit,
    private val onPathHealthChanged: () -> Unit,
) {
    private val running = AtomicBoolean(false)
    private val txPacketNumber = AtomicLong(0L)
    @Volatile
    private var replayWindow = ReplayWindow(windowSize = 4096)
    private var scheduler: PacketScheduler = EarliestCompletionFirstScheduler()
    private var tunFd: ParcelFileDescriptor? = null
    private var tunOut: FileOutputStream? = null
    private var reorderBuffer: ReorderBuffer<ByteArray>? = null
    private var ticker: ScheduledExecutorService? = null

    @Volatile
    private var sessionId: Long = 0L

    @Volatile
    private var c2sKey: ByteArray = ByteArray(32)

    @Volatile
    private var s2cKey: ByteArray = ByteArray(32)

    @Volatile
    private var prevS2cKey: ByteArray? = null

    @Volatile
    private var ipv6DropMode: Boolean = true

    @Volatile
    private var activeUdpEndpoint: InetSocketAddress? = null

    @Volatile
    private var activeTcpEndpoint: InetSocketAddress? = null

    private val pathTxBytes = ConcurrentHashMap<String, AtomicLong>()
    private val pathRxBytes = ConcurrentHashMap<String, AtomicLong>()
    private val lastRateSample = ConcurrentHashMap<String, Triple<Long, Long, Long>>()
    private val lastProbeRxSample = ConcurrentHashMap<String, Pair<Long, Long>>()
    private val pathBoundNetworks = ConcurrentHashMap<String, Network>()
    private val pathVerifiedAck = ConcurrentHashMap<String, Boolean>()
    private val pathFallbackTried = ConcurrentHashMap<String, Boolean>()
    private val pathProbeWindows = ConcurrentHashMap<String, ArrayDeque<Boolean>>()
    private val pathLastDrainNs = ConcurrentHashMap<String, Long>()
    private val pathSyncLock = Any()

    fun verifiedPathIds(): Set<String> =
        pathVerifiedAck.entries.filter { it.value }.map { it.key }.toSet()

    fun hasAnyVerifiedPath(): Boolean =
        pathVerifiedAck.values.any { it }

    fun start(
        sessionId: Long,
        innerIp: String,
        tunnelDns: String,
        innerMtu: Int,
        serverEndpoint: InetSocketAddress,
        keys: ProtocolCodec.SessionKeys,
        tcpFallbackEndpoint: InetSocketAddress = serverEndpoint,
    ) {
        stop()
        this.replayWindow = ReplayWindow(windowSize = 4096)
        this.sessionId = sessionId
        this.c2sKey = keys.clientToServer.copyOf()
        this.s2cKey = keys.serverToClient.copyOf()
        this.txPacketNumber.set(0L)
        this.activeUdpEndpoint = serverEndpoint
        this.activeTcpEndpoint = tcpFallbackEndpoint
        pathTxBytes.clear()
        pathRxBytes.clear()
        lastRateSample.clear()
        lastProbeRxSample.clear()
        pathBoundNetworks.clear()
        pathVerifiedAck.clear()
        pathFallbackTried.clear()
        pathProbeWindows.clear()
        pathLastDrainNs.clear()
        lastProbeRxSample.clear()

        val builder = vpnService.Builder()
            .setSession("NetFuse")
            .addAddress(innerIp, 32)
            .addRoute("0.0.0.0", 0)
            .addRoute("::", 0) // Capture IPv6 so it can never leak outside the tunnel (ADR-0003)
            .addDnsServer(tunnelDns)
            .setMtu(innerMtu)
            .setBlocking(true)
            .apply {
                // Keep NetFuse's own control-plane HTTP calls, probes & speedtest outside TUN recursion.
                runCatching { addDisallowedApplication(vpnService.packageName) }
            }

        val fd = builder.establish() ?: run {
            onError(TunnelError.VpnPermissionDenied)
            return
        }
        tunFd = fd
        val out = FileOutputStream(fd.fileDescriptor)
        tunOut = out
        vpnService.setUnderlyingNetworks(registry.activeNetworks())

        val reorder = ReorderBuffer<ByteArray>(
            deliver = { innerIpPacket ->
                synchronized(out) {
                    runCatching { out.write(innerIpPacket) }
                }
            },
            timeoutMs = 280L,
        )
        reorderBuffer = reorder
        running.set(true)

        // Open bound transport for each discovered active link and probe immediately
        syncPaths()
        sendHealthProbes()

        // Dedicated TUN reader thread (pooled buffer, zero logging in hot loop)
        thread(name = "nf-tun-reader", isDaemon = true) {
            val input = FileInputStream(fd.fileDescriptor)
            val pooled = ByteArray(2048)
            while (running.get()) {
                val n = try {
                    input.read(pooled)
                } catch (_: Throwable) {
                    break
                }
                if (n <= 0) continue
                // Check IP version nibble (IPv6 = 6 -> contain/drop per ADR-0003)
                val ipVer = (pooled[0].toInt() ushr 4) and 0x0F
                if (ipVer == 6 && ipv6DropMode) continue

                drainVirtualQueues()
                val metrics = registry.all()
                    .filter {
                        it.pathTransport != null &&
                            it.state == "ready" &&
                            pathVerifiedAck[it.id] == true
                    }
                    .map { it.toMetrics() }
                if (metrics.isEmpty()) continue
                val isLatencyCritical = n <= 96
                if (isLatencyCritical) {
                    val pair = scheduler.chooseRedundantPair(metrics)
                    if (pair.isNotEmpty()) {
                        val pn = txPacketNumber.incrementAndGet()
                        val payload = pooled.copyOf(n)
                        for (chosen in pair) {
                            sendEncrypted(chosen.id, chosen.pathId, ProtocolCodec.TYPE_DATA, pn, payload)
                        }
                    }
                } else {
                    val chosen = scheduler.choose(metrics, n) ?: continue
                    val pn = txPacketNumber.incrementAndGet()
                    sendEncrypted(chosen.id, chosen.pathId, ProtocolCodec.TYPE_DATA, pn, pooled.copyOf(n))
                }
            }
        }

        // 10 ms reorder drain tick + 300 ms health probe loop
        val exec = Executors.newSingleThreadScheduledExecutor()
        ticker = exec
        exec.scheduleAtFixedRate({
            reorder.tick(System.currentTimeMillis())
        }, 10L, 10L, TimeUnit.MILLISECONDS)

        exec.scheduleAtFixedRate({
            sendHealthProbes()
        }, 300L, 300L, TimeUnit.MILLISECONDS)
    }

    /**
     * Dynamically reconciles bound per-link transports when links appear, re-attach,
     * change network handles, or toggle between Aggregate / Backup / Disabled.
     */
    fun syncPaths() {
        if (!running.get()) return
        val udpEp = activeUdpEndpoint ?: return
        val tcpEp = activeTcpEndpoint ?: udpEp
        val reorder = reorderBuffer ?: return

        synchronized(pathSyncLock) {
            for (path in registry.all()) {
                val net = path.network
                val usable = net != null && path.role != LinkRole.DISABLED && path.isBudgetOk() && path.state != "blocked"
                if (!usable) {
                    path.pathTransport?.let { runCatching { it.close() } }
                    path.pathTransport = null
                    pathBoundNetworks.remove(path.id)
                    pathVerifiedAck.remove(path.id)
                    path.queueBytes.set(0L)
                    continue
                }
                val alreadyBound = path.pathTransport != null && pathBoundNetworks[path.id] == net
                if (alreadyBound) continue

                path.pathTransport?.let { runCatching { it.close() } }
                path.pathTransport = null
                pathVerifiedAck[path.id] = false
                pathFallbackTried[path.id] = false
                path.missedProbes = 0
                path.queueBytes.set(0L)
                path.state = "probing"

                val opened = runCatching {
                    path.pathTransport = orchestrator.openBoundUdpTransport(vpnService, net, udpEp)
                    path.compatibilityMode = false
                    true
                }.getOrElse {
                    runCatching {
                        path.pathTransport = orchestrator.openBoundTcpFallback(vpnService, net, tcpEp)
                        path.compatibilityMode = true
                        pathFallbackTried[path.id] = true
                        true
                    }.getOrDefault(false)
                }

                if (opened && path.pathTransport != null) {
                    pathBoundNetworks[path.id] = net
                    spawnPathReceiver(path, reorder)
                    sendSingleProbe(path)
                } else {
                    path.state = "lost"
                }
            }
            runCatching { vpnService.setUnderlyingNetworks(registry.activeNetworks()) }
        }
    }

    private fun drainVirtualQueues() {
        val nowNs = System.nanoTime()
        for (path in registry.all()) {
            val prev = pathLastDrainNs.put(path.id, nowNs) ?: continue
            val dtSec = ((nowNs - prev) / 1_000_000_000.0).coerceIn(0.0, 2.0)
            val measuredMbps = when {
                path.upMbps > 0.5 -> path.upMbps
                path.linkCapacityUpMbps > 0.5 -> path.linkCapacityUpMbps
                else -> 10.0
            }
            val rateBps = measuredMbps * 1_000_000.0
            val drainBytes = (dtSec * (rateBps / 8.0)).toLong()
            if (drainBytes > 0L) {
                val cur = path.queueBytes.get()
                if (cur > 0L) {
                    path.queueBytes.set((cur - drainBytes).coerceAtLeast(0L))
                }
            }
        }
    }

    private fun roleByteFor(role: LinkRole): Byte = when (role) {
        LinkRole.AGGREGATE -> 0
        LinkRole.BACKUP_ONLY -> 1
        LinkRole.DISABLED -> 2
    }

    private fun sendSingleProbe(path: ManagedPath) {
        val nowNs = System.nanoTime()
        val rxNow = pathRxBytes[path.id]?.get() ?: 0L
        val prev = lastProbeRxSample.put(path.id, nowNs to rxNow)
        if (prev != null) {
            val dtSec = (nowNs - prev.first) / 1_000_000_000.0
            val rxDelta = (rxNow - prev.second).coerceAtLeast(0L)
            // Ignore probe-only idle ticks (< 4 KB); update EMA when real data is flowing.
            if (dtSec >= 0.1 && rxDelta > 4096L) {
                val instMbps = (rxDelta * 8.0) / (dtSec * 1_000_000.0)
                path.downMbps = if (path.downMbps > 0.2) {
                    path.downMbps * 0.6 + instMbps * 0.4
                } else {
                    instMbps
                }
            }
        }
        val fallbackCap = if (path.unmetered) {
            path.linkCapacityDownMbps
        } else {
            // Android telephony HAL often reports inflated LTE capacity (e.g. 125 Mbps).
            path.linkCapacityDownMbps.coerceAtMost(30.0)
        }
        val downMbps = when {
            path.downMbps > 0.2 -> path.downMbps
            fallbackCap > 0.5 -> fallbackCap
            else -> 20.0
        }
        val downX10 = (downMbps * 10.0).toLong().coerceIn(1L, 50_000L).toInt()
        val flags: Byte = if (path.unmetered) 1 else 0
        val rttShort = path.rttMs.coerceIn(0, 65_000).toShort()
        val probeBuf = ByteBuffer.allocate(16)
            .putLong(System.currentTimeMillis())
            .put(roleByteFor(path.role))
            .put(flags)
            .putInt(downX10)
            .putShort(rttShort)
            .array()
        val pn = txPacketNumber.incrementAndGet()
        sendEncrypted(path.id, path.pathId, ProtocolCodec.TYPE_PROBE, pn, probeBuf)
    }

    private fun recordProbeResult(path: ManagedPath, ok: Boolean) {
        val q = pathProbeWindows.computeIfAbsent(path.id) { ArrayDeque() }
        synchronized(q) {
            q.addLast(ok)
            while (q.size > 20) q.removeFirst()
            val failures = q.count { !it }
            path.lossPercent = ((failures.toDouble() / q.size.toDouble()) * 100.0).coerceIn(0.0, 100.0)
        }
    }

    private fun sendEncrypted(
        linkId: String,
        pathId: Byte,
        type: Byte,
        pn: Long,
        plaintext: ByteArray,
    ) {
        val path = registry.get(linkId) ?: return
        val transport = path.pathTransport ?: return
        runCatching {
            val frame = ProtocolCodec.seal(c2sKey, type, pathId, sessionId, pn, plaintext)
            transport.send(frame, frame.size)
            pathTxBytes.computeIfAbsent(linkId) { AtomicLong(0L) }.addAndGet(frame.size.toLong())
            if (type == ProtocolCodec.TYPE_DATA) {
                path.queueBytes.addAndGet(frame.size.toLong())
            }
            registry.recordBytes(linkId, frame.size.toLong())
        }.onFailure {
            path.missedProbes++
        }
    }

    private fun spawnPathReceiver(path: ManagedPath, reorder: ReorderBuffer<ByteArray>) {
        val boundTransport = path.pathTransport ?: return
        thread(name = "nf-rx-${path.id}", isDaemon = true) {
            val rxBuf = ByteArray(2048)
            while (running.get() && path.pathTransport === boundTransport) {
                val len = try {
                    boundTransport.receive(rxBuf)
                } catch (_: Throwable) {
                    if (!running.get() || path.pathTransport !== boundTransport) break
                    continue
                }
                if (len < ProtocolCodec.HEADER_LEN + ProtocolCodec.TAG_LEN) continue
                val header = ProtocolCodec.parseHeader(rxBuf, 0, len) ?: continue
                if (header.sessionId != sessionId) continue
                if (replayWindow.seen(header.packetNumber)) continue

                val decrypted = runCatching {
                    ProtocolCodec.open(s2cKey, rxBuf, 0, len)
                }.recoverCatching {
                    val prev = prevS2cKey ?: throw it
                    ProtocolCodec.open(prev, rxBuf, 0, len)
                }.getOrElse { err ->
                    val mapped = ErrorMapper.from(err)
                    if (mapped is TunnelError.HandshakeRejected) {
                        stop()
                        onError(mapped)
                    }
                    continue
                }

                // Mark replay bitmap ONLY after AEAD Poly1305 tag verification succeeds
                replayWindow.mark(header.packetNumber)
                pathRxBytes.computeIfAbsent(path.id) { AtomicLong(0L) }.addAndGet(len.toLong())
                registry.recordBytes(path.id, len.toLong())
                path.missedProbes = 0

                val payload = decrypted.second
                when (header.type) {
                    ProtocolCodec.TYPE_DATA -> {
                        reorder.onPacket(header.packetNumber, payload, System.currentTimeMillis())
                    }
                    ProtocolCodec.TYPE_PROBE_ACK -> {
                        if (payload.size >= 8) {
                            val sentTs = ByteBuffer.wrap(payload, 0, 8).long
                            val rtt = (System.currentTimeMillis() - sentTs).coerceIn(1L, 2000L).toInt()
                            path.rttMs = if (path.rttMs == 0) rtt else ((path.rttMs * 7 + rtt * 3) / 10)
                            recordProbeResult(path, ok = true)
                            val wasVerified = pathVerifiedAck.put(path.id, true) == true
                            if (!wasVerified || path.state != "ready") {
                                path.state = "ready"
                                onPathHealthChanged()
                            }
                        }
                    }
                }
            }
        }
    }

    /**
     * Samples live decrypted/encrypted tunnel throughput in Mbps per link (`downMbps to upMbps`).
     */
    fun samplePathRates(): Map<String, Pair<Double, Double>> {
        val nowNs = System.nanoTime()
        val result = mutableMapOf<String, Pair<Double, Double>>()
        for (path in registry.all()) {
            val rx = pathRxBytes[path.id]?.get() ?: 0L
            val tx = pathTxBytes[path.id]?.get() ?: 0L
            val prev = lastRateSample.put(path.id, Triple(nowNs, rx, tx))
            if (prev == null) {
                result[path.id] = 0.0 to 0.0
                continue
            }
            val dtSec = ((nowNs - prev.first) / 1_000_000_000.0).coerceAtLeast(0.05)
            val downMbps = ((rx - prev.second).coerceAtLeast(0L) * 8.0) / (dtSec * 1_000_000.0)
            val upMbps = ((tx - prev.third).coerceAtLeast(0L) * 8.0) / (dtSec * 1_000_000.0)
            result[path.id] = downMbps to upMbps
        }
        return result
    }

    private fun sendHealthProbes() {
        if (!running.get()) return
        val tcpEp = activeTcpEndpoint
        val reorder = reorderBuffer
        var changed = false
        for (path in registry.all()) {
            if (path.pathTransport == null) continue
            path.missedProbes++
            if (path.missedProbes >= 2) {
                recordProbeResult(path, ok = false)
            }
            // If UDP is silently blocked (3 missed probes = 900 ms), try TCP/8443 fallback once before marking lost.
            val pathNet = path.network
            if (path.missedProbes == 3 &&
                !path.compatibilityMode &&
                pathFallbackTried[path.id] != true &&
                tcpEp != null &&
                reorder != null &&
                pathNet != null
            ) {
                pathFallbackTried[path.id] = true
                val switched = runCatching {
                    val tcpTransport = orchestrator.openBoundTcpFallback(vpnService, pathNet, tcpEp, timeoutMs = 1500)
                    path.pathTransport?.let { runCatching { it.close() } }
                    path.pathTransport = tcpTransport
                    path.compatibilityMode = true
                    path.missedProbes = 0
                    spawnPathReceiver(path, reorder)
                    true
                }.getOrDefault(false)
                if (switched) {
                    sendSingleProbe(path)
                    continue
                }
            }
            if (path.missedProbes >= 3 && path.state != "lost") {
                pathVerifiedAck[path.id] = false
                path.state = "lost"
                changed = true
            }
            sendSingleProbe(path)
        }
        if (changed) onPathHealthChanged()
    }

    /** Zero-drop epoch rekeying (Prompt 19): accepts both old & new S2C keys briefly. */
    fun rotateKeys(next: ProtocolCodec.SessionKeys) {
        prevS2cKey = s2cKey
        c2sKey = next.clientToServer.copyOf()
        s2cKey = next.serverToClient.copyOf()
    }

    fun stop() {
        running.set(false)
        ticker?.shutdownNow()
        ticker = null
        activeUdpEndpoint = null
        activeTcpEndpoint = null
        pathBoundNetworks.clear()
        pathVerifiedAck.clear()
        pathFallbackTried.clear()
        pathProbeWindows.clear()
        pathLastDrainNs.clear()
        lastProbeRxSample.clear()
        registry.closeAllTransports()
        runCatching { tunFd?.close() }
        tunFd = null
        tunOut = null
        reorderBuffer = null
    }
}
