package com.netfuse.netfuse.boost

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ChunkSchedulerTest {
    @Test
    fun subLinearChunkPlanningAlignsTo4KbAndRespectsFloor() {
        val total = 100L * 1024L * 1024L // 100 MB -> sqrt(100) = 10 -> clamped to maxWorkers 8
        val links = listOf(
            LinkWeight("wifi-1", 40.0),
            LinkWeight("cell-1", 160.0),
        )
        val chunks = ChunkScheduler.planInitialChunks(
            totalBytes = total,
            acceptRanges = true,
            links = links,
            maxWorkers = 8,
            minChunkBytes = 4L * 1024L * 1024L,
        )

        assertEquals(8, chunks.size)
        assertEquals(0L, chunks.first().start)
        assertEquals(total - 1L, chunks.last().stopAt)
        for (i in 0 until chunks.size - 1) {
            assertEquals(chunks[i].stopAt + 1L, chunks[i + 1].start)
            assertEquals(0L, chunks[i + 1].start % 4096L)
            assertTrue(chunks[i].length() >= 4L * 1024L * 1024L)
        }
    }

    @Test
    fun nonRangeServerFallsBackToSingleStreamOnFastestLink() {
        val total = 50L * 1024L * 1024L
        val links = listOf(
            LinkWeight("wifi-1", 30.0),
            LinkWeight("cell-1", 200.0),
        )
        val chunks = ChunkScheduler.planInitialChunks(
            totalBytes = total,
            acceptRanges = false,
            links = links,
        )

        assertEquals(1, chunks.size)
        assertEquals("cell-1", chunks[0].assignedLinkId)
        assertEquals(0L, chunks[0].start)
        assertEquals(total - 1L, chunks[0].stopAt)
    }

    @Test
    fun workStealingSplitsStragglerInHalfAndLowersStopAt() {
        val slow = ChunkState(
            id = "c1",
            start = 0L,
            stopAt = 16L * 1024L * 1024L - 1L,
            currentOffset = 2L * 1024L * 1024L,
            assignedLinkId = "wifi-1",
        )
        val stolen = ChunkScheduler.stealFromStraggler(
            idleLinkId = "cell-1",
            activeChunks = listOf(slow),
            minStealBytes = 512L * 1024L,
        )

        assertNotNull(stolen)
        assertEquals("cell-1", stolen!!.assignedLinkId)
        assertEquals(0L, stolen.start % 4096L)
        assertEquals(slow.stopAt + 1L, stolen.start)
        assertEquals(16L * 1024L * 1024L - 1L, stolen.stopAt)
        assertTrue(slow.stopAt >= slow.currentOffset)
    }

    @Test
    fun workHedgingCapsAtOneHedgePerChunk() {
        val smallTail = ChunkState(
            id = "c2",
            start = 0L,
            stopAt = 400L * 1024L - 1L,
            currentOffset = 100L * 1024L,
            assignedLinkId = "wifi-1",
        )
        val hedge1 = ChunkScheduler.createHedgeTask("cell-1", listOf(smallTail))
        val hedge2 = ChunkScheduler.createHedgeTask("cell-2", listOf(smallTail))

        assertNotNull(hedge1)
        assertTrue(hedge1!!.hedged)
        assertEquals(100L * 1024L, hedge1.start)
        assertNull(hedge2)
    }

    @Test
    fun excludeLinkRequeuesRemainingRangeOn403OrBudgetHit() {
        val cellChunk = ChunkState(
            id = "c3",
            start = 10_000L,
            stopAt = 50_000L,
            currentOffset = 22_000L,
            assignedLinkId = "cell-1",
        )
        val wifiChunk = ChunkState(
            id = "c4",
            start = 0L,
            stopAt = 9_999L,
            currentOffset = 5_000L,
            assignedLinkId = "wifi-1",
        )
        val active = mutableListOf(cellChunk, wifiChunk)
        val pending = ArrayDeque<ChunkState>()

        ChunkScheduler.excludeLink(
            excludedLinkId = "cell-1",
            activeChunks = active,
            pendingQueue = pending,
        )

        assertEquals(1, active.size)
        assertEquals("wifi-1", active[0].assignedLinkId)
        assertEquals(1, pending.size)
        assertEquals(22_000L, pending.first().start)
        assertEquals(50_000L, pending.first().stopAt)
        assertNull(pending.first().assignedLinkId)
    }

    @Test
    fun stallCollapseDetectsIdleWorkersPastTimeout() {
        val stalled = ChunkState(
            id = "c5",
            start = 0L,
            stopAt = 1_000_000L,
            currentOffset = 100_000L,
            assignedLinkId = "wifi-1",
            lastProgressAtMs = 1_000L,
        )
        val healthy = ChunkState(
            id = "c6",
            start = 1_000_001L,
            stopAt = 2_000_000L,
            currentOffset = 1_500_000L,
            assignedLinkId = "cell-1",
            lastProgressAtMs = 4_800L,
        )

        val result = ChunkScheduler.detectStalledWorkers(
            activeChunks = listOf(stalled, healthy),
            nowMs = 5_500L,
            stallTimeoutMs = 4_000L,
        )

        assertEquals(1, result.size)
        assertEquals("c5", result[0].id)
    }
}
