package com.netfuse.netfuse.tunnel

import java.util.TreeMap

/**
 * Sliding anti-replay window shared across all paths in a session (ARCH §8.3, Prompt 18).
 * Defaults to 64 packets for protocol vector compatibility and scales to large windows (e.g. 4096)
 * so multipath RTT skew between Wi-Fi and 5G cellular does not drop delayed packets.
 * Always call [seen] read-only BEFORE AEAD decryption, and [mark] ONLY after tag authentication succeeds.
 */
class ReplayWindow(
    private val windowSize: Int = 64,
) {
    private val clampedWindow = windowSize.coerceAtLeast(64)
    private val words = LongArray((clampedWindow + 63) / 64)
    private val maskBits = words.size * 64
    private var maxPn: Long = 0L

    @Synchronized
    fun seen(pn: Long): Boolean {
        if (pn <= 0L) return true
        if (pn > maxPn) return false
        val diff = maxPn - pn
        if (diff >= clampedWindow.toLong()) return true
        val slot = (pn % maskBits).toInt()
        val wordIdx = slot ushr 6
        val bitMask = 1L shl (slot and 63)
        return (words[wordIdx] and bitMask) != 0L
    }

    @Synchronized
    fun mark(pn: Long) {
        if (pn <= 0L) return
        if (pn > maxPn) {
            val shift = pn - maxPn
            if (shift >= maskBits.toLong()) {
                words.fill(0L)
            } else {
                var cur = maxPn + 1L
                while (cur <= pn) {
                    val slot = (cur % maskBits).toInt()
                    words[slot ushr 6] = words[slot ushr 6] and (1L shl (slot and 63)).inv()
                    cur++
                }
            }
            maxPn = pn
        }
        val diff = maxPn - pn
        if (diff < clampedWindow.toLong()) {
            val slot = (pn % maskBits).toInt()
            words[slot ushr 6] = words[slot ushr 6] or (1L shl (slot and 63))
        }
    }
}

/**
 * Multipath packet reorder buffer with adaptive release timeout (ARCH §10.4, Prompt 19).
 * Holds out-of-order packets keyed by monotonic PacketNumber and drains on arrival or 10 ms ticks.
 */
class ReorderBuffer<T>(
    private val deliver: (T) -> Unit,
    @Volatile var timeoutMs: Long = 150L,
) {
    private data class Held<T>(val packet: T, val arrivedMs: Long)

    private var nextExpected: Long = 1L
    private val held = TreeMap<Long, Held<T>>()

    var lateDrops: Long = 0L
        private set

    @Synchronized
    fun onPacket(packetNumber: Long, packet: T, nowMs: Long) {
        if (packetNumber < nextExpected) {
            lateDrops++
            return
        }
        if (held.containsKey(packetNumber)) {
            return
        }
        held[packetNumber] = Held(packet, nowMs)
        drain(nowMs)
    }

    @Synchronized
    fun tick(nowMs: Long) {
        drain(nowMs)
    }

    @Synchronized
    fun updateAdaptiveTimeout(maxPathRttDiffMs: Long, maxJitterMs: Long) {
        timeoutMs = (maxPathRttDiffMs + 2L * maxJitterMs).coerceIn(25L, 150L)
    }

    fun bufferedCount(): Int = synchronized(this) { held.size }

    private fun drain(nowMs: Long) {
        while (true) {
            val first = held.firstEntry() ?: return
            val pn = first.key
            val item = first.value
            if (pn == nextExpected || (nowMs - item.arrivedMs) >= timeoutMs) {
                held.remove(pn)
                nextExpected = pn + 1L
                deliver(item.packet)
            } else {
                return
            }
        }
    }
}
