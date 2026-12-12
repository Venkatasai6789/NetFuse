package com.netfuse.netfuse.boost

import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

data class LinkWeight(
    val linkId: String,
    val mbps: Double,
)

data class ChunkState(
    val id: String,
    val start: Long,
    @Volatile var stopAt: Long,
    @Volatile var currentOffset: Long = start,
    @Volatile var assignedLinkId: String? = null,
    @Volatile var hedged: Boolean = false,
    @Volatile var lastProgressAtMs: Long = System.currentTimeMillis(),
) {
    fun remainingBytes(): Long = (stopAt - currentOffset + 1L).coerceAtLeast(0L)
    fun length(): Long = (stopAt - start + 1L).coerceAtLeast(0L)
}

/**
 * Pure Kotlin dynamic chunking, work-stealing, work-hedging, stall-collapse, and link-exclusion scheduler.
 */
object ChunkScheduler {
    private const val ALIGN_BYTES = 4096L

    fun align4k(value: Long): Long {
        if (value <= 0L) return 0L
        return (value / ALIGN_BYTES) * ALIGN_BYTES
    }

    fun planInitialChunks(
        totalBytes: Long,
        acceptRanges: Boolean,
        links: List<LinkWeight>,
        maxWorkers: Int = 8,
        minChunkBytes: Long = 4L * 1024L * 1024L,
    ): List<ChunkState> {
        if (links.isEmpty()) return emptyList()
        val sortedLinks = links.sortedByDescending { it.mbps.coerceAtLeast(1.0) }
        if (!acceptRanges || totalBytes <= 0L) {
            return listOf(
                ChunkState(
                    id = "c0",
                    start = 0L,
                    stopAt = if (totalBytes > 0L) totalBytes - 1L else -1L,
                    assignedLinkId = sortedLinks.first().linkId,
                ),
            )
        }

        val sizeMb = totalBytes.toDouble() / (1024.0 * 1024.0)
        val desiredWorkers = roundToWorkers(sizeMb, sortedLinks.size, maxWorkers)
        val maxByFloor = max(1, (totalBytes / max(minChunkBytes, ALIGN_BYTES)).toInt())
        val workerCount = min(desiredWorkers, maxByFloor).coerceAtLeast(1)

        if (workerCount == 1) {
            return listOf(
                ChunkState(
                    id = "c0",
                    start = 0L,
                    stopAt = totalBytes - 1L,
                    assignedLinkId = sortedLinks.first().linkId,
                ),
            )
        }

        val chunks = ArrayList<ChunkState>(workerCount)
        val rawStep = totalBytes / workerCount
        var cursor = 0L
        for (i in 0 until workerCount) {
            val isLast = i == workerCount - 1
            val end = if (isLast) {
                totalBytes - 1L
            } else {
                val alignedEnd = align4k(cursor + rawStep) - 1L
                alignedEnd.coerceIn(cursor, totalBytes - 1L)
            }
            val link = sortedLinks[i % sortedLinks.size].linkId
            chunks += ChunkState(
                id = "c$i",
                start = cursor,
                stopAt = end,
                assignedLinkId = link,
            )
            cursor = end + 1L
            if (cursor >= totalBytes) break
        }
        return chunks
    }

    /**
     * Allocates 1 throughput-weighted chunk per worker slot (minimizing HTTP requests & TLS
     * handshakes so CDNs do not 429 while fast links get proportionally larger slices).
     * Remaining imbalance is absorbed dynamically by [stealFromStraggler].
     */
    fun planWeightedWorkQueue(
        totalBytes: Long,
        acceptRanges: Boolean,
        links: List<LinkWeight>,
        targetChunkBytes: Long = 4L * 1024L * 1024L,
        maxChunks: Int = 64,
    ): List<ChunkState> {
        if (links.isEmpty()) return emptyList()
        val sortedLinks = links.sortedByDescending { it.mbps.coerceAtLeast(1.0) }
        if (!acceptRanges || totalBytes <= 0L || totalBytes < ALIGN_BYTES * 2L) {
            return listOf(
                ChunkState(
                    id = "c0",
                    start = 0L,
                    stopAt = if (totalBytes > 0L) totalBytes - 1L else -1L,
                    assignedLinkId = sortedLinks.first().linkId,
                ),
            )
        }
        val slots = ArrayList<LinkWeight>(sortedLinks.size)
        for (l in sortedLinks) {
            slots += LinkWeight(l.linkId, l.mbps.coerceAtLeast(5.0))
        }
        if (slots.size <= 1) {
            return listOf(
                ChunkState(
                    id = "q0",
                    start = 0L,
                    stopAt = totalBytes - 1L,
                    assignedLinkId = sortedLinks.first().linkId,
                ),
            )
        }
        val totalWeight = slots.sumOf { it.mbps.coerceAtLeast(1.0) }
        val chunks = ArrayList<ChunkState>(slots.size)
        var cursor = 0L
        for (i in slots.indices) {
            if (cursor >= totalBytes) break
            val isLast = i == slots.lastIndex
            val rawSlice = ((totalBytes.toDouble() * slots[i].mbps) / totalWeight).toLong()
            val end = if (isLast) {
                totalBytes - 1L
            } else {
                align4k(cursor + rawSlice).minus(1L).coerceIn(cursor, totalBytes - 1L)
            }
            chunks += ChunkState(
                id = "q$i",
                start = cursor,
                stopAt = end,
                assignedLinkId = slots[i].linkId,
            )
            cursor = end + 1L
        }
        return chunks
    }

    private fun roundToWorkers(sizeMb: Double, linkCount: Int, maxWorkers: Int): Int {
        val subLinear = sqrt(sizeMb.coerceAtLeast(1.0)).roundToInt()
        return subLinear.coerceIn(linkCount.coerceAtLeast(1), maxWorkers.coerceAtLeast(1))
    }

    fun stealFromStraggler(
        idleLinkId: String,
        activeChunks: List<ChunkState>,
        minStealBytes: Long = 512L * 1024L,
    ): ChunkState? {
        val candidate = activeChunks
            .filter { it.remainingBytes() >= minStealBytes * 2L }
            .maxByOrNull { it.remainingBytes() }
            ?: return null

        val cur = candidate.currentOffset
        val rem = candidate.stopAt - cur + 1L
        val splitOffset = align4k(cur + rem / 2L)
        if (splitOffset <= cur || splitOffset > candidate.stopAt) {
            return null
        }

        val oldStop = candidate.stopAt
        candidate.stopAt = splitOffset - 1L
        return ChunkState(
            id = "${candidate.id}_s_${System.nanoTime() and 0xFFFF}",
            start = splitOffset,
            stopAt = oldStop,
            assignedLinkId = idleLinkId,
        )
    }

    fun createHedgeTask(
        idleLinkId: String,
        activeChunks: List<ChunkState>,
    ): ChunkState? {
        val candidate = activeChunks
            .filter { !it.hedged && it.assignedLinkId != idleLinkId && it.remainingBytes() > 0L }
            .maxByOrNull { it.remainingBytes() }
            ?: return null

        candidate.hedged = true
        return ChunkState(
            id = "${candidate.id}_h",
            start = candidate.currentOffset,
            stopAt = candidate.stopAt,
            assignedLinkId = idleLinkId,
            hedged = true,
        )
    }

    fun detectStalledWorkers(
        activeChunks: List<ChunkState>,
        nowMs: Long,
        stallTimeoutMs: Long = 4_000L,
    ): List<ChunkState> = activeChunks.filter {
        it.remainingBytes() > 0L && (nowMs - it.lastProgressAtMs) >= stallTimeoutMs
    }

    fun excludeLink(
        excludedLinkId: String,
        activeChunks: MutableList<ChunkState>,
        pendingQueue: ArrayDeque<ChunkState>,
    ) {
        val iterator = activeChunks.iterator()
        while (iterator.hasNext()) {
            val chunk = iterator.next()
            if (chunk.assignedLinkId == excludedLinkId) {
                iterator.remove()
                if (chunk.remainingBytes() > 0L) {
                    pendingQueue.addLast(
                        ChunkState(
                            id = "${chunk.id}_r",
                            start = chunk.currentOffset,
                            stopAt = chunk.stopAt,
                            assignedLinkId = null,
                        ),
                    )
                }
            }
        }
    }
}
