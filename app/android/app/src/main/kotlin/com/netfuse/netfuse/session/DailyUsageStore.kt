package com.netfuse.netfuse.session

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.netfuse.netfuse.bridge.LinkTransport
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.util.concurrent.ConcurrentHashMap

private val Context.netFuseUsageDataStore: DataStore<Preferences> by preferencesDataStore(
    name = "netfuse_daily_usage",
)

data class DailyTransportBytes(
    val isoDate: String,
    val wifiBytes: Long = 0L,
    val cellularBytes: Long = 0L,
    val ethernetBytes: Long = 0L,
    val bluetoothBytes: Long = 0L,
) {
    val totalBytes: Long
        get() = wifiBytes + cellularBytes + ethernetBytes + bluetoothBytes

    fun forTransport(transport: LinkTransport): Long = when (transport) {
        LinkTransport.WIFI -> wifiBytes
        LinkTransport.CELLULAR -> cellularBytes
        LinkTransport.ETHERNET -> ethernetBytes
        LinkTransport.BLUETOOTH -> bluetoothBytes
    }
}

/**
 * Pure, deterministic in-memory ledger backing [DailyUsageStore].
 * Stores strictly real observed byte counts per local calendar date and transport,
 * with automatic 30-day retention pruning and zero simulated/random seed values.
 */
class DailyUsageLedger(
    private val todayProvider: () -> LocalDate = { LocalDate.now() },
    private val retentionDays: Int = 30,
) {
    private val byDate = ConcurrentHashMap<String, DailyTransportBytes>()

    fun todayIso(): String = todayProvider().format(DateTimeFormatter.ISO_LOCAL_DATE)

    @Synchronized
    fun hydrate(entries: Map<String, DailyTransportBytes>) {
        val cutoff = todayProvider().minusDays((retentionDays - 1).toLong())
        for ((iso, record) in entries) {
            val parsed = runCatching { LocalDate.parse(iso) }.getOrNull() ?: continue
            if (parsed.isBefore(cutoff)) continue
            val existing = byDate[iso]
            byDate[iso] = if (existing == null) {
                record
            } else {
                DailyTransportBytes(
                    isoDate = iso,
                    wifiBytes = maxOf(existing.wifiBytes, record.wifiBytes),
                    cellularBytes = maxOf(existing.cellularBytes, record.cellularBytes),
                    ethernetBytes = maxOf(existing.ethernetBytes, record.ethernetBytes),
                    bluetoothBytes = maxOf(existing.bluetoothBytes, record.bluetoothBytes),
                )
            }
        }
        pruneLocked()
    }

    @Synchronized
    fun addBytes(transport: LinkTransport, deltaBytes: Long): Long {
        if (deltaBytes <= 0L) return todayBytesFor(transport)
        val today = todayIso()
        val cur = byDate[today] ?: DailyTransportBytes(isoDate = today)
        val updated = when (transport) {
            LinkTransport.WIFI -> cur.copy(wifiBytes = cur.wifiBytes + deltaBytes)
            LinkTransport.CELLULAR -> cur.copy(cellularBytes = cur.cellularBytes + deltaBytes)
            LinkTransport.ETHERNET -> cur.copy(ethernetBytes = cur.ethernetBytes + deltaBytes)
            LinkTransport.BLUETOOTH -> cur.copy(bluetoothBytes = cur.bluetoothBytes + deltaBytes)
        }
        byDate[today] = updated
        pruneLocked()
        return updated.forTransport(transport)
    }

    @Synchronized
    fun todayBytesFor(transport: LinkTransport): Long {
        val rec = byDate[todayIso()] ?: return 0L
        return rec.forTransport(transport)
    }

    @Synchronized
    fun snapshotDays(): Map<String, DailyTransportBytes> {
        pruneLocked()
        return byDate.toMap()
    }

    private fun pruneLocked() {
        val cutoff = todayProvider().minusDays((retentionDays - 1).toLong())
        val toRemove = byDate.keys.filter { iso ->
            val parsed = runCatching { LocalDate.parse(iso) }.getOrNull()
            parsed == null || parsed.isBefore(cutoff)
        }
        for (k in toRemove) {
            byDate.remove(k)
        }
    }
}

/**
 * DataStore-backed persistent daily per-transport usage store (last 30 calendar days).
 * Guarantees individual network data usage is 100% real-time and survives app/service restarts.
 */
class DailyUsageStore(private val context: Context) {
    private val ledger = DailyUsageLedger()

    @Volatile
    private var loaded = false

    @Volatile
    private var dirty = false

    suspend fun loadIfNeeded() {
        if (loaded) return
        val restored = context.netFuseUsageDataStore.data.map { prefs ->
            val grouped = mutableMapOf<String, DailyTransportBytes>()
            for ((key, value) in prefs.asMap()) {
                val bytes = value as? Long ?: continue
                if (bytes <= 0L) continue
                val parts = key.name.split("_", limit = 2)
                if (parts.size != 2) continue
                val kind = parts[0]
                val iso = parts[1]
                val cur = grouped[iso] ?: DailyTransportBytes(isoDate = iso)
                grouped[iso] = when (kind) {
                    "wifi" -> cur.copy(wifiBytes = bytes)
                    "cell" -> cur.copy(cellularBytes = bytes)
                    "eth" -> cur.copy(ethernetBytes = bytes)
                    "bt" -> cur.copy(bluetoothBytes = bytes)
                    else -> cur
                }
            }
            grouped
        }.first()
        ledger.hydrate(restored)
        loaded = true
    }

    fun recordBytes(transport: LinkTransport, deltaBytes: Long): Long {
        if (deltaBytes > 0L) {
            dirty = true
        }
        return ledger.addBytes(transport, deltaBytes)
    }

    fun todayBytesFor(transport: LinkTransport): Long = ledger.todayBytesFor(transport)

    fun snapshotMapForChannel(): Map<String, Map<String, Long>> {
        return ledger.snapshotDays().mapValues { (_, rec) ->
            mapOf(
                "wifiBytes" to rec.wifiBytes,
                "cellularBytes" to rec.cellularBytes,
                "ethernetBytes" to rec.ethernetBytes,
                "bluetoothBytes" to rec.bluetoothBytes,
            )
        }
    }

    suspend fun flushIfDirty() {
        if (!dirty) return
        dirty = false
        val snapshot = ledger.snapshotDays()
        context.netFuseUsageDataStore.edit { prefs ->
            val validKeys = HashSet<String>()
            for ((iso, rec) in snapshot) {
                if (rec.wifiBytes > 0L) {
                    val k = "wifi_$iso"
                    validKeys.add(k)
                    prefs[longPreferencesKey(k)] = rec.wifiBytes
                }
                if (rec.cellularBytes > 0L) {
                    val k = "cell_$iso"
                    validKeys.add(k)
                    prefs[longPreferencesKey(k)] = rec.cellularBytes
                }
                if (rec.ethernetBytes > 0L) {
                    val k = "eth_$iso"
                    validKeys.add(k)
                    prefs[longPreferencesKey(k)] = rec.ethernetBytes
                }
                if (rec.bluetoothBytes > 0L) {
                    val k = "bt_$iso"
                    validKeys.add(k)
                    prefs[longPreferencesKey(k)] = rec.bluetoothBytes
                }
            }
            val staleKeys = prefs.asMap().keys.filter { it.name !in validKeys }
            for (k in staleKeys) {
                prefs.remove(k)
            }
        }
    }
}
