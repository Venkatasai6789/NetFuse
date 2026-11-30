package com.netfuse.netfuse

import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.bridge.LinkTransport
import com.netfuse.netfuse.sched.EarliestCompletionFirstScheduler
import com.netfuse.netfuse.sched.PathMetrics
import com.netfuse.netfuse.sched.SmartModeController
import com.netfuse.netfuse.sched.WeightedRoundRobinScheduler
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.random.Random

class SchedulerAndSmartModeTest {
    private fun makePath(
        id: String,
        role: LinkRole = LinkRole.AGGREGATE,
        ready: Boolean = true,
        budgetOk: Boolean = true,
        unmetered: Boolean = true,
        estRateMbps: Double = 100.0,
        rttMs: Double = 15.0,
        queueBytes: Long = 0L,
    ) = PathMetrics(
        id = id,
        pathId = id.hashCode().toByte(),
        transport = if (unmetered) LinkTransport.WIFI else LinkTransport.CELLULAR,
        role = role,
        ready = ready,
        budgetOk = budgetOk,
        unmetered = unmetered,
        estRateBps = estRateMbps * 1_000_000.0,
        rttMs = rttMs,
        jitterMs = 3.0,
        lossPercent = 0.2,
        queueBytes = queueBytes,
    )

    @Test
    fun schedulersNeverPickDisabledOrOverBudgetPathsAndFallbackToBackup() {
        val schedulers = listOf(
            WeightedRoundRobinScheduler(),
            EarliestCompletionFirstScheduler(),
        )
        val disabledWifi = makePath("wifi", role = LinkRole.DISABLED)
        val overBudgetCell = makePath("cell", role = LinkRole.AGGREGATE, budgetOk = false, unmetered = false)
        val backupEth = makePath("eth", role = LinkRole.BACKUP_ONLY)

        for (sched in schedulers) {
            // Only disabled & over-budget -> null
            assertNull(sched.choose(listOf(disabledWifi, overBudgetCell), 1200))
            // With backup ready -> picks backup ONLY because no aggregate is eligible
            val chosen = sched.choose(listOf(disabledWifi, overBudgetCell, backupEth), 1200)
            assertNotNull(chosen)
            assertEquals("eth", chosen!!.id)
        }
    }

    @Test
    fun ecfPrefersLowerEstimatedCompletionTime() {
        val ecf = EarliestCompletionFirstScheduler()
        val congestedFast = makePath("wifi", estRateMbps = 100.0, rttMs = 14.0, queueBytes = 400_000L)
        val clearCell = makePath("cell", estRateMbps = 80.0, rttMs = 20.0, queueBytes = 0L, unmetered = false)
        // wifi completion ~ (401200*8)/1e8 + 0.007 = 39.1 ms; cell ~ (1200*8)/8e7 + 0.010 = 10.1 ms
        assertEquals("cell", ecf.choose(listOf(congestedFast, clearCell), 1200)?.id)
    }

    @Test
    fun wrrDistributesProportionallyToMeasuredRate() {
        val wrr = WeightedRoundRobinScheduler()
        val fast = makePath("wifi", estRateMbps = 120.0)
        val slow = makePath("cell", estRateMbps = 40.0, unmetered = false)
        val counts = mutableMapOf<String, Int>()
        repeat(160) {
            val id = wrr.choose(listOf(fast, slow), 1200)!!.id
            counts[id] = (counts[id] ?: 0) + 1
        }
        assertEquals(120, counts["wifi"])
        assertEquals(40, counts["cell"])
    }

    @Test
    fun smartModeDecisionTableAndForceBondPause() {
        val sm = SmartModeController(tailTolerance = 1.25, minGainRatio = 1.10)
        val best = SmartModeController.PerfWindow(goodputMbps = 100.0, p95RttMs = 20.0)

        // +30% gain and acceptable tail latency -> bond
        assertTrue(sm.shouldBond(SmartModeController.PerfWindow(130.0, 24.0), best, nowMs = 1000L))
        // +5% gain (below 10% threshold) -> best single
        assertFalse(sm.shouldBond(SmartModeController.PerfWindow(105.0, 20.0), best, nowMs = 1000L))
        // +40% gain but tail latency 2x worse (> 1.25x tolerance) -> best single
        assertFalse(sm.shouldBond(SmartModeController.PerfWindow(140.0, 40.0), best, nowMs = 1000L))

        // Force bonding pauses Smart mode for 10 minutes
        sm.forceBondingFor(10, nowMs = 1_000L)
        assertTrue(sm.isForcePaused(nowMs = 5 * 60_000L))
        assertTrue(sm.shouldBond(SmartModeController.PerfWindow(90.0, 60.0), best, nowMs = 5 * 60_000L))
        // After 10 minutes pause expires
        assertFalse(sm.isForcePaused(nowMs = 1_000L + 10 * 60_000L))
        assertFalse(sm.shouldBond(SmartModeController.PerfWindow(90.0, 60.0), best, nowMs = 1_000L + 10 * 60_000L))
    }

    @Test
    fun equalJitterBackoffRespectsBounds() {
        val rng = Random(42)
        for (attempt in 0..10) {
            val expectedCap = minOf(30_000L, 500L shl attempt.coerceIn(0, 6))
            repeat(50) {
                val ms = SmartModeController.backoffMs(attempt, rng)
                assertTrue("attempt=$attempt ms=$ms < ${expectedCap / 2}", ms >= expectedCap / 2)
                assertTrue("attempt=$attempt ms=$ms > $expectedCap", ms <= expectedCap)
            }
        }
    }
}
