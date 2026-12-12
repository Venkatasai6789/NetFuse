package com.netfuse.netfuse.boost

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MultiLinkMediaDataSourceTest {
    @Test
    fun loopbackUrlBypassesNetworkHttpPool() {
        assertTrue(MediaLinkScheduler.isLoopbackUri("http://127.0.0.1:49152/stream/j1/0"))
        assertTrue(MediaLinkScheduler.isLoopbackUri("http://localhost:8080/video.mp4"))
        assertFalse(MediaLinkScheduler.isLoopbackUri("https://cdn.example.com/master.m3u8"))
    }

    @Test
    fun mpDashPrefersUnmeteredWifiWhenBufferHealthy() {
        val decision = MediaLinkScheduler.chooseLinkForSegment(
            bufferedMs = 18_000L,
            urgentThresholdMs = 6_000L,
            wifiLinkId = "wifi-1",
            cellularLinkId = "cell-1",
            allowCellular = true,
            cellularBudgetOk = true,
        )

        assertEquals("wifi-1", decision.primaryLinkId)
        assertFalse(decision.hedgeWithSecondary)
    }

    @Test
    fun mpDashDispatchesCellularWhenBufferDropsBelowUrgentDeadline() {
        val decision = MediaLinkScheduler.chooseLinkForSegment(
            bufferedMs = 3_500L,
            urgentThresholdMs = 6_000L,
            wifiLinkId = "wifi-1",
            cellularLinkId = "cell-1",
            allowCellular = true,
            cellularBudgetOk = true,
        )

        assertEquals("cell-1", decision.primaryLinkId)
        assertTrue(decision.hedgeWithSecondary)
    }

    @Test
    fun mpDashFallsBackToWifiWhenCellularBudgetExhaustedOrDisallowed() {
        val disallowed = MediaLinkScheduler.chooseLinkForSegment(
            bufferedMs = 2_000L,
            urgentThresholdMs = 6_000L,
            wifiLinkId = "wifi-1",
            cellularLinkId = "cell-1",
            allowCellular = false,
            cellularBudgetOk = true,
        )
        assertEquals("wifi-1", disallowed.primaryLinkId)
        assertFalse(disallowed.hedgeWithSecondary)

        val overBudget = MediaLinkScheduler.chooseLinkForSegment(
            bufferedMs = 2_000L,
            urgentThresholdMs = 6_000L,
            wifiLinkId = "wifi-1",
            cellularLinkId = "cell-1",
            allowCellular = true,
            cellularBudgetOk = false,
        )
        assertEquals("wifi-1", overBudget.primaryLinkId)
        assertFalse(overBudget.hedgeWithSecondary)
    }
}
