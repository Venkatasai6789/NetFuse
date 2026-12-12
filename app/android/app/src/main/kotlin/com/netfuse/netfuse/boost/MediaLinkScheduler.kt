package com.netfuse.netfuse.boost

data class MediaLinkDecision(
    val primaryLinkId: String?,
    val secondaryLinkId: String?,
    val hedgeWithSecondary: Boolean,
)

/**
 * MP-DASH deadline-aware segment link scheduler for Media3 DataSource.
 */
object MediaLinkScheduler {
    fun isLoopbackUri(uri: String): Boolean {
        val lower = uri.trim().lowercase()
        return lower.startsWith("http://127.0.0.1") ||
            lower.startsWith("https://127.0.0.1") ||
            lower.startsWith("http://localhost") ||
            lower.startsWith("https://localhost")
    }

    fun chooseLinkForSegment(
        bufferedMs: Long,
        urgentThresholdMs: Long = 6_000L,
        wifiLinkId: String?,
        cellularLinkId: String?,
        allowCellular: Boolean,
        cellularBudgetOk: Boolean,
    ): MediaLinkDecision {
        val canUseCell = allowCellular && cellularBudgetOk && cellularLinkId != null
        if (wifiLinkId != null && bufferedMs >= urgentThresholdMs) {
            return MediaLinkDecision(
                primaryLinkId = wifiLinkId,
                secondaryLinkId = if (canUseCell) cellularLinkId else null,
                hedgeWithSecondary = false,
            )
        }
        if (canUseCell) {
            return MediaLinkDecision(
                primaryLinkId = cellularLinkId,
                secondaryLinkId = wifiLinkId,
                hedgeWithSecondary = wifiLinkId != null,
            )
        }
        return MediaLinkDecision(
            primaryLinkId = wifiLinkId,
            secondaryLinkId = null,
            hedgeWithSecondary = false,
        )
    }
}
