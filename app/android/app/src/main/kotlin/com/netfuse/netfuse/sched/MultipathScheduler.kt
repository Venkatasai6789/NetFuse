package com.netfuse.netfuse.sched

import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.bridge.LinkTransport
import kotlin.math.max
import kotlin.math.min
import kotlin.random.Random

data class PathMetrics(
    val id: String,
    val pathId: Byte,
    val transport: LinkTransport,
    val role: LinkRole,
    val ready: Boolean,
    val budgetOk: Boolean,
    val unmetered: Boolean,
    val estRateBps: Double,
    val rttMs: Double,
    val jitterMs: Double,
    val lossPercent: Double,
    val queueBytes: Long,
    val queueCapBytes: Long = 512 * 1024L,
)

interface PacketScheduler {
    fun choose(paths: List<PathMetrics>, packetLen: Int): PathMetrics?
    fun chooseRedundantPair(paths: List<PathMetrics>): List<PathMetrics> {
        val eligible = eligiblePaths(paths)
        return eligible.sortedBy { it.rttMs }.take(2)
    }
}

internal fun eligiblePaths(paths: List<PathMetrics>): List<PathMetrics> {
    val primary = paths.filter {
        it.ready && it.role == LinkRole.AGGREGATE && it.budgetOk && it.queueBytes < it.queueCapBytes
    }
    if (primary.isNotEmpty()) return primary
    return paths.filter {
        it.ready && it.role == LinkRole.BACKUP_ONLY && it.budgetOk && it.queueBytes < it.queueCapBytes
    }
}

/**
 * v1 Scheduler: weighted round robin proportional to estimated delivery rate (ARCH §10.2).
 * Kept selectable via remote config flag for instant rollback.
 */
class WeightedRoundRobinScheduler : PacketScheduler {
    private var cursor = 0L

    override fun choose(paths: List<PathMetrics>, packetLen: Int): PathMetrics? {
        val candidates = eligiblePaths(paths)
        if (candidates.isEmpty()) return null
        val weights = candidates.map { max(1L, (it.estRateBps / 1_000_000.0).toLong()) }
        val total = weights.sum()
        var slot = (cursor++ % total)
        for (i in candidates.indices) {
            if (slot < weights[i]) return candidates[i]
            slot -= weights[i]
        }
        return candidates.first()
    }
}

/**
 * v2 Scheduler: Earliest-Completion-First (ECF) minimizing `(queueBytes + len) / estRate + RTT/2` (ARCH §10.2).
 */
class EarliestCompletionFirstScheduler : PacketScheduler {
    override fun choose(paths: List<PathMetrics>, packetLen: Int): PathMetrics? {
        val candidates = eligiblePaths(paths)
        if (candidates.isEmpty()) return null
        return candidates.minByOrNull { p ->
            val transmitSec = (p.queueBytes + packetLen) * 8.0 / max(p.estRateBps, 1.0)
            val oneWaySec = p.rttMs / 2000.0
            // Gentle 5% preference for unmetered paths when completion times tie
            val unmeteredBias = if (p.unmetered) 0.95 else 1.0
            (transmitSec + oneWaySec) * unmeteredBias
        }
    }
}

/**
 * Smart Mode evaluator (ARCH §10.5, ADR-0003) + exponential backoff with equal jitter (Prompt 19).
 */
class SmartModeController(
    private val tailTolerance: Double = 1.25,
    private val minGainRatio: Double = 1.10,
) {
    data class PerfWindow(val goodputMbps: Double, val p95RttMs: Double)

    @Volatile
    var pausedUntilMs: Long = 0L
        private set

    fun forceBondingFor(minutes: Int, nowMs: Long = System.currentTimeMillis()) {
        pausedUntilMs = if (minutes <= 0) 0L else nowMs + minutes * 60_000L
    }

    fun isForcePaused(nowMs: Long = System.currentTimeMillis()): Boolean = nowMs < pausedUntilMs

    fun shouldBond(
        bonded: PerfWindow,
        bestSingle: PerfWindow,
        nowMs: Long = System.currentTimeMillis(),
    ): Boolean {
        if (isForcePaused(nowMs)) return true
        if (bestSingle.goodputMbps <= 0.1) return true
        return bonded.goodputMbps >= bestSingle.goodputMbps * minGainRatio &&
            bonded.p95RttMs <= bestSingle.p95RttMs * tailTolerance
    }

    companion object {
        /** Equal-jitter exponential backoff capped at 30 seconds (Prompt 19). */
        fun backoffMs(attempt: Int, rng: Random = Random.Default): Long {
            val cap = min(30_000L, 500L shl attempt.coerceIn(0, 6))
            return cap / 2 + rng.nextLong(cap / 2 + 1)
        }
    }
}
