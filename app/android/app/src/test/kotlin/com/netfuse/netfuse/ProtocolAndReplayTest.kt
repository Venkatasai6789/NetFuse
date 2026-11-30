package com.netfuse.netfuse

import com.netfuse.netfuse.tunnel.ProtocolCodec
import com.netfuse.netfuse.tunnel.ReorderBuffer
import com.netfuse.netfuse.tunnel.ReplayWindow
import org.bouncycastle.crypto.InvalidCipherTextException
import org.json.JSONObject
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test
import java.io.File
import kotlin.random.Random

class ProtocolAndReplayTest {
    private fun hexToBytes(hex: String): ByteArray {
        val clean = hex.trim()
        require(clean.length % 2 == 0)
        return ByteArray(clean.length / 2) { i ->
            clean.substring(i * 2, i * 2 + 2).toInt(16).toByte()
        }
    }

    private fun bytesToHex(bytes: ByteArray): String =
        bytes.joinToString("") { "%02x".format(it.toInt() and 0xFF) }

    private fun locateVectorsFile(): File {
        val candidates = listOf(
            File("../../../../proto/vectors.json"),
            File("../../../proto/vectors.json"),
            File("../../proto/vectors.json"),
            File("proto/vectors.json"),
            File("c:/Users/pvenk/Downloads/NetFuse/proto/vectors.json"),
        )
        return candidates.firstOrNull { it.exists() }
            ?: error("proto/vectors.json not found from cwd=${File(".").absolutePath}")
    }

    @Test
    fun sharedCrossLanguageVectorsMatchByteForByte() {
        val json = JSONObject(locateVectorsFile().readText())

        // 1. Key agreement (RFC 7748 §6.1 Alice/Bob) + HKDF-SHA256 directional key derivation
        val ka = json.getJSONObject("key_agreement")
        val clientPriv = hexToBytes(ka.getString("client_private_key"))
        val clientPub = hexToBytes(ka.getString("client_public_key"))
        val serverPriv = hexToBytes(ka.getString("server_private_key"))
        val serverPub = hexToBytes(ka.getString("server_public_key"))
        val expectedC2s = hexToBytes(ka.getString("expected_c2s_key"))
        val expectedS2c = hexToBytes(ka.getString("expected_s2c_key"))

        val clientDerived = ProtocolCodec.deriveSessionKeys(clientPriv, clientPub, serverPub)
        assertArrayEquals("Client-derived c2s key mismatch", expectedC2s, clientDerived.clientToServer)
        assertArrayEquals("Client-derived s2c key mismatch", expectedS2c, clientDerived.serverToClient)

        // Server side derives identical keys via ECDH(serverPriv, clientPub) + same (clientPub || serverPub) salt
        val sharedExpected = hexToBytes(ka.getString("expected_shared_secret"))
        val serverAgreement = org.bouncycastle.crypto.agreement.X25519Agreement()
        serverAgreement.init(org.bouncycastle.crypto.params.X25519PrivateKeyParameters(serverPriv, 0))
        val serverShared = ByteArray(32)
        serverAgreement.calculateAgreement(
            org.bouncycastle.crypto.params.X25519PublicKeyParameters(clientPub, 0),
            serverShared,
            0,
        )
        assertArrayEquals("RFC 7748 X25519 shared secret mismatch", sharedExpected, serverShared)
        val fromShared = ProtocolCodec.deriveFromSharedSecret(serverShared, clientPub, serverPub)
        assertArrayEquals(expectedC2s, fromShared.clientToServer)
        assertArrayEquals(expectedS2c, fromShared.serverToClient)

        // 2. Packet encryption / decryption vectors (DATA, PROBE, PROBE_ACK, REKEY epoch=1)
        val packets = json.getJSONArray("packets")
        assertTrue(packets.length() >= 4)
        for (i in 0 until packets.length()) {
            val v = packets.getJSONObject(i)
            val name = v.getString("name")
            val key = hexToBytes(v.getString("key"))
            val type = v.getInt("type").toByte()
            val pathId = v.getInt("path_id").toByte()
            val reserved = v.getInt("reserved").toByte()
            val sessionId = v.getLong("session_id")
            val pn = v.getLong("packet_number")
            val plaintext = hexToBytes(v.getString("plaintext"))
            val expectedHeader = hexToBytes(v.getString("expected_header"))
            val expectedFrame = hexToBytes(v.getString("expected_frame"))

            val header = ProtocolCodec.encodeHeaderBytes(type, pathId, sessionId, pn, reserved)
            assertArrayEquals("Header mismatch on vector $name", expectedHeader, header)

            val sealed = ProtocolCodec.seal(key, type, pathId, sessionId, pn, plaintext, reserved)
            assertEquals("Frame hex mismatch on vector $name", bytesToHex(expectedFrame), bytesToHex(sealed))

            val (parsed, opened) = ProtocolCodec.open(key, sealed)
            assertEquals(type, parsed.type)
            assertEquals(pathId, parsed.pathId)
            assertEquals(reserved, parsed.reserved)
            assertEquals(sessionId, parsed.sessionId)
            assertEquals(pn, parsed.packetNumber)
            assertArrayEquals("Plaintext mismatch on vector $name", plaintext, opened)
        }
    }

    @Test
    fun tamperingAnyHeaderByteOrTagByteFailsAuthentication() {
        val key = ByteArray(32) { (it * 7 + 3).toByte() }
        val payload = "netfuse multipath payload verification".toByteArray()
        val frame = ProtocolCodec.seal(
            key = key,
            type = ProtocolCodec.TYPE_DATA,
            pathId = 1,
            sessionId = 0x1122334455667788L,
            packetNumber = 42L,
            plaintext = payload,
        )

        // Flip every byte of header (AAD) and ciphertext+tag
        for (idx in frame.indices) {
            val tampered = frame.copyOf()
            tampered[idx] = (tampered[idx].toInt() xor 0x01).toByte()
            try {
                ProtocolCodec.open(key, tampered)
                fail("Tampered byte at index $idx was accepted!")
            } catch (_: InvalidCipherTextException) {
                // Expected AEAD tag failure (maps to SEC-001)
            } catch (_: IllegalArgumentException) {
                // Expected when version byte at index 0 is tampered
                assertEquals(0, idx)
            }
        }
    }

    @Test
    fun replayWindowRejectsDuplicatesAcrossPathsAndTooOldPackets() {
        val rw = ReplayWindow()
        assertTrue(rw.seen(0))
        assertTrue(rw.seen(-1))
        assertFalse(rw.seen(1))
        rw.mark(1)
        assertTrue(rw.seen(1)) // Duplicate from second path rejected

        // Out-of-order within window accepted once, rejected on replay
        assertFalse(rw.seen(5))
        rw.mark(5)
        assertFalse(rw.seen(3))
        rw.mark(3)
        assertTrue(rw.seen(3))

        // Jump far ahead beyond 64-packet window
        assertFalse(rw.seen(100))
        rw.mark(100)
        assertTrue(rw.seen(36)) // diff == 64 -> too old -> rejected
        assertFalse(rw.seen(37)) // diff == 63 -> still inside window
        rw.mark(37)
        assertTrue(rw.seen(37))

        // Large multipath window (4096 packets) accepts skewed slower-path packets > 64 packets behind
        val mp = ReplayWindow(windowSize = 4096)
        mp.mark(2000L)
        assertFalse(mp.seen(1500L))
        mp.mark(1500L)
        assertTrue(mp.seen(1500L))
        mp.mark(6000L)
        assertTrue(mp.seen(1904L)) // diff == 4096 -> too old
        assertFalse(mp.seen(1905L)) // diff == 4095 -> accepted
    }

    @Test
    fun reorderBufferDeliversStrictlyInOrderUnderRandomReorderingAndLoss() {
        val delivered = mutableListOf<Long>()
        val rb = ReorderBuffer<Long>(deliver = { delivered.add(it) }, timeoutMs = 50L)

        // Adaptive timeout stays clamped to [25, 150]
        rb.updateAdaptiveTimeout(maxPathRttDiffMs = 200L, maxJitterMs = 40L)
        assertEquals(150L, rb.timeoutMs)
        rb.updateAdaptiveTimeout(maxPathRttDiffMs = 5L, maxJitterMs = 2L)
        assertEquals(25L, rb.timeoutMs)
        rb.timeoutMs = 50L

        val rng = Random(2026)
        // Generate packets 1..300 with 5% random loss and +/- 8 packet jitter
        val arrivals = mutableListOf<Pair<Long, Long>>()
        for (pn in 1L..300L) {
            if (rng.nextDouble() < 0.05) continue // simulate lost packet
            val arrivalMs = pn * 5L + rng.nextLong(-20L, 21L).coerceAtLeast(0L)
            arrivals.add(arrivalMs to pn)
        }
        arrivals.sortBy { it.first }

        var lastTime = 0L
        for ((t, pn) in arrivals) {
            rb.onPacket(pn, pn, nowMs = t)
            lastTime = maxOf(lastTime, t)
        }
        // Advance clock past timeout so tail drains
        rb.tick(nowMs = lastTime + 200L)

        assertTrue(delivered.size > 200)
        // Every delivered packet must be strictly increasing (never out of order!)
        for (i in 1 until delivered.size) {
            assertTrue(
                "Out-of-order delivery: ${delivered[i - 1]} followed by ${delivered[i]}",
                delivered[i] > delivered[i - 1],
            )
        }
        assertEquals(0, rb.bufferedCount())
    }
}
