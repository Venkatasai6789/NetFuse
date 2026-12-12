package com.netfuse.netfuse.errors

import android.content.Context
import java.io.File
import java.net.SocketTimeoutException
import java.net.UnknownHostException
import javax.crypto.AEADBadTagException
import org.bouncycastle.crypto.InvalidCipherTextException

/**
 * Typed Kotlin tunnel errors matching ARCH §12.4 and FLOW §6.2.
 * UI wording NEVER lives in Kotlin; only typed error codes and redacted context cross the bridge.
 */
sealed class TunnelError(
    val code: String,
    val retryable: Boolean,
    val context: Map<String, String> = emptyMap(),
) {
    data object NoUsableLinks : TunnelError("NET-001", true)
    data object OnlyOneLink : TunnelError("NET-002", false)
    data class LinkNoInternet(val linkId: String) :
        TunnelError("NET-003", true, mapOf("linkId" to linkId))
    data object VpnPermissionDenied : TunnelError("VPN-001", false)
    data object VpnRevoked : TunnelError("VPN-002", true)
    data class ServerUnreachable(val exhausted: Boolean = false) :
        TunnelError("SRV-001", !exhausted, mapOf("exhausted" to exhausted.toString()))
    data object AuthExpired : TunnelError("SRV-002", true)
    data object ServerBusy : TunnelError("SRV-003", true)
    data class QuotaExceeded(val resetAt: String?) :
        TunnelError("SRV-004", false, resetAt?.let { mapOf("quotaResetAt" to it) } ?: emptyMap())
    data object HandshakeRejected : TunnelError("SEC-001", false)
    data object ServiceKilled : TunnelError("SYS-001", true)
    data object CrashRecovered : TunnelError("SYS-002", false)
    data class BondingSlowerThanSingle(val reason: String) :
        TunnelError("PERF-001", false, mapOf("reason" to reason))
    data object UsbAdapterNotRecognised : TunnelError("USB-001", false)
    data object BluetoothPanFailed : TunnelError("BT-001", true)
    data object BoostSourceInvalid : TunnelError("BST-001", false)
    data class BoostServerRejected(val status: Int) :
        TunnelError("BST-002", false, mapOf("status" to status.toString()))
    data object BoostTorrentMetadataFailed : TunnelError("BST-003", true)
    data object BoostStorageFailed : TunnelError("BST-004", false)
    data object BoostMediaPlaybackFailed : TunnelError("BST-005", true)
    data object BoostInterruptedBySystem : TunnelError("BST-006", true)
    data class Unknown(val causeClass: String) :
        TunnelError("GEN-000", true, mapOf("cause" to causeClass))
}

class TunnelException(val tunnelError: TunnelError) : Exception(tunnelError.code)

/**
 * Converts low-level JVM/Android throwables into [TunnelError] codes.
 * NEVER copies exception messages (ARCH §12.4).
 */
object ErrorMapper {
    fun from(t: Throwable): TunnelError = when (t) {
        is TunnelException -> t.tunnelError
        is UnknownHostException, is SocketTimeoutException -> TunnelError.ServerUnreachable()
        is AEADBadTagException, is InvalidCipherTextException -> TunnelError.HandshakeRejected
        is SecurityException -> TunnelError.VpnPermissionDenied
        else -> TunnelError.Unknown(t.javaClass.simpleName)
    }
}

/**
 * Lightweight redacted crash marker written by [Thread.setDefaultUncaughtExceptionHandler] (ARCH §12.6).
 */
class CrashMarkerStore(private val markerFile: File) {
    constructor(context: Context) : this(File(context.filesDir, "nf_crash_marker.txt"))

    data class CrashRecord(val code: String, val timestampMs: Long)

    fun write(throwable: Throwable, nowMs: Long = System.currentTimeMillis()) {
        val code = ErrorMapper.from(throwable).code
        runCatching {
            markerFile.parentFile?.mkdirs()
            markerFile.writeText("$code|$nowMs")
        }
    }

    fun read(): CrashRecord? {
        if (!markerFile.exists()) return null
        return runCatching {
            val parts = markerFile.readText().trim().split("|")
            if (parts.size >= 2) {
                CrashRecord(parts[0], parts[1].toLongOrNull() ?: 0L)
            } else {
                CrashRecord("SYS-002", 0L)
            }
        }.getOrNull()
    }

    fun clear() {
        runCatching { if (markerFile.exists()) markerFile.delete() }
    }
}
