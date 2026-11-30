package com.netfuse.netfuse.net

import android.net.TrafficStats
import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.bridge.LinkTransport
import com.netfuse.netfuse.session.DailyUsageStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlin.math.exp

/**
 * Android 15/16 cache-aware real-time throughput estimator.
 *
 * Android's Connectivity module caches [TrafficStats] counters for ~950 ms
 * (`TrafficStatsRateLimitCacheConfig{expiryDurationMs: 950}`). Naive sub-second
 * sliding windows see zero deltas on plateau ticks and double spikes on refresh ticks.
 *
 * This estimator:
 * - Computes true Mbps only on actual counter advances using exact elapsed time.
 * - Holds smoothly inside [cacheHoldNs] (1.35 s) so values never falsely drop to 0.
 * - Smoothly decays toward 0.0 Mbps once genuinely idle past [cacheHoldNs] (never stuck).
 * - Uses asymmetric EMA smoothing for fluid 5 Hz display without jitter or square-wave artifacts.
 * - Safely handles counter resets or [TrafficStats.UNSUPPORTED] (-1) reads.
 */
class CacheAwareRateEstimator(
    private val cacheHoldNs: Long = 1_350_000_000L,
    private val idleBucketSec: Double = 1.0,
    private val riseAlpha: Double = 0.50,
    private val fallAlpha: Double = 0.44,
    private val zeroSnapMbps: Double = 0.005,
) {
    private var initialized = false
    private var lastBytes = 0L
    private var lastChangeNs = 0L
    private var lastSampleNs = 0L
    private var wasIdle = true
    private var targetMbps = 0.0
    private var displayMbps = 0.0

    data class UpdateResult(
        val deltaBytes: Long,
        val rateMbps: Double,
    )

    fun reset() {
        initialized = false
        lastBytes = 0L
        lastChangeNs = 0L
        lastSampleNs = 0L
        wasIdle = true
        targetMbps = 0.0
        displayMbps = 0.0
    }

    /**
     * Re-anchors the baseline counter without resetting the smooth display rate
     * (used when handing over from an explicit speed test back to live TrafficStats).
     */
    fun reanchor(rawBytes: Long, nowNs: Long) {
        if (rawBytes < 0L) return
        initialized = true
        lastBytes = rawBytes
        lastChangeNs = nowNs
        lastSampleNs = nowNs
        wasIdle = false
    }

    /**
     * Updates the estimator from a raw monotonic byte counter (e.g. [TrafficStats]).
     */
    fun sampleCounter(rawBytes: Long, nowNs: Long): UpdateResult {
        if (rawBytes < 0L) {
            return UpdateResult(0L, displayMbps)
        }
        if (!initialized) {
            initialized = true
            lastBytes = rawBytes
            lastChangeNs = nowNs
            lastSampleNs = nowNs
            wasIdle = true
            targetMbps = 0.0
            displayMbps = 0.0
            return UpdateResult(0L, 0.0)
        }

        val stepDtSec = ((nowNs - lastSampleNs) / 1_000_000_000.0).coerceIn(0.05, 5.0)
        lastSampleNs = nowNs

        // Counter reset (interface bounce / modem restart)
        if (rawBytes < lastBytes) {
            lastBytes = rawBytes
            lastChangeNs = nowNs
            return UpdateResult(0L, smoothStep(stepDtSec))
        }

        val delta = rawBytes - lastBytes
        if (delta > 0L) {
            val rawElapsedSec = (nowNs - lastChangeNs) / 1_000_000_000.0
            val effectiveDtSec = if (wasIdle) {
                rawElapsedSec.coerceIn(0.20, idleBucketSec)
            } else {
                rawElapsedSec.coerceIn(0.20, 3.0)
            }
            val measuredMbps = (delta * 8.0) / (effectiveDtSec * 1_000_000.0)
            targetMbps = measuredMbps
            lastBytes = rawBytes
            lastChangeNs = nowNs
            wasIdle = false
            return UpdateResult(delta, smoothStep(stepDtSec))
        }

        // Zero byte delta on this poll
        val sinceChangeNs = nowNs - lastChangeNs
        if (sinceChangeNs >= cacheHoldNs) {
            wasIdle = true
            // Smooth exponential decay once past Android's 950 ms TrafficStats cache window
            val decayFactor = exp(-stepDtSec / 0.25)
            targetMbps *= decayFactor
            if (targetMbps < zeroSnapMbps) {
                targetMbps = 0.0
            }
        }
        return UpdateResult(0L, smoothStep(stepDtSec))
    }

    /**
     * Feeds an already-computed instantaneous Mbps rate (e.g. from [TunnelEngine] per-path counters)
     * through the same smooth asymmetric EMA curve.
     */
    fun sampleDirectMbps(instantMbps: Double, nowNs: Long): Double {
        val stepDtSec = if (lastSampleNs == 0L) {
            0.20
        } else {
            ((nowNs - lastSampleNs) / 1_000_000_000.0).coerceIn(0.05, 5.0)
        }
        lastSampleNs = nowNs
        val safe = instantMbps.coerceAtLeast(0.0)
        targetMbps = if (safe < zeroSnapMbps) 0.0 else safe
        if (safe > 0.0) {
            lastChangeNs = nowNs
            wasIdle = false
        }
        return smoothStep(stepDtSec)
    }

    private fun smoothStep(stepDtSec: Double): Double {
        val alpha = if (targetMbps >= displayMbps) riseAlpha else fallAlpha
        // Scale alpha gently for non-200ms ticks so 5 Hz and 1 Hz behave consistently
        val scaledAlpha = (1.0 - Math.pow(1.0 - alpha, (stepDtSec / 0.20).coerceIn(0.4, 4.0)))
            .coerceIn(0.08, 0.92)
        displayMbps += (targetMbps - displayMbps) * scaledAlpha
        if (displayMbps < zeroSnapMbps && targetMbps == 0.0) {
            displayMbps = 0.0
        }
        return displayMbps
    }

    fun currentMbps(): Double = displayMbps
}

/**
 * Continuous real-time traffic & per-network daily data usage monitor.
 *
 * Tracks genuine Android OS [TrafficStats] across Wi-Fi, Cellular, Ethernet, and Bluetooth
 * continuously (both before and during VPN sessions), persists real bytes into [DailyUsageStore],
 * and feeds smooth non-stuttering real-time speeds into [LinkRegistry] — never sticking on
 * stale values and never injecting simulated or random traffic.
 */
class LiveTrafficMonitor(
    private val registry: LinkRegistry,
    private val usageStore: DailyUsageStore,
    private val defaultNonCellularTransport: () -> LinkTransport?,
    private val isUiVisible: () -> Boolean,
    private val isSpeedTestRunning: () -> Boolean,
    private val remoteTunnelRatesProvider: () -> Map<String, Pair<Double, Double>>?,
    private val onUpdated: () -> Unit,
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var job: Job? = null

    private val mobRxEst = CacheAwareRateEstimator()
    private val mobTxEst = CacheAwareRateEstimator()
    private val nonMobRxEst = CacheAwareRateEstimator()
    private val nonMobTxEst = CacheAwareRateEstimator()
    private val perLinkDownEst = java.util.concurrent.ConcurrentHashMap<String, CacheAwareRateEstimator>()
    private val perLinkUpEst = java.util.concurrent.ConcurrentHashMap<String, CacheAwareRateEstimator>()

    @Volatile
    private var prevTotalRx = -1L

    @Volatile
    private var prevTotalTx = -1L

    @Volatile
    private var prevMobRx = -1L

    @Volatile
    private var prevMobTx = -1L

    @Volatile
    private var cumNonMobRx = 0L

    @Volatile
    private var cumNonMobTx = 0L

    @Volatile
    private var wasSpeedTestRunning = false

    fun start() {
        if (job?.isActive == true) return
        job = scope.launch {
            usageStore.loadIfNeeded()
            syncStoredUsageIntoRegistry()

            var flushCounter = 0
            var prevSampleNs = System.nanoTime()
            while (isActive) {
                val intervalMs = if (isUiVisible()) 200L else 1_000L
                delay(intervalMs)

                val nowNs = System.nanoTime()
                val elapsedSec = ((nowNs - prevSampleNs) / 1_000_000_000.0).coerceAtLeast(0.1)
                prevSampleNs = nowNs

                val curTotalRx = TrafficStats.getTotalRxBytes()
                val curTotalTx = TrafficStats.getTotalTxBytes()
                val curMobRx = TrafficStats.getMobileRxBytes()
                val curMobTx = TrafficStats.getMobileTxBytes()

                val rawTotalRx = rawPositiveDelta(prevTotalRx, curTotalRx)
                val rawTotalTx = rawPositiveDelta(prevTotalTx, curTotalTx)
                val rawMobRx = rawPositiveDelta(prevMobRx, curMobRx)
                val rawMobTx = rawPositiveDelta(prevMobTx, curMobTx)

                val stepTotalRx = sanitizeTrafficDelta(prevTotalRx, curTotalRx, elapsedSec)
                val stepTotalTx = sanitizeTrafficDelta(prevTotalTx, curTotalTx, elapsedSec)
                val stepMobRx = sanitizeTrafficDelta(prevMobRx, curMobRx, elapsedSec)
                val stepMobTx = sanitizeTrafficDelta(prevMobTx, curMobTx, elapsedSec)

                if (curTotalRx >= 0L) prevTotalRx = curTotalRx
                if (curTotalTx >= 0L) prevTotalTx = curTotalTx
                if (curMobRx >= 0L) prevMobRx = curMobRx
                if (curMobTx >= 0L) prevMobTx = curMobTx

                // Re-anchor rate estimators if Android reported an impossible boot/re-attach jump.
                if (rawMobRx > 0L && stepMobRx == 0L && curMobRx >= 0L) mobRxEst.reanchor(curMobRx, nowNs)
                if (rawMobTx > 0L && stepMobTx == 0L && curMobTx >= 0L) mobTxEst.reanchor(curMobTx, nowNs)

                val stepNonMobRx = (stepTotalRx - stepMobRx).coerceAtLeast(0L)
                val stepNonMobTx = (stepTotalTx - stepMobTx).coerceAtLeast(0L)
                cumNonMobRx += stepNonMobRx
                cumNonMobTx += stepNonMobTx
                if (rawTotalRx > 0L && stepTotalRx == 0L) nonMobRxEst.reanchor(cumNonMobRx, nowNs)
                if (rawTotalTx > 0L && stepTotalTx == 0L) nonMobTxEst.reanchor(cumNonMobTx, nowNs)

                // Always keep real daily usage updated from genuine TrafficStats deltas,
                // except when TunnelEngine is counting encrypted tunnel packets directly.
                val remoteRates = remoteTunnelRatesProvider()
                val inSpeedTest = isSpeedTestRunning()

                if (remoteRates == null) {
                    recordTransportDelta(LinkTransport.CELLULAR, stepMobRx + stepMobTx)
                    val nonCellTransport = resolveNonCellularTarget()
                    if (nonCellTransport != null) {
                        recordTransportDelta(nonCellTransport, stepNonMobRx + stepNonMobTx)
                    }
                } else {
                    // Sync TunnelEngine-recorded bytes into DailyUsageStore
                    syncRegistryTotalsIntoStore()
                }

                // If an explicit SpeedTestEngine run is active, re-anchor estimators seamlessly
                // without overwriting SpeedTestEngine's live per-socket callback speeds.
                if (inSpeedTest) {
                    wasSpeedTestRunning = true
                    if (curMobRx >= 0L) mobRxEst.reanchor(curMobRx, nowNs)
                    if (curMobTx >= 0L) mobTxEst.reanchor(curMobTx, nowNs)
                    nonMobRxEst.reanchor(cumNonMobRx, nowNs)
                    nonMobTxEst.reanchor(cumNonMobTx, nowNs)
                    continue
                } else if (wasSpeedTestRunning) {
                    wasSpeedTestRunning = false
                    if (curMobRx >= 0L) mobRxEst.reanchor(curMobRx, nowNs)
                    if (curMobTx >= 0L) mobTxEst.reanchor(curMobTx, nowNs)
                    nonMobRxEst.reanchor(cumNonMobRx, nowNs)
                    nonMobTxEst.reanchor(cumNonMobTx, nowNs)
                }

                val mobDownMbps = mobRxEst.sampleCounter(curMobRx, nowNs).rateMbps
                val mobUpMbps = mobTxEst.sampleCounter(curMobTx, nowNs).rateMbps
                val nonMobDownMbps = nonMobRxEst.sampleCounter(cumNonMobRx, nowNs).rateMbps
                val nonMobUpMbps = nonMobTxEst.sampleCounter(cumNonMobTx, nowNs).rateMbps

                val allPaths = registry.all()
                val nonCellTarget = resolveNonCellularTarget()

                for (path in allPaths) {
                    if (path.state != "ready" || path.role == LinkRole.DISABLED || !path.isBudgetOk()) {
                        path.downMbps = 0.0
                        path.upMbps = 0.0
                        continue
                    }

                    if (remoteRates != null) {
                        val (rawD, rawU) = remoteRates[path.id] ?: (0.0 to 0.0)
                        val dEst = perLinkDownEst.computeIfAbsent(path.id) { CacheAwareRateEstimator() }
                        val uEst = perLinkUpEst.computeIfAbsent(path.id) { CacheAwareRateEstimator() }
                        path.downMbps = dEst.sampleDirectMbps(rawD, nowNs)
                        path.upMbps = uEst.sampleDirectMbps(rawU, nowNs)
                    } else {
                        when (path.transport) {
                            LinkTransport.CELLULAR -> {
                                path.downMbps = mobDownMbps
                                path.upMbps = mobUpMbps
                            }
                            nonCellTarget -> {
                                path.downMbps = nonMobDownMbps
                                path.upMbps = nonMobUpMbps
                            }
                            else -> {
                                path.downMbps = 0.0
                                path.upMbps = 0.0
                            }
                        }
                    }
                }

                if (flushCounter++ % 15 == 0) {
                    usageStore.flushIfDirty()
                }
                onUpdated()
            }
        }
    }

    fun syncStoredUsageIntoRegistry() {
        for (path in registry.all()) {
            val stored = usageStore.todayBytesFor(path.transport)
            if (stored > path.bytesUsedToday.get()) {
                path.bytesUsedToday.set(stored)
            }
        }
    }

    suspend fun flushNow() {
        usageStore.flushIfDirty()
    }

    fun stop() {
        job?.cancel()
        job = null
    }

    private fun resolveNonCellularTarget(): LinkTransport? {
        val readyNonCell = registry.all()
            .filter { it.state == "ready" && it.transport != LinkTransport.CELLULAR }
        if (readyNonCell.isEmpty()) return null
        if (readyNonCell.size == 1) return readyNonCell.first().transport
        val def = defaultNonCellularTransport()
        if (def != null && readyNonCell.any { it.transport == def }) return def
        return readyNonCell.firstOrNull { it.transport == LinkTransport.ETHERNET }?.transport
            ?: readyNonCell.firstOrNull { it.transport == LinkTransport.WIFI }?.transport
            ?: readyNonCell.first().transport
    }

    private fun recordTransportDelta(transport: LinkTransport, deltaBytes: Long) {
        if (deltaBytes <= 0L) return
        val newTotal = usageStore.recordBytes(transport, deltaBytes)
        for (path in registry.all()) {
            if (path.transport == transport) {
                val cur = path.bytesUsedToday.get()
                if (newTotal > cur) {
                    registry.recordBytes(path.id, newTotal - cur)
                }
            }
        }
    }

    private fun syncRegistryTotalsIntoStore() {
        for (path in registry.all()) {
            val currentPathBytes = path.bytesUsedToday.get()
            val stored = usageStore.todayBytesFor(path.transport)
            if (currentPathBytes > stored) {
                usageStore.recordBytes(path.transport, currentPathBytes - stored)
            }
        }
    }

    private fun rawPositiveDelta(prev: Long, cur: Long): Long {
        if (prev < 0L || cur < 0L || cur <= prev) return 0L
        return cur - prev
    }

    companion object {
        private const val FIRST_ZERO_JUMP_GUARD_BYTES = 16L * 1024L * 1024L // 16 MB
        private const val MAX_PLAUSIBLE_BYTES_PER_SEC = 375_000_000.0 // 3 Gbps burst ceiling

        /**
         * Guards against Android `TrafficStats` returning `0` while an interface is down and then
         * jumping straight to boot-cumulative gigabytes when the radio re-attaches.
         */
        fun sanitizeTrafficDelta(prev: Long, cur: Long, elapsedSec: Double): Long {
            if (prev < 0L || cur < 0L || cur <= prev) return 0L
            val delta = cur - prev
            if (prev == 0L && delta > FIRST_ZERO_JUMP_GUARD_BYTES) return 0L
            val maxPlausible = (elapsedSec.coerceAtLeast(0.2) * MAX_PLAUSIBLE_BYTES_PER_SEC).toLong()
            if (delta > maxPlausible) return 0L
            return delta
        }
    }
}
