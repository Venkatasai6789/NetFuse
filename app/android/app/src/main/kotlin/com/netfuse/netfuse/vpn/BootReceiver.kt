package com.netfuse.netfuse.vpn

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat
import com.netfuse.netfuse.session.DesiredStateStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/**
 * Restores the VPN service after device reboot ONLY if the user opted in to
 * "Reconnect on restart" (ADR-0001 D3, FLOW §7).
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        val pending = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try {
                val state = DesiredStateStore(context.applicationContext).read()
                if (state.reconnectOnBoot && state.desiredConnected && state.appMode != "onDeviceBoost") {
                    com.netfuse.netfuse.boost.SharedModeCoordinator.get(context).prepareForVpnStart()
                    val svc = Intent(context, BondVpnService::class.java).apply {
                        action = BondVpnService.ACTION_CONNECT
                        putExtra(BondVpnService.EXTRA_SERVER_ID, state.selectedServerId)
                    }
                    ContextCompat.startForegroundService(context, svc)
                }
            } finally {
                pending.finish()
            }
        }
    }
}
