package com.netfuse.netfuse.session

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.netfuse.netfuse.bridge.LinkRole
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map

private val Context.netFuseDataStore: DataStore<Preferences> by preferencesDataStore(
    name = "netfuse_service_state",
)

data class DesiredState(
    val desiredConnected: Boolean = false,
    val selectedServerId: String = "auto",
    val customBondServer: String = "",
    val strictFailMode: Boolean = false,
    val reconnectOnBoot: Boolean = false,
    val appMode: String = "vpsVpn",
    val linkRoles: Map<String, LinkRole> = emptyMap(),
    val linkBudgetsMb: Map<String, Int?> = emptyMap(),
)

/**
 * Persists tunnel desired state in AndroidX DataStore so the foreground VPN service
 * survives Flutter UI process death and optional device reboot (ARCH Appendix C).
 */
class DesiredStateStore(private val context: Context) {
    private val kDesiredConnected = booleanPreferencesKey("desired_connected")
    private val kSelectedServer = stringPreferencesKey("selected_server_id")
    private val kCustomBondServer = stringPreferencesKey("custom_bond_server")
    private val kStrictFail = booleanPreferencesKey("strict_fail_mode")
    private val kReconnectBoot = booleanPreferencesKey("reconnect_on_boot")
    private val kAppMode = stringPreferencesKey("app_mode")

    private fun roleKey(linkId: String) = stringPreferencesKey("role_$linkId")
    private fun budgetKey(linkId: String) = intPreferencesKey("budget_$linkId")

    suspend fun read(): DesiredState {
        return context.netFuseDataStore.data.map { p ->
            val roles = mutableMapOf<String, LinkRole>()
            val budgets = mutableMapOf<String, Int?>()
            for ((k, v) in p.asMap()) {
                when {
                    k.name.startsWith("role_") && v is String -> {
                        val id = k.name.removePrefix("role_")
                        runCatching { LinkRole.valueOf(v) }.getOrNull()?.let { roles[id] = it }
                    }
                    k.name.startsWith("budget_") && v is Int -> {
                        val id = k.name.removePrefix("budget_")
                        budgets[id] = if (v < 0) null else v
                    }
                }
            }
            DesiredState(
                desiredConnected = p[kDesiredConnected] ?: false,
                selectedServerId = p[kSelectedServer] ?: "auto",
                customBondServer = p[kCustomBondServer] ?: "",
                strictFailMode = p[kStrictFail] ?: false,
                reconnectOnBoot = p[kReconnectBoot] ?: false,
                appMode = p[kAppMode] ?: "vpsVpn",
                linkRoles = roles,
                linkBudgetsMb = budgets,
            )
        }.first()
    }

    suspend fun setDesiredConnected(connected: Boolean) {
        context.netFuseDataStore.edit { it[kDesiredConnected] = connected }
    }

    suspend fun setSelectedServer(serverId: String) {
        context.netFuseDataStore.edit { it[kSelectedServer] = serverId }
    }

    suspend fun setCustomBondServer(endpoint: String) {
        context.netFuseDataStore.edit { it[kCustomBondServer] = endpoint.trim() }
    }

    suspend fun setStrictFailMode(strict: Boolean) {
        context.netFuseDataStore.edit { it[kStrictFail] = strict }
    }

    suspend fun setReconnectOnBoot(enabled: Boolean) {
        context.netFuseDataStore.edit { it[kReconnectBoot] = enabled }
    }

    suspend fun setAppMode(mode: String) {
        context.netFuseDataStore.edit { it[kAppMode] = mode }
    }

    suspend fun setLinkRole(linkId: String, role: LinkRole) {
        context.netFuseDataStore.edit { it[roleKey(linkId)] = role.name }
    }

    suspend fun setLinkBudgetMb(linkId: String, mb: Int?) {
        context.netFuseDataStore.edit { it[budgetKey(linkId)] = mb ?: -1 }
    }

    suspend fun clearAll() {
        context.netFuseDataStore.edit { it.clear() }
    }
}
