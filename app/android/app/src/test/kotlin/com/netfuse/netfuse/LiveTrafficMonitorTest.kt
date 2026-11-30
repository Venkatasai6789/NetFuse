package com.netfuse.netfuse

import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.bridge.LinkTransport
import com.netfuse.netfuse.net.CacheAwareRateEstimator
import com.netfuse.netfuse.net.LinkRegistry
import com.netfuse.netfuse.net.LiveTrafficMonitor
import com.netfuse.netfuse.net.ManagedPath
import com.netfuse.netfuse.session.DailyTransportBytes
import com.netfuse.netfuse.session.DailyUsageLedger
import com.netfuse.netfuse.vpn.BondVpnService
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate
import java.util.ArrayDeque

/**
 * Regression tests for the real-time speed monitoring & real daily usage bugs:
 * 1. Android 15/16 caches TrafficStats for 950 ms (TrafficStatsRateLimitCacheConfig).
 *    Verifies the naive 480 ms window drops to 0.0 Mbps mid-stream whereas
 *    [CacheAwareRateEstimator] stays continuous, smooth, accurate, and decays cleanly to 0 when idle.
 * 2. Verifies [DailyUsageLedger] tracks real per-network bytes persistently with zero synthetic seed.
 */
class LiveTrafficMonitorTest {

    @Test
    fun naiveSubCacheWindowFailsOnAndroid950msCache_whileCacheAwareEstimatorStaysSmoothAndAccurate() {
        // Simulate steady 80 Mbps download (10,000,000 bytes/sec) behind Android's 950 ms TrafficStats cache
        val stepMs = 200L
        val cacheRefreshMs = 1_000L
        val bytesPerRefresh = 10_000_000L // 80 Mbps

        // First confirm the old 480 ms sliding window reproduces the user's exact drop-to-0 bug
        val oldQueue = ArrayDeque<Pair<Long, Long>>()
        var oldZeroDropsDuringSteadyTransfer = 0
        var cachedBytes = 0L
        oldQueue.addLast(0L to 0L)
        for (tick in 1..25) {
            val nowMs = tick * stepMs
            val nowNs = nowMs * 1_000_000L
            if (nowMs % cacheRefreshMs == 0L) {
                cachedBytes += bytesPerRefresh
            }
            oldQueue.addLast(nowNs to cachedBytes)
            while (oldQueue.size > 2 && (nowNs - oldQueue.first().first) > 480_000_000L) {
                oldQueue.removeFirst()
            }
            val oldest = oldQueue.first()
            val dt = ((nowNs - oldest.first) / 1_000_000_000.0).coerceAtLeast(0.08)
            val oldRate = ((cachedBytes - oldest.second).coerceAtLeast(0L) * 8.0) / (dt * 1_000_000.0)
            if (nowMs >= 1_200L && oldRate == 0.0) {
                oldZeroDropsDuringSteadyTransfer++
            }
        }
        assertTrue(
            "Expected naive 480ms window to drop to 0 during 950ms TrafficStats cache plateaus",
            oldZeroDropsDuringSteadyTransfer >= 4,
        )

        // Now verify CacheAwareRateEstimator under the exact same 950ms-cached 80 Mbps stream
        val est = CacheAwareRateEstimator()
        cachedBytes = 0L
        est.sampleCounter(0L, 0L)
        val ratesAfterRamp = mutableListOf<Double>()

        for (tick in 1..25) {
            val nowMs = tick * stepMs
            val nowNs = nowMs * 1_000_000L
            if (nowMs % cacheRefreshMs == 0L) {
                cachedBytes += bytesPerRefresh
            }
            val res = est.sampleCounter(cachedBytes, nowNs)
            if (nowMs >= 1_600L) {
                ratesAfterRamp.add(res.rateMbps)
            }
        }

        // Never drops to 0 and never spikes to 2x (160 Mbps) during steady 80 Mbps transfer!
        assertTrue("Rates must never drop below 65 Mbps during steady 80 Mbps stream: $ratesAfterRamp", ratesAfterRamp.all { it in 65.0..92.0 })

        // Now stop traffic completely at t = 5.0 s -> must NOT get stuck; must decay cleanly to 0.0
        var finalRate = est.currentMbps()
        for (tick in 26..50) {
            val nowNs = tick * stepMs * 1_000_000L
            finalRate = est.sampleCounter(cachedBytes, nowNs).rateMbps
        }
        assertEquals("Rate must cleanly decay to 0.0 when traffic truly stops", 0.0, finalRate, 0.01)
    }

    @Test
    fun wakingAfterLongIdle_doesNotDiluteSpeedByIdleDuration() {
        val est = CacheAwareRateEstimator()
        est.sampleCounter(1_000_000L, 0L)
        // Stay completely idle for 30 seconds
        for (s in 1..30) {
            est.sampleCounter(1_000_000L, s * 1_000_000_000L)
        }
        assertEquals(0.0, est.currentMbps(), 0.001)

        // Sudden 5 MB transfer in 1 second (= 40 Mbps)
        val r1 = est.sampleCounter(6_000_000L, 31_000_000_000L)
        assertEquals(5_000_000L, r1.deltaBytes)
        // Must respond immediately toward 40 Mbps instead of dividing 40 Mb by 31 seconds (~1.3 Mbps)
        assertTrue("Expected rapid rise toward 40 Mbps, got ${r1.rateMbps}", r1.rateMbps > 18.0)
    }

    @Test
    fun dailyUsageLedger_tracksExactPerNetworkBytesWithZeroFakeDataAnd30DayPruning() {
        val today = LocalDate.of(2026, 11, 30)
        val ledger = DailyUsageLedger(todayProvider = { today }, retentionDays = 30)

        // Starts completely empty (zero synthetic/random seed)
        assertTrue(ledger.snapshotDays().isEmpty())
        assertEquals(0L, ledger.todayBytesFor(LinkTransport.WIFI))
        assertEquals(0L, ledger.todayBytesFor(LinkTransport.CELLULAR))

        // Hydrate an old expired day (35 days ago) + yesterday
        val expiredIso = today.minusDays(35).toString()
        val yesterdayIso = today.minusDays(1).toString()
        ledger.hydrate(
            mapOf(
                expiredIso to DailyTransportBytes(expiredIso, wifiBytes = 999_999L),
                yesterdayIso to DailyTransportBytes(yesterdayIso, wifiBytes = 250_000_000L, cellularBytes = 42_000_000L),
            ),
        )
        assertEquals(1, ledger.snapshotDays().size)
        assertTrue(expiredIso !in ledger.snapshotDays())

        // Record real-time deltas independently for Wi-Fi and Cellular
        ledger.addBytes(LinkTransport.WIFI, 512_000L)
        ledger.addBytes(LinkTransport.CELLULAR, 128_000L)
        ledger.addBytes(LinkTransport.WIFI, 256_000L)

        assertEquals(768_000L, ledger.todayBytesFor(LinkTransport.WIFI))
        assertEquals(128_000L, ledger.todayBytesFor(LinkTransport.CELLULAR))
        assertEquals(0L, ledger.todayBytesFor(LinkTransport.ETHERNET))
    }

    @Test
    fun linkRegistry_preservesNoLimitAndHydratedBudgetsAcrossPathUpserts() {
        val registry = LinkRegistry()
        val cell = ManagedPath(
            id = "cell-1",
            pathId = 2,
            transport = LinkTransport.CELLULAR,
            network = null,
            displayName = "airtel · Mobile data",
            role = LinkRole.BACKUP_ONLY,
            state = "budgetReached",
            validated = true,
            unmetered = false,
            budgetMb = 1024,
        )
        cell.bytesUsedToday.set(2L * 1024L * 1024L * 1024L) // 2 GB used
        registry.put(cell)

        // Setting budget to null ("No limit") must persist across subsequent upserts AND clear budgetReached
        registry.setBudgetMb("cell-1", null)
        assertNull(cell.budgetMb)
        assertEquals("ready", cell.state)
        assertNull(
            "Explicit No limit (null) must NOT revert to 1024 MB default on capability updates",
            registry.resolveBudgetMb("cell-1", cell, LinkTransport.CELLULAR),
        )

        // Setting budget to 5000 MB persists even if path is re-created after onLost()
        registry.setBudgetMb("cell-1", 5000)
        assertEquals(5000, registry.resolveBudgetMb("cell-1", null, LinkTransport.CELLULAR))

        // Hydrating from DesiredStateStore restores saved role & null/custom budget before path discovery
        val freshRegistry = LinkRegistry()
        freshRegistry.hydratePolicies(
            roles = mapOf("cell-1" to LinkRole.AGGREGATE),
            budgets = mapOf("cell-1" to null, "wifi-1" to 8000),
        )
        assertEquals(LinkRole.AGGREGATE, freshRegistry.configuredRole("cell-1"))
        assertNull(freshRegistry.resolveBudgetMb("cell-1", null, LinkTransport.CELLULAR))
        assertEquals(8000, freshRegistry.resolveBudgetMb("wifi-1", null, LinkTransport.WIFI))
    }

    @Test
    fun sanitizeTrafficDelta_rejectsAndroidBootCounterJumpFromZero() {
        // Android reporting 0 while mobile was idle, then jumping to 42.3 GB boot total in 200 ms -> rejected
        val bogusJump = LiveTrafficMonitor.sanitizeTrafficDelta(
            prev = 0L,
            cur = 42_300_000_000L,
            elapsedSec = 0.2,
        )
        assertEquals(0L, bogusJump)

        // Legitimate 5G burst (25 MB in 200 ms = 1 Gbps) after anchored baseline -> accepted accurately
        val realBurst = LiveTrafficMonitor.sanitizeTrafficDelta(
            prev = 500_000_000L,
            cur = 525_000_000L,
            elapsedSec = 0.2,
        )
        assertEquals(25_000_000L, realBurst)
    }

    @Test
    fun parseUnsignedSessionId_preservesUint64AboveSignedLongMax() {
        // Exact session_num observed from infra-bondd-1 logs: 16875447283149045784 (> Long.MAX_VALUE)
        val raw = """{"sessionId":"sess_ea31a1e4e1ee0018","sessionIdUint64":16875447283149045784}"""
        val json = JSONObject(raw)
        val parsed = BondVpnService.parseUnsignedSessionId(raw, json)
        assertEquals("16875447283149045784", java.lang.Long.toUnsignedString(parsed))
    }
}
