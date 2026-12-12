package com.netfuse.netfuse.boost

import android.content.Context
import com.netfuse.netfuse.bridge.boost.AppMode
import com.netfuse.netfuse.session.DesiredStateStore
import com.netfuse.netfuse.vpn.BondVpnService
import kotlinx.coroutines.runBlocking
import java.util.concurrent.CopyOnWriteArrayList

enum class BoostAppMode {
    ON_DEVICE_BOOST,
    VPS_VPN;

    fun toPigeon(): AppMode = when (this) {
        ON_DEVICE_BOOST -> AppMode.ON_DEVICE_BOOST
        VPS_VPN -> AppMode.VPS_VPN
    }

    companion object {
        fun fromStorage(raw: String?): BoostAppMode = when (raw) {
            "onDeviceBoost" -> ON_DEVICE_BOOST
            else -> VPS_VPN
        }

        fun fromPigeon(mode: AppMode): BoostAppMode = when (mode) {
            AppMode.ON_DEVICE_BOOST -> ON_DEVICE_BOOST
            AppMode.VPS_VPN -> VPS_VPN
        }
    }

    fun toStorage(): String = when (this) {
        ON_DEVICE_BOOST -> "onDeviceBoost"
        VPS_VPN -> "vpsVpn"
    }
}

/**
 * Enforces strict mutual exclusivity between On-Device Boost Mode and VPS/VPN Mode.
 * Zero Android framework dependencies in the core class so it is 100% unit-testable.
 */
class ModeCoordinator(
    private val isVpnRunning: () -> Boolean,
    private val stopVpnSync: () -> Unit,
    private val pauseAllBoostJobs: () -> Unit,
    private val persistMode: (BoostAppMode) -> Unit,
    initialMode: BoostAppMode = BoostAppMode.VPS_VPN,
) {
    @Volatile
    private var mode: BoostAppMode = initialMode
    private val lock = Any()

    fun currentMode(): BoostAppMode = mode

    fun switchMode(target: BoostAppMode): BoostAppMode = synchronized(lock) {
        when (target) {
            BoostAppMode.ON_DEVICE_BOOST -> {
                if (isVpnRunning()) {
                    stopVpnSync()
                }
            }
            BoostAppMode.VPS_VPN -> {
                pauseAllBoostJobs()
            }
        }
        mode = target
        persistMode(target)
        mode
    }

    /**
     * Guard called right before starting BondVpnService (from NetFuseBridge.connect or BootReceiver)
     * so Boost transfers can never keep running alongside the VPN tunnel.
     */
    fun prepareForVpnStart() {
        synchronized(lock) {
            pauseAllBoostJobs()
            mode = BoostAppMode.VPS_VPN
            persistMode(BoostAppMode.VPS_VPN)
        }
    }
}

object SharedModeCoordinator {
    val modeListeners = CopyOnWriteArrayList<(BoostAppMode) -> Unit>()

    @Volatile
    private var coordinator: ModeCoordinator? = null

    fun get(context: Context): ModeCoordinator {
        val existing = coordinator
        if (existing != null) return existing
        synchronized(this) {
            val again = coordinator
            if (again != null) return again
            val appCtx = context.applicationContext
            val store = DesiredStateStore(appCtx)
            val saved = runCatching { runBlocking { store.read() } }.getOrNull()
            val initial = if (BondVpnService.instance != null) {
                BoostAppMode.VPS_VPN
            } else {
                BoostAppMode.fromStorage(saved?.appMode)
            }
            val created = ModeCoordinator(
                isVpnRunning = { BondVpnService.instance != null || BondVpnService.isAlive.get() },
                stopVpnSync = {
                    runCatching { runBlocking { store.setDesiredConnected(false) } }
                    BondVpnService.instance?.stopForBoostMode()
                },
                pauseAllBoostJobs = {
                    BoostRuntime.pauseAllActiveJobs()
                },
                persistMode = { next ->
                    runCatching { runBlocking { store.setAppMode(next.toStorage()) } }
                    modeListeners.forEach { it(next) }
                },
                initialMode = initial,
            )
            coordinator = created
            return created
        }
    }
}
