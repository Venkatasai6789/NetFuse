package com.netfuse.netfuse

import com.netfuse.netfuse.bridge.TunnelPhase
import com.netfuse.netfuse.vpn.TunnelStateMachine
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TunnelStateMachineTest {
    private val expectedAllowed: Map<TunnelPhase, Set<TunnelPhase>> = mapOf(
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

    @Test
    fun exhaustiveTransitionMatrix_debugThrowsAndReleaseIgnoresIllegalEdges() {
        val allPhases = TunnelPhase.entries
        assertEquals(10, allPhases.size)

        for (from in allPhases) {
            val allowedTargets = expectedAllowed.getValue(from)
            for (to in allPhases) {
                if (from == to) continue

                val published = mutableListOf<TunnelPhase>()
                val debugSm = TunnelStateMachine(isDebug = true, publish = { published.add(it) })
                debugSm.resetForTests(from)

                val logs = mutableListOf<String>()
                val releaseSm = TunnelStateMachine(isDebug = false, logger = { logs.add(it) })
                releaseSm.resetForTests(from)

                if (to in allowedTargets) {
                    assertTrue("Expected legal edge $from -> $to", debugSm.canMoveTo(to))
                    assertTrue(debugSm.move(to))
                    assertEquals(to, debugSm.phase)
                    assertEquals(listOf(to), published)

                    assertTrue(releaseSm.move(to))
                    assertEquals(to, releaseSm.phase)
                    assertTrue(logs.isEmpty())
                } else {
                    assertFalse("Expected illegal edge $from -> $to", debugSm.canMoveTo(to))
                    var threw = false
                    try {
                        debugSm.move(to)
                    } catch (_: IllegalStateException) {
                        threw = true
                    }
                    assertTrue("Debug mode must throw on illegal $from -> $to", threw)
                    assertEquals(from, debugSm.phase)

                    assertFalse("Release mode must reject $from -> $to", releaseSm.move(to))
                    assertEquals(from, releaseSm.phase)
                    assertEquals(1, logs.size)
                }
            }
        }
    }

    @Test
    fun cancelEdgesAllowedDuringAllConnectAndReconnectPhases() {
        val cancelable = listOf(
            TunnelPhase.PREPARING,
            TunnelPhase.DISCOVERING_LINKS,
            TunnelPhase.HANDSHAKING,
            TunnelPhase.RECONNECTING,
        )
        for (phase in cancelable) {
            val sm = TunnelStateMachine(isDebug = true)
            sm.resetForTests(phase)
            assertTrue("Cancel from $phase must reach DISCONNECTING", sm.move(TunnelPhase.DISCONNECTING))
            assertTrue(sm.move(TunnelPhase.IDLE))
        }
    }
}
