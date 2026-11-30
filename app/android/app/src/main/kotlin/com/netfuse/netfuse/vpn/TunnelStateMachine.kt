package com.netfuse.netfuse.vpn

import com.netfuse.netfuse.bridge.TunnelPhase

/**
 * Single source of truth for [TunnelPhase] transitions (ARCH §7.6 + ADR-0002 Cancel edges).
 * Illegal transitions throw in debug builds and are ignored cleanly in release builds.
 */
class TunnelStateMachine(
    private val isDebug: Boolean = false,
    private val logger: (String) -> Unit = {},
    private val publish: (TunnelPhase) -> Unit = {},
) {
    private val allowed: Map<TunnelPhase, Set<TunnelPhase>> = mapOf(
        TunnelPhase.IDLE to setOf(TunnelPhase.PREPARING),
        TunnelPhase.PREPARING to setOf(
            TunnelPhase.DISCOVERING_LINKS,
            TunnelPhase.FAILED,
            TunnelPhase.DISCONNECTING,
        ),
        TunnelPhase.DISCOVERING_LINKS to setOf(
            TunnelPhase.HANDSHAKING,
            TunnelPhase.FAILED,
            TunnelPhase.DISCONNECTING,
        ),
        TunnelPhase.HANDSHAKING to setOf(
            TunnelPhase.BONDED,
            TunnelPhase.SINGLE_PATH,
            TunnelPhase.RECONNECTING,
            TunnelPhase.FAILED,
            TunnelPhase.DISCONNECTING,
        ),
        TunnelPhase.BONDED to setOf(
            TunnelPhase.DEGRADED,
            TunnelPhase.RECONNECTING,
            TunnelPhase.DISCONNECTING,
        ),
        TunnelPhase.DEGRADED to setOf(
            TunnelPhase.BONDED,
            TunnelPhase.SINGLE_PATH,
            TunnelPhase.RECONNECTING,
            TunnelPhase.DISCONNECTING,
        ),
        TunnelPhase.SINGLE_PATH to setOf(
            TunnelPhase.BONDED,
            TunnelPhase.RECONNECTING,
            TunnelPhase.DISCONNECTING,
        ),
        TunnelPhase.RECONNECTING to setOf(
            TunnelPhase.HANDSHAKING,
            TunnelPhase.FAILED,
            TunnelPhase.DISCONNECTING,
        ),
        TunnelPhase.FAILED to setOf(
            TunnelPhase.IDLE,
            TunnelPhase.PREPARING,
        ),
        TunnelPhase.DISCONNECTING to setOf(TunnelPhase.IDLE),
    )

    @Volatile
    var phase: TunnelPhase = TunnelPhase.IDLE
        private set

    fun canMoveTo(target: TunnelPhase): Boolean =
        target in (allowed[phase] ?: emptySet())

    @Synchronized
    fun move(to: TunnelPhase): Boolean {
        if (to == phase) return true
        if (!canMoveTo(to)) {
            if (isDebug) {
                throw IllegalStateException("Illegal transition $phase -> $to")
            }
            logger("ignored illegal transition $phase -> $to")
            return false
        }
        phase = to
        publish(to)
        return true
    }

    @Synchronized
    fun resetForTests(initial: TunnelPhase = TunnelPhase.IDLE) {
        phase = initial
    }
}
