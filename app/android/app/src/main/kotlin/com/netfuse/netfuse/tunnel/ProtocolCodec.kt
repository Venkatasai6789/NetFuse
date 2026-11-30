package com.netfuse.netfuse.tunnel

import org.bouncycastle.crypto.agreement.X25519Agreement
import org.bouncycastle.crypto.digests.SHA256Digest
import org.bouncycastle.crypto.generators.HKDFBytesGenerator
import org.bouncycastle.crypto.modes.ChaCha20Poly1305
import org.bouncycastle.crypto.params.AEADParameters
import org.bouncycastle.crypto.params.HKDFParameters
import org.bouncycastle.crypto.params.KeyParameter
import org.bouncycastle.crypto.params.X25519PrivateKeyParameters
import org.bouncycastle.crypto.params.X25519PublicKeyParameters
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.security.SecureRandom

/**
 * NetFuse Wire Protocol v1 codec & audited cryptography (proto/PROTOCOL.md, ADR-0003).
 *
 * Frame layout (big-endian):
 *   0: Ver (1B = 1) | 1: Type (1B) | 2: PathID (1B) | 3: Reserved/Epoch (1B)
 *   4..11: SessionID (8B) | 12..19: PacketNumber (8B)
 *   20..end: ChaCha20-Poly1305 ciphertext + 16B Poly1305 tag (20B header = AAD)
 */
object ProtocolCodec {
    const val VERSION: Byte = 1
    const val HEADER_LEN: Int = 20
    const val TAG_LEN: Int = 16
    const val NONCE_LEN: Int = 12
    const val KEY_LEN: Int = 32

    const val TYPE_DATA: Byte = 1
    const val TYPE_PROBE: Byte = 2
    const val TYPE_PROBE_ACK: Byte = 3
    const val TYPE_CONTROL: Byte = 4
    const val TYPE_CLOSE: Byte = 5

    private val HKDF_INFO = "netfuse v1 keys".toByteArray(Charsets.US_ASCII)

    data class Header(
        val version: Byte,
        val type: Byte,
        val pathId: Byte,
        val reserved: Byte,
        val sessionId: Long,
        val packetNumber: Long,
    )

    data class KeyPairBytes(val privateKey: ByteArray, val publicKey: ByteArray)

    data class SessionKeys(val clientToServer: ByteArray, val serverToClient: ByteArray)

    fun generateX25519KeyPair(rng: SecureRandom = SecureRandom()): KeyPairBytes {
        val priv = X25519PrivateKeyParameters(rng)
        return KeyPairBytes(priv.encoded, priv.generatePublicKey().encoded)
    }

    /**
     * Derives directional 32-byte ChaCha20-Poly1305 keys matching Go `server/internal/proto`.
     */
    fun deriveSessionKeys(
        clientPrivateKey: ByteArray,
        clientPublicKey: ByteArray,
        serverPublicKey: ByteArray,
    ): SessionKeys {
        require(clientPrivateKey.size == 32 && clientPublicKey.size == 32 && serverPublicKey.size == 32) {
            "X25519 keys must be 32 bytes"
        }
        val priv = X25519PrivateKeyParameters(clientPrivateKey, 0)
        val pub = X25519PublicKeyParameters(serverPublicKey, 0)
        val shared = ByteArray(32)
        val agreement = X25519Agreement()
        agreement.init(priv)
        agreement.calculateAgreement(pub, shared, 0)

        return deriveFromSharedSecret(shared, clientPublicKey, serverPublicKey)
    }

    fun deriveFromSharedSecret(
        sharedSecret: ByteArray,
        clientPublicKey: ByteArray,
        serverPublicKey: ByteArray,
    ): SessionKeys {
        val salt = ByteArray(64)
        System.arraycopy(clientPublicKey, 0, salt, 0, 32)
        System.arraycopy(serverPublicKey, 0, salt, 32, 32)

        val hkdf = HKDFBytesGenerator(SHA256Digest())
        hkdf.init(HKDFParameters(sharedSecret, salt, HKDF_INFO))
        val okm = ByteArray(64)
        hkdf.generateBytes(okm, 0, 64)
        return SessionKeys(
            clientToServer = okm.copyOfRange(0, 32),
            serverToClient = okm.copyOfRange(32, 64),
        )
    }

    fun writeHeader(
        buf: ByteBuffer,
        type: Byte,
        pathId: Byte,
        sessionId: Long,
        packetNumber: Long,
        reserved: Byte = 0,
    ) {
        buf.order(ByteOrder.BIG_ENDIAN)
        buf.put(VERSION)
        buf.put(type)
        buf.put(pathId)
        buf.put(reserved)
        buf.putLong(sessionId)
        buf.putLong(packetNumber)
    }

    fun encodeHeaderBytes(
        type: Byte,
        pathId: Byte,
        sessionId: Long,
        packetNumber: Long,
        reserved: Byte = 0,
    ): ByteArray {
        val out = ByteArray(HEADER_LEN)
        writeHeader(ByteBuffer.wrap(out), type, pathId, sessionId, packetNumber, reserved)
        return out
    }

    fun parseHeader(packet: ByteArray, offset: Int = 0, length: Int = packet.size - offset): Header? {
        if (length < HEADER_LEN + TAG_LEN) return null
        val buf = ByteBuffer.wrap(packet, offset, HEADER_LEN).order(ByteOrder.BIG_ENDIAN)
        val ver = buf.get()
        if (ver != VERSION) return null
        val type = buf.get()
        val pathId = buf.get()
        val reserved = buf.get()
        val sessionId = buf.long
        val pn = buf.long
        return Header(ver, type, pathId, reserved, sessionId, pn)
    }

    fun nonceForPacketNumber(packetNumber: Long): ByteArray {
        val nonce = ByteArray(NONCE_LEN)
        val buf = ByteBuffer.wrap(nonce).order(ByteOrder.BIG_ENDIAN)
        buf.putInt(0)
        buf.putLong(packetNumber)
        return nonce
    }

    /**
     * Encrypts [plaintext] using [key] with the 20-byte outer header as AEAD associated data.
     * Returns full wire frame: `header (20B) || ciphertext || poly1305 tag (16B)`.
     */
    fun seal(
        key: ByteArray,
        type: Byte,
        pathId: Byte,
        sessionId: Long,
        packetNumber: Long,
        plaintext: ByteArray,
        reserved: Byte = 0,
    ): ByteArray {
        require(key.size == KEY_LEN) { "ChaCha20-Poly1305 key must be 32 bytes" }
        require(packetNumber > 0) { "PacketNumber must be >= 1" }
        val header = encodeHeaderBytes(type, pathId, sessionId, packetNumber, reserved)
        val nonce = nonceForPacketNumber(packetNumber)

        val aead = ChaCha20Poly1305()
        aead.init(true, AEADParameters(KeyParameter(key), TAG_LEN * 8, nonce, header))

        val out = ByteArray(HEADER_LEN + aead.getOutputSize(plaintext.size))
        System.arraycopy(header, 0, out, 0, HEADER_LEN)
        val len = aead.processBytes(plaintext, 0, plaintext.size, out, HEADER_LEN)
        aead.doFinal(out, HEADER_LEN + len)
        return out
    }

    /**
     * Authenticates header AAD & Poly1305 tag and decrypts payload.
     * Throws [org.bouncycastle.crypto.InvalidCipherTextException] on any tamper or key mismatch.
     */
    fun open(key: ByteArray, frame: ByteArray, offset: Int = 0, length: Int = frame.size - offset): Pair<Header, ByteArray> {
        require(key.size == KEY_LEN) { "ChaCha20-Poly1305 key must be 32 bytes" }
        val header = parseHeader(frame, offset, length)
            ?: throw IllegalArgumentException("Malformed or truncated NetFuse frame")
        val aad = frame.copyOfRange(offset, offset + HEADER_LEN)
        val nonce = nonceForPacketNumber(header.packetNumber)
        val cipherLen = length - HEADER_LEN

        val aead = ChaCha20Poly1305()
        aead.init(false, AEADParameters(KeyParameter(key), TAG_LEN * 8, nonce, aad))
        val out = ByteArray(aead.getOutputSize(cipherLen))
        val written = aead.processBytes(frame, offset + HEADER_LEN, cipherLen, out, 0)
        val finalLen = aead.doFinal(out, written)
        val total = written + finalLen
        return header to (if (total == out.size) out else out.copyOf(total))
    }
}
