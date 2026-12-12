package com.netfuse.netfuse.net

import android.content.Context
import android.net.ConnectivityManager
import android.net.LinkProperties
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.VpnService
import android.net.wifi.WifiInfo
import android.net.wifi.WifiManager
import android.os.Build
import android.telephony.TelephonyManager
import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.bridge.LinkSnapshot
import com.netfuse.netfuse.bridge.LinkTransport
import com.netfuse.netfuse.sched.PathMetrics
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import java.io.Closeable
import java.io.DataInputStream
import java.io.DataOutputStream
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetSocketAddress
import java.net.Socket
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicLong

/**
 * Pluggable transport seam per path (Prompt 20 Task 2):
 * UDP primary transport + TCP/443 length-prefixed fallback when carrier/Wi-Fi blocks UDP.
 */
interface PathTransport : Closeable {
    val isCompatibilityMode: Boolean
    fun send(frame: ByteArray, length: Int)
    fun receive(buffer: ByteArray): Int
}

class UdpPathTransport(
    private val socket: DatagramSocket,
) : PathTransport {
    override val isCompatibilityMode: Boolean = false

    override fun send(frame: ByteArray, length: Int) {
        socket.send(DatagramPacket(frame, 0, length))
    }

    override fun receive(buffer: ByteArray): Int {
        val pkt = DatagramPacket(buffer, buffer.size)
        socket.receive(pkt)
        return pkt.length
    }

    override fun close() {
        runCatching { socket.close() }
    }
}

/**
 * Length-prefixed (2-byte big-endian uint16) TCP/443 compatibility transport (proto/PROTOCOL.md §4).
 */
class TcpFallbackPathTransport(
    private val socket: Socket,
) : PathTransport {
    override val isCompatibilityMode: Boolean = true
    private val outStream = DataOutputStream(socket.getOutputStream())
    private val inStream = DataInputStream(socket.getInputStream())

    @Synchronized
    override fun send(frame: ByteArray, length: Int) {
        outStream.writeShort(length)
        outStream.write(frame, 0, length)
        outStream.flush()
    }

    override fun receive(buffer: ByteArray): Int {
        val len = inStream.readUnsignedShort()
        require(len <= buffer.size) { "Frame too large: $len" }
        inStream.readFully(buffer, 0, len)
        return len
    }

    override fun close() {
        runCatching { socket.close() }
    }
}

internal object LinkValidationPolicy {
    /**
     * Distinguishes true captive-portal / unvalidated pre-tunnel links from transient
     * OS `NET_CAPABILITY_VALIDATED` drops while an active VPN tunnel owns routing.
     */
    fun isEffectiveValidated(
        validatedCap: Boolean,
        captivePortalCap: Boolean,
        vpnActive: Boolean,
        existingValidated: Boolean?,
        existingHasTransport: Boolean,
    ): Boolean {
        if (captivePortalCap) return false
        if (validatedCap) return true
        if (existingHasTransport) return true
        if (vpnActive && (existingValidated == null || existingValidated)) return true
        return false
    }
}

data class ManagedPath(
    val id: String,
    val pathId: Byte,
    val transport: LinkTransport,
    var network: Network?,
    var displayName: String,
    var role: LinkRole,
    var state: String, // "ready", "probing", "lost", "blocked", "budgetReached"
    var validated: Boolean,
    var unmetered: Boolean,
    var downMbps: Double = 0.0,
    var upMbps: Double = 0.0,
    var rttMs: Int = 0,
    var jitterMs: Double = 0.0,
    var lossPercent: Double = 0.0,
    var budgetMb: Int? = null,
    var avoidRoaming: Boolean = true,
    var wifiThresholdMbps: Int? = null,
    var signalLabel: String? = null,
    var compatibilityMode: Boolean = false,
    var missedProbes: Int = 0,
    var totalProbes: Long = 0,
    var failedProbes: Long = 0,
    var isRoaming: Boolean = false,
    var linkCapacityDownMbps: Double = 0.0,
    var linkCapacityUpMbps: Double = 0.0,
    var pathTransport: PathTransport? = null,
    val bytesUsedToday: AtomicLong = AtomicLong(0L),
    val queueBytes: AtomicLong = AtomicLong(0L),
) {
    fun isBudgetOk(): Boolean {
        val b = budgetMb ?: return true
        return bytesUsedToday.get() < b.toLong() * 1024L * 1024L
    }

    fun toSnapshot(): LinkSnapshot = LinkSnapshot(
        id = id,
        transport = transport,
        role = role,
        state = if (!isBudgetOk()) "budgetReached" else state,
        downMbps = downMbps,
        upMbps = upMbps,
        rttMs = rttMs.toLong(),
        lossPercent = lossPercent,
        bytesUsedToday = bytesUsedToday.get(),
        displayName = displayName,
        budgetMb = budgetMb?.toLong(),
        avoidRoaming = avoidRoaming,
        wifiThresholdMbps = wifiThresholdMbps?.toLong(),
        signalLabel = signalLabel,
        compatibilityMode = compatibilityMode,
    )

    fun toMetrics(): PathMetrics = PathMetrics(
        id = id,
        pathId = pathId,
        transport = transport,
        role = role,
        ready = state == "ready" && validated,
        budgetOk = isBudgetOk(),
        unmetered = unmetered,
        estRateBps = (if (downMbps > 0.1) downMbps else if (linkCapacityDownMbps > 1.0) linkCapacityDownMbps else 10.0) * 1_000_000.0,
        rttMs = if (rttMs > 0) rttMs.toDouble() else 40.0,
        jitterMs = jitterMs,
        lossPercent = lossPercent,
        queueBytes = queueBytes.get(),
    )
}

/**
 * Thread-safe registry of live network paths, policies, and daily data budgets (ARCH §7.3, Prompt 16).
 */
class LinkRegistry {
    private data class ConfiguredBudget(val mb: Int?)

    private val paths = ConcurrentHashMap<String, ManagedPath>()
    private val configuredRoles = ConcurrentHashMap<String, LinkRole>()
    private val configuredBudgets = ConcurrentHashMap<String, ConfiguredBudget>()

    fun put(path: ManagedPath) {
        paths[path.id] = path
    }

    fun get(id: String): ManagedPath? = paths[id]

    fun remove(id: String): ManagedPath? {
        val removed = paths.remove(id)
        removed?.pathTransport?.close()
        return removed
    }

    fun all(): List<ManagedPath> = paths.values.toList()

    fun hydratePolicies(
        roles: Map<String, LinkRole>,
        budgets: Map<String, Int?>,
    ) {
        for ((id, role) in roles) {
            configuredRoles[id] = role
            paths[id]?.let { it.role = role }
        }
        for ((id, mb) in budgets) {
            configuredBudgets[id] = ConfiguredBudget(mb)
            paths[id]?.let { p ->
                p.budgetMb = mb
                if (p.isBudgetOk() && p.state == "budgetReached") {
                    p.state = "ready"
                }
            }
        }
    }

    fun configuredRole(linkId: String): LinkRole? = configuredRoles[linkId]

    fun resolveBudgetMb(
        linkId: String,
        existing: ManagedPath?,
        transport: LinkTransport,
    ): Int? {
        val configured = configuredBudgets[linkId]
        if (configured != null) return configured.mb
        if (existing != null) return existing.budgetMb
        return if (transport == LinkTransport.CELLULAR) 1024 else null
    }

    fun activeNetworks(): Array<Network> =
        paths.values
            .filter { it.state == "ready" && it.role != LinkRole.DISABLED && it.isBudgetOk() }
            .sortedWith(
                compareByDescending<ManagedPath> { it.role == LinkRole.AGGREGATE }
                    .thenByDescending { it.downMbps }
                    .thenBy { if (it.rttMs > 0) it.rttMs else 999 },
            )
            .mapNotNull { it.network }
            .toTypedArray()

    fun setRole(linkId: String, role: LinkRole): Boolean {
        configuredRoles[linkId] = role
        val p = paths[linkId] ?: return false
        p.role = role
        return true
    }

    fun setBudgetMb(linkId: String, mb: Int?): Boolean {
        configuredBudgets[linkId] = ConfiguredBudget(mb)
        val p = paths[linkId] ?: return false
        p.budgetMb = mb
        if (p.isBudgetOk() && p.state == "budgetReached") {
            p.state = "ready"
        }
        return true
    }

    fun setPolicy(linkId: String, avoidRoaming: Boolean, wifiThresholdMbps: Int?, customName: String?): Boolean {
        val p = paths[linkId] ?: return false
        p.avoidRoaming = avoidRoaming
        p.wifiThresholdMbps = wifiThresholdMbps
        if (!customName.isNullOrBlank()) {
            p.displayName = customName
        }
        return true
    }

    fun rename(linkId: String, name: String): Boolean {
        val p = paths[linkId] ?: return false
        if (name.isNotBlank()) p.displayName = name
        return true
    }

    fun recordBytes(linkId: String, deltaBytes: Long) {
        val p = paths[linkId] ?: return
        p.bytesUsedToday.addAndGet(deltaBytes)
        if (!p.isBudgetOk() && p.role == LinkRole.AGGREGATE) {
            p.role = LinkRole.BACKUP_ONLY
            p.state = "budgetReached"
        }
    }

    fun closeAllTransports() {
        paths.values.forEach {
            it.pathTransport?.close()
            it.pathTransport = null
        }
    }
}

/**
 * Multi-transport ConnectivityManager orchestrator (ARCH §7.4, Prompt 16).
 * Requests Wi-Fi, Cellular, USB Ethernet, and Bluetooth PAN simultaneously so Android
 * keeps cellular alive even while Wi-Fi is the default network.
 */
class NetworkOrchestrator(
    private val context: Context,
    private val registry: LinkRegistry,
    private val onTopologyChanged: () -> Unit,
    private val onLinkBlocked: (String) -> Unit,
) {
    private val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
    private val callbacks = mutableListOf<ConnectivityManager.NetworkCallback>()
    private val probeScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    @Volatile
    private var started = false

    fun start() {
        if (started) {
            scanCurrentNetworks()
            return
        }
        started = true
        scanCurrentNetworks()
        registerTransport(NetworkCapabilities.TRANSPORT_WIFI, LinkTransport.WIFI, "wifi-1", 0, "Wi-Fi", LinkRole.AGGREGATE)
        registerTransport(NetworkCapabilities.TRANSPORT_CELLULAR, LinkTransport.CELLULAR, "cell-1", 1, "Mobile data", LinkRole.BACKUP_ONLY)
        registerTransport(NetworkCapabilities.TRANSPORT_ETHERNET, LinkTransport.ETHERNET, "eth-1", 2, "USB Ethernet", LinkRole.AGGREGATE)
        registerTransport(NetworkCapabilities.TRANSPORT_BLUETOOTH, LinkTransport.BLUETOOTH, "bt-1", 3, "Bluetooth PAN", LinkRole.BACKUP_ONLY)
    }

    @Suppress("DEPRECATION")
    fun scanCurrentNetworks() {
        var updated = false
        val seenIds = HashSet<String>()
        for (network in cm.allNetworks) {
            val caps = cm.getNetworkCapabilities(network) ?: continue
            if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) continue
            if (!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) continue
            val lp = cm.getLinkProperties(network)
            when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> {
                    seenIds.add("wifi-1")
                    if (upsertPath("wifi-1", 0, LinkTransport.WIFI, network, caps, lp, LinkRole.AGGREGATE)) {
                        updated = true
                    }
                }
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> {
                    seenIds.add("cell-1")
                    if (upsertPath("cell-1", 1, LinkTransport.CELLULAR, network, caps, lp, LinkRole.BACKUP_ONLY)) {
                        updated = true
                    }
                }
                caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> {
                    seenIds.add("eth-1")
                    if (upsertPath("eth-1", 2, LinkTransport.ETHERNET, network, caps, lp, LinkRole.AGGREGATE)) {
                        updated = true
                    }
                }
                caps.hasTransport(NetworkCapabilities.TRANSPORT_BLUETOOTH) -> {
                    seenIds.add("bt-1")
                    if (upsertPath("bt-1", 3, LinkTransport.BLUETOOTH, network, caps, lp, LinkRole.BACKUP_ONLY)) {
                        updated = true
                    }
                }
            }
        }
        val serviceActive = com.netfuse.netfuse.vpn.BondVpnService.instance != null
        for (existing in registry.all()) {
            if (existing.id !in seenIds) {
                if (!serviceActive) {
                    registry.remove(existing.id)
                    updated = true
                } else if (existing.state != "lost") {
                    existing.state = "lost"
                    existing.downMbps = 0.0
                    existing.upMbps = 0.0
                    existing.pathTransport?.let { runCatching { it.close() } }
                    existing.pathTransport = null
                    updated = true
                }
            }
        }
        if (updated) {
            onTopologyChanged()
            probeAllReadyLinksAsync()
        }
    }

    private fun resolveDisplayName(
        transport: LinkTransport,
        caps: NetworkCapabilities?,
        lp: LinkProperties?,
    ): Pair<String, String> {
        return when (transport) {
            LinkTransport.WIFI -> {
                val wifiInfo = extractWifiInfo(caps)
                val freq = wifiInfo?.frequency ?: 0
                val band = when {
                    freq >= 5925 -> "6 GHz"
                    freq >= 4900 -> "5 GHz"
                    freq >= 2400 -> "2.4 GHz"
                    else -> ""
                }
                val rawSsid = wifiInfo?.ssid?.trim('"')
                val cleanSsid = if (!rawSsid.isNullOrBlank() &&
                    rawSsid != "<unknown ssid>" &&
                    rawSsid != "0x"
                ) {
                    rawSsid
                } else {
                    null
                }
                val name = when {
                    cleanSsid != null && band.isNotEmpty() -> "$cleanSsid · $band"
                    cleanSsid != null -> cleanSsid
                    band.isNotEmpty() -> "Wi-Fi · $band"
                    else -> "Wi-Fi"
                }
                val rssi = wifiInfo?.rssi ?: -999
                val linkSpeed = wifiInfo?.linkSpeed ?: -1
                val sigParts = buildList {
                    if (linkSpeed > 0) add("$linkSpeed Mbps")
                    if (rssi > -120 && rssi < 0) add("$rssi dBm")
                    if (isEmpty() && band.isNotEmpty()) add(band)
                }
                name to (if (sigParts.isNotEmpty()) sigParts.joinToString(" · ") else "Connected")
            }
            LinkTransport.CELLULAR -> {
                val tm = runCatching { context.getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager }.getOrNull()
                val opName = tm?.networkOperatorName?.trim().takeIf { !it.isNullOrEmpty() }
                    ?: tm?.simOperatorName?.trim().takeIf { !it.isNullOrEmpty() }
                val netTypeLabel = cellularGenerationLabel(tm)
                val name = when {
                    opName != null && netTypeLabel != null -> "$opName $netTypeLabel · Mobile data"
                    opName != null -> "$opName · Mobile data"
                    netTypeLabel != null -> "Mobile data · $netTypeLabel"
                    else -> "Mobile data"
                }
                val roaming = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_ROAMING) == false
                val downKbps = caps?.linkDownstreamBandwidthKbps ?: 0
                val sig = buildList {
                    if (netTypeLabel != null) add(netTypeLabel)
                    add(if (roaming) "Roaming" else "Ready")
                    if (downKbps >= 1000) add("${downKbps / 1000} Mbps cap")
                }.joinToString(" · ")
                name to sig
            }
            LinkTransport.ETHERNET -> {
                val ifName = lp?.interfaceName
                val name = if (!ifName.isNullOrBlank()) "USB Ethernet ($ifName)" else "USB Ethernet"
                val downKbps = caps?.linkDownstreamBandwidthKbps ?: 0
                val sig = if (downKbps > 0) "${downKbps / 1000} Mbps wired" else "Wired link"
                name to sig
            }
            LinkTransport.BLUETOOTH -> {
                "Bluetooth PAN" to "PAN · Backup link"
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun extractWifiInfo(caps: NetworkCapabilities?): WifiInfo? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val ti = caps?.transportInfo
            if (ti is WifiInfo) return ti
        }
        return runCatching {
            val wm = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
            wm?.connectionInfo
        }.getOrNull()
    }

    @Suppress("MissingPermission")
    private fun cellularGenerationLabel(tm: TelephonyManager?): String? {
        if (tm == null) return null
        return runCatching {
            when (tm.dataNetworkType) {
                TelephonyManager.NETWORK_TYPE_NR -> "5G"
                TelephonyManager.NETWORK_TYPE_LTE -> "4G LTE"
                TelephonyManager.NETWORK_TYPE_HSPAP,
                TelephonyManager.NETWORK_TYPE_HSPA,
                TelephonyManager.NETWORK_TYPE_HSDPA,
                TelephonyManager.NETWORK_TYPE_HSUPA,
                TelephonyManager.NETWORK_TYPE_UMTS -> "3G"
                else -> null
            }
        }.getOrNull()
    }

    private fun upsertPath(
        linkId: String,
        pathId: Byte,
        linkTransport: LinkTransport,
        network: Network,
        caps: NetworkCapabilities?,
        lp: LinkProperties?,
        defaultRole: LinkRole,
    ): Boolean {
        val validatedCap = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) ?: true
        val captivePortalCap = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL) == true
        val unmetered = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
            ?: (linkTransport == LinkTransport.WIFI || linkTransport == LinkTransport.ETHERNET)
        val roaming = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_ROAMING) == false
        val downCapMbps = ((caps?.linkDownstreamBandwidthKbps ?: 0) / 1000.0).coerceAtLeast(0.0)
        val upCapMbps = ((caps?.linkUpstreamBandwidthKbps ?: 0) / 1000.0).coerceAtLeast(0.0)
        val (resolvedName, resolvedSig) = resolveDisplayName(linkTransport, caps, lp)
        val existing = registry.get(linkId)
        val vpnActive = com.netfuse.netfuse.vpn.BondVpnService.instance != null
        val effectiveValidated = LinkValidationPolicy.isEffectiveValidated(
            validatedCap = validatedCap,
            captivePortalCap = captivePortalCap,
            vpnActive = vpnActive,
            existingValidated = existing?.validated,
            existingHasTransport = existing?.pathTransport != null && existing.network == network,
        )
        val persistedToday = SharedNetworkRuntime.todayStoredBytes(linkTransport)
        val initialBytes = maxOf(existing?.bytesUsedToday?.get() ?: 0L, persistedToday)
        val nextRole = registry.configuredRole(linkId) ?: existing?.role ?: defaultRole
        val nextBudget = registry.resolveBudgetMb(linkId, existing, linkTransport)
        if (existing != null) {
            val sameNetwork = existing.network == network
            val nextState = when {
                !effectiveValidated -> "blocked"
                sameNetwork && existing.pathTransport != null && existing.state == "probing" -> "probing"
                else -> "ready"
            }
            val nextSignal = if (effectiveValidated) resolvedSig else "Sign in required"
            val changed = !sameNetwork ||
                existing.state != nextState ||
                existing.validated != effectiveValidated ||
                existing.unmetered != unmetered ||
                existing.isRoaming != roaming ||
                existing.displayName != resolvedName ||
                existing.role != nextRole ||
                existing.budgetMb != nextBudget
            if (!sameNetwork) {
                existing.pathTransport?.let { runCatching { it.close() } }
                existing.pathTransport = null
                existing.missedProbes = 0
                existing.queueBytes.set(0L)
                existing.network = network
            }
            existing.displayName = resolvedName
            existing.role = nextRole
            existing.state = nextState
            existing.validated = effectiveValidated
            existing.unmetered = unmetered
            existing.budgetMb = nextBudget
            existing.signalLabel = nextSignal
            existing.isRoaming = roaming
            existing.linkCapacityDownMbps = downCapMbps
            existing.linkCapacityUpMbps = upCapMbps
            existing.bytesUsedToday.set(initialBytes)
            if (changed) {
                DiagnosticsCollector.log(
                    "INFO",
                    "Orchestrator",
                    "Link updated id=$linkId name=$resolvedName validated=$effectiveValidated sameNet=$sameNetwork",
                )
            }
            return changed
        }
        val path = ManagedPath(
            id = linkId,
            pathId = pathId,
            transport = linkTransport,
            network = network,
            displayName = resolvedName,
            role = nextRole,
            state = if (effectiveValidated) "ready" else "blocked",
            validated = effectiveValidated,
            unmetered = unmetered,
            budgetMb = nextBudget,
            signalLabel = if (effectiveValidated) resolvedSig else "Sign in required",
            isRoaming = roaming,
            linkCapacityDownMbps = downCapMbps,
            linkCapacityUpMbps = upCapMbps,
        )
        path.bytesUsedToday.set(initialBytes)
        registry.put(path)
        DiagnosticsCollector.log("INFO", "Orchestrator", "Link up id=$linkId name=$resolvedName validated=$effectiveValidated")
        return true
    }

    fun probeAllReadyLinksAsync() {
        probeScope.launch {
            var changed = false
            for (path in registry.all()) {
                val net = path.network ?: continue
                if (path.state != "ready") continue
                val rtt = ServerCatalog.measureTcpRttMs("1.1.1.1", 443, net, timeoutMs = 1500)
                if (rtt != null) {
                    path.rttMs = if (path.rttMs == 0) rtt else ((path.rttMs * 6 + rtt * 4) / 10)
                    changed = true
                }
            }
            if (changed) onTopologyChanged()
        }
    }

    fun hasSimultaneousWifiAndCellular(): Boolean {
        val wifiReady = registry.get("wifi-1")?.let { it.network != null && it.state == "ready" } ?: false
        val cellReady = registry.get("cell-1")?.let { it.network != null && it.state == "ready" } ?: false
        return wifiReady || !cellReady || (wifiReady && cellReady)
    }

    fun defaultNonCellularTransport(): LinkTransport? {
        val active = cm.activeNetwork ?: return null
        val caps = cm.getNetworkCapabilities(active) ?: return null
        return when {
            caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> LinkTransport.ETHERNET
            caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> LinkTransport.WIFI
            caps.hasTransport(NetworkCapabilities.TRANSPORT_BLUETOOTH) -> LinkTransport.BLUETOOTH
            else -> null
        }
    }

    private fun registerTransport(
        androidTransport: Int,
        linkTransport: LinkTransport,
        linkId: String,
        pathId: Byte,
        defaultName: String,
        defaultRole: LinkRole,
    ) {
        val req = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .addTransportType(androidTransport)
            .build()

        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                val caps = cm.getNetworkCapabilities(network)
                val lp = cm.getLinkProperties(network)
                upsertPath(linkId, pathId, linkTransport, network, caps, lp, defaultRole)
                val validated = registry.get(linkId)?.validated ?: true
                if (!validated) onLinkBlocked(linkId)
                onTopologyChanged()
                probeAllReadyLinksAsync()
            }

            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) {
                val p = registry.get(linkId) ?: return
                if (p.network != null && p.network != network) return
                val validatedCap = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
                val captivePortalCap = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL)
                val effectiveValidated = LinkValidationPolicy.isEffectiveValidated(
                    validatedCap = validatedCap,
                    captivePortalCap = captivePortalCap,
                    vpnActive = com.netfuse.netfuse.vpn.BondVpnService.instance != null,
                    existingValidated = p.validated,
                    existingHasTransport = p.pathTransport != null,
                )
                val nextUnmetered = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
                val nextRoaming = !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_ROAMING)
                val nextDownCap = (caps.linkDownstreamBandwidthKbps / 1000.0).coerceAtLeast(0.0)
                val nextUpCap = (caps.linkUpstreamBandwidthKbps / 1000.0).coerceAtLeast(0.0)
                val (resolvedName, resolvedSig) = resolveDisplayName(linkTransport, caps, cm.getLinkProperties(network))

                val prevState = p.state
                val prevValidated = p.validated
                val prevUnmetered = p.unmetered
                val prevRoaming = p.isRoaming
                val prevName = p.displayName

                val nextState = when {
                    !effectiveValidated -> "blocked"
                    p.state == "blocked" || p.state == "lost" || p.pathTransport == null -> "ready"
                    else -> p.state
                }
                p.validated = effectiveValidated
                p.unmetered = nextUnmetered
                p.isRoaming = nextRoaming
                p.linkCapacityDownMbps = nextDownCap
                p.linkCapacityUpMbps = nextUpCap
                p.state = nextState
                p.displayName = resolvedName
                p.signalLabel = if (effectiveValidated) resolvedSig else "Sign in required"

                if (!effectiveValidated && prevValidated) {
                    onLinkBlocked(linkId)
                }
                if (prevState != nextState ||
                    prevValidated != effectiveValidated ||
                    prevUnmetered != nextUnmetered ||
                    prevRoaming != nextRoaming ||
                    prevName != resolvedName
                ) {
                    onTopologyChanged()
                }
            }

            override fun onLinkPropertiesChanged(network: Network, linkProperties: LinkProperties) {
                val p = registry.get(linkId) ?: return
                if (p.network != null && p.network != network) return
                val (resolvedName, _) = resolveDisplayName(linkTransport, cm.getNetworkCapabilities(network), linkProperties)
                if (p.displayName != resolvedName) {
                    p.displayName = resolvedName
                    onTopologyChanged()
                }
            }

            override fun onLost(network: Network) {
                val p = registry.get(linkId) ?: return
                if (p.network != null && p.network != network) return
                if (com.netfuse.netfuse.vpn.BondVpnService.instance == null) {
                    registry.remove(linkId)
                } else {
                    p.state = "lost"
                    p.downMbps = 0.0
                    p.upMbps = 0.0
                    p.pathTransport?.close()
                    p.pathTransport = null
                }
                DiagnosticsCollector.log("WARN", "Orchestrator", "Link lost id=$linkId")
                onTopologyChanged()
            }
        }

        runCatching {
            cm.requestNetwork(req, cb)
            callbacks.add(cb)
        }
    }

    /**
     * Opens a UDP socket pinned strictly to [network] and protected from looping into our TUN (ARCH §7.4).
     */
    fun openBoundUdpTransport(
        vpnService: VpnService,
        network: Network,
        server: InetSocketAddress,
        timeoutMs: Int = 1500,
    ): UdpPathTransport {
        val sock = DatagramSocket()
        check(vpnService.protect(sock)) { "VpnService.protect failed" }
        network.bindSocket(sock)
        sock.soTimeout = timeoutMs
        sock.connect(server)
        return UdpPathTransport(sock)
    }

    fun openBoundTcpFallback(
        vpnService: VpnService,
        network: Network,
        server: InetSocketAddress,
        timeoutMs: Int = 3000,
    ): TcpFallbackPathTransport {
        val sock = Socket()
        check(vpnService.protect(sock)) { "VpnService.protect failed for TCP fallback" }
        network.bindSocket(sock)
        sock.connect(server, timeoutMs)
        sock.tcpNoDelay = true
        return TcpFallbackPathTransport(sock)
    }

    fun openCaptivePortal(linkId: String) {
        val net = registry.get(linkId)?.network ?: return
        runCatching { cm.reportNetworkConnectivity(net, false) }
    }

    fun stop() {
        started = false
        callbacks.forEach { cb -> runCatching { cm.unregisterNetworkCallback(cb) } }
        callbacks.clear()
    }
}

/**
 * Process-wide holder for [LinkRegistry] & [NetworkOrchestrator] so Flutter UI sees live
 * Android connections even before [BondVpnService] is started (e.g. during OB-07 & idle).
 */
object SharedNetworkRuntime {
    val registry = LinkRegistry()
    val speedTestEngine = SpeedTestEngine(registry)

    @Volatile
    private var orchestrator: NetworkOrchestrator? = null

    @Volatile
    private var usageStoreInstance: com.netfuse.netfuse.session.DailyUsageStore? = null

    @Volatile
    private var liveMonitorInstance: LiveTrafficMonitor? = null

    @Volatile
    private var policiesHydrated = false

    private val runtimeScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    @Volatile
    var remoteTunnelRatesProvider: (() -> Map<String, Pair<Double, Double>>?)? = null

    @Volatile
    var boostRatesProvider: (() -> Map<String, Pair<Double, Double>>?)? = null

    private val listeners = java.util.concurrent.CopyOnWriteArrayList<() -> Unit>()
    private val liveMetricsListeners = java.util.concurrent.CopyOnWriteArrayList<() -> Unit>()
    private val blockedListeners = java.util.concurrent.CopyOnWriteArrayList<(String) -> Unit>()

    fun notifyTopologyUpdated() {
        listeners.forEach { it() }
    }

    fun addTopologyListener(l: () -> Unit) {
        if (!listeners.contains(l)) listeners.add(l)
    }

    fun removeTopologyListener(l: () -> Unit) {
        listeners.remove(l)
    }

    fun addLiveMetricsListener(l: () -> Unit) {
        if (!liveMetricsListeners.contains(l)) liveMetricsListeners.add(l)
    }

    fun removeLiveMetricsListener(l: () -> Unit) {
        liveMetricsListeners.remove(l)
    }

    fun addBlockedListener(l: (String) -> Unit) {
        if (!blockedListeners.contains(l)) blockedListeners.add(l)
    }

    fun usageStore(context: Context): com.netfuse.netfuse.session.DailyUsageStore {
        usageStoreInstance?.let { return it }
        return synchronized(this) {
            usageStoreInstance?.let { return it }
            com.netfuse.netfuse.session.DailyUsageStore(context.applicationContext)
                .also { usageStoreInstance = it }
        }
    }

    fun todayStoredBytes(transport: LinkTransport): Long =
        usageStoreInstance?.todayBytesFor(transport) ?: 0L

    suspend fun flushUsageNow() {
        liveMonitorInstance?.flushNow()
    }

    fun ensureStarted(context: Context): NetworkOrchestrator {
        val appCtx = context.applicationContext
        val store = usageStore(appCtx)
        if (!policiesHydrated) {
            synchronized(this) {
                if (!policiesHydrated) {
                    policiesHydrated = true
                    runCatching {
                        val saved = kotlinx.coroutines.runBlocking(Dispatchers.IO) {
                            com.netfuse.netfuse.session.DesiredStateStore(appCtx).read()
                        }
                        registry.hydratePolicies(saved.linkRoles, saved.linkBudgetsMb)
                    }
                }
            }
        }
        val orch = orchestrator ?: synchronized(this) {
            orchestrator ?: NetworkOrchestrator(
                context = appCtx,
                registry = registry,
                onTopologyChanged = { listeners.forEach { it() } },
                onLinkBlocked = { id -> blockedListeners.forEach { it(id) } },
            ).also { orchestrator = it }
        }
        orch.start()
        val monitor = liveMonitorInstance ?: synchronized(this) {
            liveMonitorInstance ?: LiveTrafficMonitor(
                registry = registry,
                usageStore = store,
                defaultNonCellularTransport = { orch.defaultNonCellularTransport() },
                isUiVisible = { com.netfuse.netfuse.vpn.BondVpnService.uiVisible.get() },
                isSpeedTestRunning = { speedTestEngine.isRunning() },
                remoteTunnelRatesProvider = {
                    remoteTunnelRatesProvider?.invoke() ?: boostRatesProvider?.invoke()
                },
                onUpdated = { liveMetricsListeners.forEach { it() } },
            ).also { liveMonitorInstance = it }
        }
        monitor.start()
        return orch
    }
}
