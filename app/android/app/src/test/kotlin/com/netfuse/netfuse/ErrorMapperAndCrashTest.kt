package com.netfuse.netfuse

import com.netfuse.netfuse.errors.CrashMarkerStore
import com.netfuse.netfuse.errors.ErrorMapper
import com.netfuse.netfuse.errors.TunnelError
import com.netfuse.netfuse.errors.TunnelException
import org.bouncycastle.crypto.InvalidCipherTextException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.net.SocketTimeoutException
import java.net.UnknownHostException
import javax.crypto.AEADBadTagException

class ErrorMapperAndCrashTest {
    @Test
    fun allSixteenFlowErrorCodesExistInTunnelError() {
        val errors: List<TunnelError> = listOf(
            TunnelError.NoUsableLinks,
            TunnelError.OnlyOneLink,
            TunnelError.LinkNoInternet("wifi-1"),
            TunnelError.VpnPermissionDenied,
            TunnelError.VpnRevoked,
            TunnelError.ServerUnreachable(exhausted = false),
            TunnelError.AuthExpired,
            TunnelError.ServerBusy,
            TunnelError.QuotaExceeded("1 Dec"),
            TunnelError.HandshakeRejected,
            TunnelError.ServiceKilled,
            TunnelError.CrashRecovered,
            TunnelError.BondingSlowerThanSingle("High jitter"),
            TunnelError.UsbAdapterNotRecognised,
            TunnelError.BluetoothPanFailed,
            TunnelError.Unknown("IllegalStateException"),
        )
        val codes = errors.map { it.code }.toSet()
        assertEquals(16, codes.size)
        assertTrue("SEC-001" in codes)
        assertFalse(TunnelError.HandshakeRejected.retryable)
    }

    @Test
    fun errorMapperMapsExceptionsWithoutLeakingRawMessages() {
        val secretMsg = "SENSITIVE_TOKEN_12345_192.168.1.44"
        val cases = listOf(
            UnknownHostException(secretMsg) to "SRV-001",
            SocketTimeoutException(secretMsg) to "SRV-001",
            AEADBadTagException(secretMsg) to "SEC-001",
            InvalidCipherTextException(secretMsg) to "SEC-001",
            SecurityException(secretMsg) to "VPN-001",
            IllegalStateException(secretMsg) to "GEN-000",
            TunnelException(TunnelError.QuotaExceeded("2026-12-01")) to "SRV-004",
        )
        for ((throwable, expectedCode) in cases) {
            val mapped = ErrorMapper.from(throwable)
            assertEquals(expectedCode, mapped.code)
            val allContextText = mapped.context.entries.joinToString(" ") { "${it.key}=${it.value}" }
            assertFalse(
                "ErrorMapper leaked raw exception message for ${throwable.javaClass.simpleName}",
                allContextText.contains(secretMsg),
            )
        }
        val unknown = ErrorMapper.from(IllegalStateException(secretMsg))
        assertEquals("IllegalStateException", unknown.context["cause"])
    }

    @Test
    fun crashMarkerStoreWritesReadsAndClearsRedactedRecord() {
        val tmpFile = File.createTempFile("nf_crash_test", ".txt")
        tmpFile.delete()
        val store = CrashMarkerStore(tmpFile)
        assertNull(store.read())

        store.write(RuntimeException("sensitive ip 10.0.0.5"), nowMs = 1_700_000_000_000L)
        val raw = tmpFile.readText()
        assertFalse(raw.contains("10.0.0.5"))

        val record = store.read()
        assertNotNull(record)
        assertEquals("GEN-000", record!!.code)
        assertEquals(1_700_000_000_000L, record.timestampMs)

        store.clear()
        assertNull(store.read())
        assertFalse(tmpFile.exists())
    }
}
