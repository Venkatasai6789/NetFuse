package com.netfuse.netfuse.vpn

import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.util.Base64
import android.util.Log
import androidx.core.app.ServiceCompat
import com.netfuse.netfuse.BuildConfig
import com.netfuse.netfuse.bridge.ErrorEvent
import com.netfuse.netfuse.bridge.LinkRole
import com.netfuse.netfuse.bridge.SelfTestStepEvent
import com.netfuse.netfuse.bridge.SessionSummaryDto
import com.netfuse.netfuse.bridge.TunnelPhase
import com.netfuse.netfuse.bridge.TunnelSnapshot
import com.netfuse.netfuse.errors.CrashMarkerStore
import com.netfuse.netfuse.errors.ErrorMapper
import com.netfuse.netfuse.errors.TunnelError
import com.netfuse.netfuse.net.BondServerProber
import com.netfuse.netfuse.net.DiagnosticsCollector
import com.netfuse.netfuse.net.LinkRegistry
import com.netfuse.netfuse.net.NetworkOrchestrator
import com.netfuse.netfuse.net.ServerCatalog
import com.netfuse.netfuse.net.SharedNetworkRuntime
import com.netfuse.netfuse.net.SpeedTestEngine
import com.netfuse.netfuse.sched.SmartModeController
import com.netfuse.netfuse.session.DesiredStateStore
import com.netfuse.netfuse.session.SecretVault
import com.netfuse.netfuse.tunnel.ProtocolCodec
import com.netfuse.netfuse.tunnel.TunnelEngine
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.cancel
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.InetSocketAddress
import java.net.Socket
import java.net.URI
import java.net.URL
import java.util.ArrayDeque
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max

/**
 * Foreground Android VpnService owning the NetFuse tunnel lifecycle (ARCH §4.3 & §7.3, Prompt 15–19).
 * Survives Flutter UI process death, persists desired state in DataStore, exposes live snapshots & typed error codes.
 */
class BondVpnService : VpnService() {
    private val serviceScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private lateinit var desiredStateStore: DesiredStateStore
    private lateinit var secretVault: SecretVault
    private lateinit var crashMarkerStore: CrashMarkerStore
    private lateinit var orchestrator: NetworkOrchestrator
    private lateinit var engine: TunnelEngine
    private val registry: LinkRegistry = SharedNetworkRuntime.registry
    private val smartMode = SmartModeController()
    private val stateMachine = TunnelStateMachine(
        isDebug = BuildConfig.DEBUG,
        logger = { msg -> Log.w("NetFuse", msg) },
        publish = { broadcastSnapshot() },
    )

    private var probeJob: Job? = null
    private var localTunFd: ParcelFileDescriptor? = null
    private val speedTest: SpeedTestEngine = SharedNetworkRuntime.speedTestEngine
    private var notifTickCounter: Int = 0

    @Volatile
    private var isRemoteBonddConnected: Boolean = false

    @Volatile
    private var connectedBonddHost: String? = null

    @Volatile
    private var activeControlBaseUrl: String? = null

    @Volatile
    private var activeControlSessionId: String? = null

    @Volatile
    private var activeServerId: String = "auto"

    @Volatile
    private var activeServerName: String = "Automatic"

    @Volatile
    private var activeServerRttMs: Long = 0L

    @Volatile
    private var activeError: ErrorEvent? = null

    @Volatile
    private var strategy: String = "direct"

    @Volatile
    private var strategyReason: String? = null

    @Volatile
    private var sessionStartedAtMs: Long? = null

    @Volatile
    private var peakDownMbps: Double = 0.0

    @Volatile
    private var lastSessionSummary: SessionSummaryDto? = null

    private var sessionDownSum = 0.0
    private var sessionUpSum = 0.0
    private var sessionSampleCount = 0

    @Volatile
    private var tunnelEstablished: Boolean = false

    private val topologyListener: () -> Unit = { handleTopologyChange() }
    private val liveMetricsListener: () -> Unit = { handleLiveMetricsTick() }

    companion object {
        const val ACTION_CONNECT = "com.netfuse.netfuse.ACTION_CONNECT"
        const val EXTRA_SERVER_ID = "server_id"

        val isAlive = AtomicBoolean(false)
        val uiVisible = AtomicBoolean(true)

        @Volatile
        var instance: BondVpnService? = null
            private set

        val snapshotListeners = CopyOnWriteArrayList<(TunnelSnapshot) -> Unit>()
        val errorListeners = CopyOnWriteArrayList<(ErrorEvent) -> Unit>()
        val selfTestListeners = CopyOnWriteArrayList<(SelfTestStepEvent) -> Unit>()

        private val uint64FieldRegex = Regex(""""sessionIdUint64"\s*:\s*"?(\d+)"?""")

        /**
         * Parses Go's unsigned 64-bit `sessionIdUint64` JSON field without precision loss or
         * clamping when the value exceeds signed `Long.MAX_VALUE` (`9223372036854775807`).
         */
        fun parseUnsignedSessionId(rawJson: String, json: JSONObject): Long {
            val match = uint64FieldRegex.find(rawJson)?.groupValues?.getOrNull(1)
            if (!match.isNullOrEmpty()) {
                val parsed = runCatching { java.lang.Long.parseUnsignedLong(match) }.getOrNull()
                if (parsed != null && parsed != 0L) return parsed
            }
            return json.optLong("sessionIdUint64", 0L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
        isAlive.set(true)
        desiredStateStore = DesiredStateStore(applicationContext)
        secretVault = SecretVault(applicationContext)
        crashMarkerStore = CrashMarkerStore(applicationContext)

        // Global uncaught-exception safety net writing redacted crash marker (ARCH §12.6)
        val prevHandler = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            crashMarkerStore.write(throwable)
            DiagnosticsCollector.log("ERROR", "Crash", "Uncaught in ${thread.name}: ${throwable.javaClass.simpleName}")
            prevHandler?.uncaughtException(thread, throwable)
        }

        SharedNetworkRuntime.addTopologyListener(topologyListener)
        SharedNetworkRuntime.addLiveMetricsListener(liveMetricsListener)
        SharedNetworkRuntime.addBlockedListener { linkId -> emitTunnelError(TunnelError.LinkNoInternet(linkId)) }
        orchestrator = SharedNetworkRuntime.ensureStarted(applicationContext)

        engine = TunnelEngine(
            vpnService = this,
            registry = registry,
            orchestrator = orchestrator,
            onError = { err -> handleEngineError(err) },
            onPathHealthChanged = { handleTopologyChange() },
        )

        logEvent("service_created")
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            NotificationBuilder.ACTION_DISCONNECT -> {
                disconnectInternal()
                return START_NOT_STICKY
            }
            ACTION_CONNECT -> {
                val srv = intent.getStringExtra(EXTRA_SERVER_ID) ?: "auto"
                connectInternal(srv)
            }
            else -> {
                serviceScope.launch {
                    val saved = desiredStateStore.read()
                    if (saved.desiredConnected) {
                        connectInternal(saved.selectedServerId)
                    }
                }
            }
        }
        return START_STICKY
    }

    fun connectInternal(serverId: String) {
        activeServerId = serverId
        activeError = null
        peakDownMbps = 0.0
        sessionDownSum = 0.0
        sessionUpSum = 0.0
        sessionSampleCount = 0

        val fgNotif = NotificationBuilder.buildForeground(
            this,
            "NetFuse · Connecting",
            "Discovering available connections…",
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceCompat.startForeground(
                this,
                NotificationBuilder.NOTIF_ID_FOREGROUND,
                fgNotif,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NotificationBuilder.NOTIF_ID_FOREGROUND, fgNotif)
        }

        serviceScope.launch {
            desiredStateStore.setDesiredConnected(true)
            desiredStateStore.setSelectedServer(serverId)
            val saved = desiredStateStore.read()
            saved.linkRoles.forEach { (id, role) -> registry.setRole(id, role) }
            saved.linkBudgetsMb.forEach { (id, mb) -> registry.setBudgetMb(id, mb) }

            if (VpnService.prepare(this@BondVpnService) != null) {
                desiredStateStore.setDesiredConnected(false)
                stateMachine.move(TunnelPhase.PREPARING)
                stateMachine.move(TunnelPhase.FAILED)
                emitTunnelError(TunnelError.VpnPermissionDenied)
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return@launch
            }
            tunnelEstablished = false
            if (stateMachine.phase == TunnelPhase.BONDED ||
                stateMachine.phase == TunnelPhase.SINGLE_PATH ||
                stateMachine.phase == TunnelPhase.DEGRADED
            ) {
                // Re-anchor cleanly for server region switch.
                engine.stop()
                runCatching { localTunFd?.close() }
                localTunFd = null
                stateMachine.move(TunnelPhase.RECONNECTING)
            } else {
                stateMachine.move(TunnelPhase.PREPARING)
                delay(180)
                stateMachine.move(TunnelPhase.DISCOVERING_LINKS)
            }

            orchestrator.scanCurrentNetworks()
            delay(250)

            val usable = registry.all().filter { it.state == "ready" && it.role != LinkRole.DISABLED && it.isBudgetOk() }
            if (usable.isEmpty()) {
                desiredStateStore.setDesiredConnected(false)
                stateMachine.move(TunnelPhase.FAILED)
                emitTunnelError(TunnelError.NoUsableLinks)
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return@launch
            }
            stateMachine.move(TunnelPhase.HANDSHAKING)
            sessionStartedAtMs = System.currentTimeMillis()

            val customTarget = BondServerProber.parseTarget(saved.customBondServer)
            val effectiveTarget = customTarget ?: if (isTcpPortReachable("127.0.0.1", 8080, timeoutMs = 250)) {
                BondServerProber.parseTarget("127.0.0.1:8080")
            } else {
                null
            }

            val primaryNet = usable.firstOrNull { it.role == LinkRole.AGGREGATE }?.network ?: usable.first().network
            val measuredRegion = ServerCatalog.probeSingle(serverId, primaryNet)
            activeServerId = measuredRegion.id
            activeServerName = effectiveTarget?.host ?: measuredRegion.name
            activeServerRttMs = measuredRegion.rttMs.toLong()
            logEvent("server_probed id=${measuredRegion.id} name=$activeServerName rtt=${measuredRegion.rttMs}ms reachable=${measuredRegion.reachable}")

            if (effectiveTarget == null && !measuredRegion.reachable) {
                desiredStateStore.setDesiredConnected(false)
                stateMachine.move(TunnelPhase.FAILED)
                emitTunnelError(TunnelError.ServerUnreachable(exhausted = true))
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return@launch
            }

            if (effectiveTarget != null) {
                val isPrivateHost = BondServerProber.isPrivateIpv4(effectiveTarget.host)
                val orderedNetworks = usable
                    .sortedBy { p ->
                        when {
                            isPrivateHost && p.transport == com.netfuse.netfuse.bridge.LinkTransport.ETHERNET -> 0
                            isPrivateHost && p.transport == com.netfuse.netfuse.bridge.LinkTransport.WIFI -> 1
                            p.role == LinkRole.AGGREGATE -> 2
                            else -> 3
                        }
                    }
                    .mapNotNull { it.network }
                val negotiated = negotiateControlSession(
                    target = effectiveTarget,
                    serverId = measuredRegion.id,
                    networks = orderedNetworks,
                )
                if (negotiated == null) {
                    desiredStateStore.setDesiredConnected(false)
                    stateMachine.move(TunnelPhase.FAILED)
                    emitTunnelError(TunnelError.ServerUnreachable(exhausted = true))
                    stopForeground(STOP_FOREGROUND_REMOVE)
                    stopSelf()
                    return@launch
                }
                activeControlBaseUrl = negotiated.baseUrl
                activeControlSessionId = negotiated.sessionId
                runCatching {
                    engine.start(
                        sessionId = negotiated.sessionIdUint64,
                        innerIp = negotiated.innerIp,
                        tunnelDns = negotiated.dns,
                        innerMtu = negotiated.mtu,
                        serverEndpoint = negotiated.udpEndpoint,
                        tcpFallbackEndpoint = negotiated.tcpEndpoint,
                        keys = negotiated.keys,
                    )
                }.onFailure { err ->
                    DiagnosticsCollector.log(
                        "ERROR",
                        "BondVpnService",
                        "engine.start failed: ${err.javaClass.simpleName}",
                    )
                    releaseControlSession()
                    handleEngineError(ErrorMapper.from(err))
                    return@launch
                }

                // Wait for at least one real authenticated TYPE_PROBE_ACK from bondd (up to 3.5 s)
                // so we never blackhole external apps on a blocked UDP+TCP port.
                var verified = false
                for (attempt in 0 until 35) {
                    if (engine.hasAnyVerifiedPath()) {
                        verified = true
                        break
                    }
                    delay(100)
                }
                if (!verified) {
                    engine.stop()
                    releaseControlSession()
                    orchestrator.scanCurrentNetworks()
                    desiredStateStore.setDesiredConnected(false)
                    stateMachine.move(TunnelPhase.FAILED)
                    emitTunnelError(TunnelError.ServerUnreachable(exhausted = true))
                    stopForeground(STOP_FOREGROUND_REMOVE)
                    stopSelf()
                    return@launch
                }

                // Allow a brief 400 ms window for secondary links to return their first PROBE_ACK too.
                delay(400)
                val verifiedRtt = registry.all()
                    .filter { engine.verifiedPathIds().contains(it.id) && it.rttMs > 0 }
                    .minOfOrNull { it.rttMs.toLong() }
                if (verifiedRtt != null) {
                    activeServerRttMs = verifiedRtt
                }
                isRemoteBonddConnected = true
                connectedBonddHost = "${negotiated.udpEndpoint.hostString}:${negotiated.udpEndpoint.port}"
                SharedNetworkRuntime.remoteTunnelRatesProvider = { engine.samplePathRates() }
                logEvent("mode=bondd_tunnel endpoint=$connectedBonddHost tcp=${negotiated.tcpEndpoint.port} verifiedPaths=${engine.verifiedPathIds().joinToString(",")}")
            } else {
                // On-device multi-link VPN orchestration mode:
                // Keeps Wi-Fi + Cellular radios simultaneously active via ConnectivityManager
                // without blackholing 0.0.0.0/0 into a missing VPS bondd endpoint.
                isRemoteBonddConnected = false
                connectedBonddHost = null
                SharedNetworkRuntime.remoteTunnelRatesProvider = null
                activeControlBaseUrl = null
                activeControlSessionId = null
                val established = establishLocalOrchestratedVpn(measuredRegion.name)
                if (!established) {
                    desiredStateStore.setDesiredConnected(false)
                    stateMachine.move(TunnelPhase.FAILED)
                    emitTunnelError(TunnelError.VpnPermissionDenied)
                    stopForeground(STOP_FOREGROUND_REMOVE)
                    stopSelf()
                    return@launch
                }
                logEvent("mode=local_orchestrated server=${measuredRegion.name}")
            }

            tunnelEstablished = true
            updatePhaseFromTopology()
            startLiveTelemetryLoop(measuredRegion.probeHost)
            updateForegroundNotification()
        }
    }

    private data class NegotiatedSession(
        val baseUrl: String,
        val sessionId: String,
        val sessionIdUint64: Long,
        val innerIp: String,
        val dns: String,
        val mtu: Int,
        val udpEndpoint: InetSocketAddress,
        val tcpEndpoint: InetSocketAddress,
        val keys: ProtocolCodec.SessionKeys,
    )

    private fun parseHostPort(raw: String, defaultPort: Int = 51820, fallbackHost: String? = null): InetSocketAddress? {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return null
        val parsedHost: String
        val parsedPort: Int?
        if (trimmed.startsWith("[")) {
            val closeBracket = trimmed.indexOf(']')
            if (closeBracket <= 1) return null
            parsedHost = trimmed.substring(1, closeBracket).trim()
            val remainder = trimmed.substring(closeBracket + 1).trim()
            parsedPort = if (remainder.startsWith(":")) {
                remainder.substring(1).toIntOrNull()?.coerceIn(1, 65535)
            } else {
                null
            }
        } else {
            val firstColon = trimmed.indexOf(':')
            val lastColon = trimmed.lastIndexOf(':')
            if (firstColon != -1 && firstColon == lastColon) {
                parsedHost = trimmed.substring(0, lastColon).trim()
                parsedPort = trimmed.substring(lastColon + 1).toIntOrNull()?.coerceIn(1, 65535)
            } else {
                parsedHost = trimmed
                parsedPort = null
            }
        }
        val host = if (
            fallbackHost != null &&
            (parsedHost.isEmpty() || parsedHost == "127.0.0.1" || parsedHost == "api.netfuse.example")
        ) {
            fallbackHost
        } else {
            parsedHost
        }
        if (host.isEmpty()) return null
        val port = parsedPort ?: defaultPort
        return InetSocketAddress(host, port)
    }

    private fun openBoundHttp(urlStr: String, method: String, bearer: String?, bodyJson: String?, network: android.net.Network?): Pair<Int, String?> {
        val url = URL(urlStr)
        val conn = (runCatching { network?.openConnection(url) }.getOrNull() ?: url.openConnection()) as HttpURLConnection
        conn.requestMethod = method
        conn.connectTimeout = 2500
        conn.readTimeout = 3500
        conn.setRequestProperty("Accept", "application/json")
        if (!bearer.isNullOrEmpty()) {
            conn.setRequestProperty("Authorization", "Bearer $bearer")
        }
        if (bodyJson != null) {
            conn.doOutput = true
            conn.setRequestProperty("Content-Type", "application/json")
            conn.outputStream.use { it.write(bodyJson.toByteArray(Charsets.UTF_8)) }
        }
        return try {
            val code = conn.responseCode
            val stream = if (code in 200..299) conn.inputStream else conn.errorStream
            val text = stream?.bufferedReader()?.use { it.readText() }
            code to text
        } finally {
            conn.disconnect()
        }
    }

    private fun ensureAccessToken(baseUrl: String, network: android.net.Network?, forceRegister: Boolean = false): String? {
        if (!forceRegister) {
            secretVault.currentAccessToken()?.let { return it }
            secretVault.loadRefreshToken()?.let { refresh ->
                val body = JSONObject().put("refreshToken", refresh).toString()
                val (code, text) = runCatching {
                    openBoundHttp("$baseUrl/v1/auth/refresh", "POST", null, body, network)
                }.getOrDefault(0 to null)
                if (code in 200..299 && text != null) {
                    val json = runCatching { JSONObject(text) }.getOrNull()
                    val access = json?.optString("accessToken").orEmpty()
                    val nextRefresh = json?.optString("refreshToken").orEmpty()
                    if (access.isNotEmpty()) {
                        secretVault.cacheShortLivedAccessToken(access, json?.optLong("expiresInSec", 900L) ?: 900L)
                        if (nextRefresh.isNotEmpty()) secretVault.storeRefreshToken(nextRefresh)
                        return access
                    }
                }
            }
        }
        val regBody = JSONObject()
            .put("platform", "android")
            .put("appVersion", "1.0.0")
            .toString()
        val (code, text) = runCatching {
            openBoundHttp("$baseUrl/v1/devices", "POST", null, regBody, network)
        }.getOrDefault(0 to null)
        if (code !in 200..299 || text == null) return null
        val json = runCatching { JSONObject(text) }.getOrNull() ?: return null
        val access = json.optString("accessToken")
        val refresh = json.optString("refreshToken")
        if (access.isEmpty()) return null
        secretVault.cacheShortLivedAccessToken(access, json.optLong("expiresInSec", 900L))
        if (refresh.isNotEmpty()) secretVault.storeRefreshToken(refresh)
        return access
    }

    private fun negotiateControlSession(
        target: BondServerProber.ControlTarget,
        serverId: String,
        networks: List<android.net.Network>,
    ): NegotiatedSession? {
        val netCandidates: List<android.net.Network?> = if (networks.isNotEmpty()) networks + null else listOf(null)
        for (network in netCandidates) {
            for (baseUrl in target.apiCandidates) {
                val (healthCode, healthBody) = runCatching {
                    openBoundHttp("$baseUrl/healthz", "GET", null, null, network)
                }.getOrDefault(0 to null)
                if (healthCode !in 200..299 || healthBody == null) continue
                val healthJson = runCatching { JSONObject(healthBody) }.getOrNull() ?: continue
                if (healthJson.optString("status") != "ok") continue

                val clientKp = ProtocolCodec.generateX25519KeyPair()
                val reqBody = JSONObject()
                    .put("serverId", serverId)
                    .put("clientPublicKey", Base64.encodeToString(clientKp.publicKey, Base64.NO_WRAP))
                    .toString()

                var token = ensureAccessToken(baseUrl, network, forceRegister = false) ?: continue
                var (sessCode, sessText) = runCatching {
                    openBoundHttp("$baseUrl/v1/sessions", "POST", token, reqBody, network)
                }.getOrDefault(0 to null)
                if (sessCode == 401 || sessCode == 403) {
                    token = ensureAccessToken(baseUrl, network, forceRegister = true) ?: continue
                    val retry = runCatching {
                        openBoundHttp("$baseUrl/v1/sessions", "POST", token, reqBody, network)
                    }.getOrDefault(0 to null)
                    sessCode = retry.first
                    sessText = retry.second
                }
                if (sessCode !in 200..299 || sessText == null) continue

                val json = runCatching { JSONObject(sessText) }.getOrNull() ?: continue
                val sid = json.optString("sessionId")
                val sidNum = parseUnsignedSessionId(sessText, json)
                val srvPubB64 = json.optString("serverPublicKey")
                val innerIp = json.optString("innerIp", "10.8.0.2")
                val dns = json.optString("dns", "10.8.0.1")
                val mtu = json.optInt("mtu", 1280).coerceIn(1200, 1420)
                if (sid.isEmpty() || sidNum == 0L || srvPubB64.isEmpty()) continue
                val srvPub = runCatching { Base64.decode(srvPubB64, Base64.DEFAULT) }.getOrNull() ?: continue
                if (srvPub.size != 32) continue

                val udpEp = parseHostPort(
                    json.optString("udpEndpoint"),
                    defaultPort = target.udpPort,
                    fallbackHost = target.host,
                ) ?: InetSocketAddress(target.host, target.udpPort)
                val tcpEp = parseHostPort(
                    json.optString("tcpEndpoint"),
                    defaultPort = target.tcpPort,
                    fallbackHost = target.host,
                ) ?: InetSocketAddress(target.host, target.tcpPort)

                val keys = ProtocolCodec.deriveSessionKeys(
                    clientPrivateKey = clientKp.privateKey,
                    clientPublicKey = clientKp.publicKey,
                    serverPublicKey = srvPub,
                )
                return NegotiatedSession(
                    baseUrl = baseUrl,
                    sessionId = sid,
                    sessionIdUint64 = sidNum,
                    innerIp = innerIp,
                    dns = dns,
                    mtu = mtu,
                    udpEndpoint = udpEp,
                    tcpEndpoint = tcpEp,
                    keys = keys,
                )
            }
        }
        return null
    }

    private fun releaseControlSession() {
        val baseUrl = activeControlBaseUrl
        val sid = activeControlSessionId
        activeControlBaseUrl = null
        activeControlSessionId = null
        if (baseUrl != null && sid != null) {
            val token = secretVault.currentAccessToken()
            serviceScope.launch(Dispatchers.IO) {
                runCatching { openBoundHttp("$baseUrl/v1/sessions/$sid", "DELETE", token, null, null) }
            }
        }
    }

    private fun isTcpPortReachable(host: String, port: Int, timeoutMs: Int): Boolean {
        return runCatching {
            Socket().use { s ->
                protect(s)
                s.connect(InetSocketAddress(host, port), timeoutMs)
                true
            }
        }.getOrDefault(false)
    }

    private fun establishLocalOrchestratedVpn(serverName: String): Boolean {
        runCatching { localTunFd?.close() }
        localTunFd = null
        val builder = Builder()
            .setSession("NetFuse · $serverName")
            .addAddress("10.8.0.2", 32)
            .addRoute("10.8.0.0", 24)
            .setMtu(1280)
        runCatching { builder.addDisallowedApplication(packageName) }
        val fd = builder.establish() ?: return false
        localTunFd = fd
        runCatching { setUnderlyingNetworks(registry.activeNetworks()) }
        return true
    }

    private fun handleLiveMetricsTick() {
        val cur = stateMachine.phase
        if (cur != TunnelPhase.BONDED &&
            cur != TunnelPhase.SINGLE_PATH &&
            cur != TunnelPhase.DEGRADED
        ) {
            return
        }
        if (speedTest.isRunning()) return

        val snap = currentSnapshot()
        if (snap.bondedDownMbps > peakDownMbps) {
            peakDownMbps = snap.bondedDownMbps
        }
        sessionDownSum += snap.bondedDownMbps
        sessionUpSum += snap.bondedUpMbps
        sessionSampleCount++

        if (notifTickCounter++ % 8 == 0) {
            updateForegroundNotification()
        }
        broadcastSnapshot()
    }

    private fun startLiveTelemetryLoop(serverProbeHost: String) {
        probeJob?.cancel()

        // When connected to a live remote bondd server, TunnelEngine's authenticated 300 ms
        // TYPE_PROBE/TYPE_PROBE_ACK loop is the sole authoritative source for RTT, loss %, and path health.
        if (isRemoteBonddConnected) {
            probeJob = serviceScope.launch {
                while (isActive && stateMachine.phase != TunnelPhase.IDLE && stateMachine.phase != TunnelPhase.DISCONNECTING) {
                    val verifiedIds = engine.verifiedPathIds()
                    val bestRtt = registry.all()
                        .filter { verifiedIds.contains(it.id) && it.rttMs > 0 }
                        .minOfOrNull { it.rttMs.toLong() }
                    if (bestRtt != null) {
                        activeServerRttMs = bestRtt
                    }
                    broadcastSnapshot()
                    delay(1_000L)
                }
            }
            return
        }

        // Independent parallel TCP RTT & rolling-window packet-loss probe loop (every 1.5 s)
        // for local multi-link orchestrated mode.
        probeJob = serviceScope.launch {
            var cycle = 0
            val lossWindows = ConcurrentHashMap<String, ArrayDeque<Boolean>>()
            while (isActive && stateMachine.phase != TunnelPhase.IDLE && stateMachine.phase != TunnelPhase.DISCONNECTING) {
                val readyPaths = registry.all().filter { it.state == "ready" && it.role != LinkRole.DISABLED }
                val targetHost = if (cycle % 2 == 0) serverProbeHost else "1.1.1.1"
                coroutineScope {
                    readyPaths.map { path ->
                        async(Dispatchers.IO) {
                            val rtt = ServerCatalog.measureTcpRttMs(targetHost, 443, path.network, timeoutMs = 1100)
                            path.totalProbes++
                            val q = lossWindows.computeIfAbsent(path.id) { ArrayDeque() }
                            synchronized(q) {
                                if (rtt != null) {
                                    path.missedProbes = 0
                                    path.rttMs = if (path.rttMs == 0) rtt else ((path.rttMs * 5 + rtt * 5) / 10)
                                    if (targetHost == serverProbeHost) {
                                        activeServerRttMs = rtt.toLong()
                                    }
                                    q.addLast(true)
                                } else {
                                    path.failedProbes++
                                    path.missedProbes++
                                    q.addLast(false)
                                }
                                while (q.size > 20) q.removeFirst()
                                val failures = q.count { !it }
                                path.lossPercent = ((failures.toDouble() / q.size.toDouble()) * 100.0)
                                    .coerceIn(0.0, 100.0)
                            }
                        }
                    }.awaitAll()
                }
                cycle++
                broadcastSnapshot()
                delay(1_500L)
            }
        }
    }

    fun startLiveSpeedTest(
        downloadMs: Long = 5_500L,
        uploadMs: Long = 4_000L,
    ): Boolean {
        val allReady = registry.all().filter { it.state == "ready" && it.role != LinkRole.DISABLED && it.isBudgetOk() }
        val aggReady = allReady.filter { it.role == LinkRole.AGGREGATE }
        val targets = if (aggReady.isNotEmpty()) aggReady else allReady
        if (targets.isEmpty()) {
            emitTunnelError(TunnelError.NoUsableLinks)
            return false
        }
        logEvent("speed_test_start targets=${targets.joinToString(",") { it.id }}")
        speedTest.start(
            targets = targets,
            protectSocket = { sock -> protect(sock) },
            downloadMs = downloadMs,
            uploadMs = uploadMs,
            onTick = { tick ->
                for (path in registry.all()) {
                    if (tick.perLinkDownMbps.containsKey(path.id)) {
                        path.downMbps = tick.perLinkDownMbps[path.id] ?: 0.0
                        path.upMbps = tick.perLinkUpMbps[path.id] ?: 0.0
                    } else if (path.role != LinkRole.AGGREGATE) {
                        path.downMbps = 0.0
                        path.upMbps = 0.0
                    }
                }
                if (tick.totalDownMbps > peakDownMbps) {
                    peakDownMbps = tick.totalDownMbps
                }
                val phaseLabel = if (tick.phase == SpeedTestEngine.Phase.DOWNLOAD) "Downloading" else "Uploading"
                strategyReason = "Measuring live speed · $phaseLabel across ${targets.size} ${if (targets.size == 1) "connection" else "connections"}…"
                broadcastSnapshot()
            },
            onFinished = { dl, ul, hadTraffic ->
                runCatching { setUnderlyingNetworks(registry.activeNetworks()) }
                val totalDl = dl.values.sum()
                val totalUl = ul.values.sum()
                if (totalDl > peakDownMbps) peakDownMbps = totalDl
                if (!hadTraffic) {
                    emitTunnelError(TunnelError.ServerUnreachable(exhausted = false))
                    strategyReason = "Unable to reach speed probe — monitoring passive traffic."
                } else {
                    updatePhaseFromTopology()
                }
                logEvent("speed_test_done dl=${"%.1f".format(totalDl)} ul=${"%.1f".format(totalUl)}")
                broadcastSnapshot()
            },
        )
        return true
    }

    fun stopLiveSpeedTest() {
        speedTest.stop()
        updatePhaseFromTopology()
        broadcastSnapshot()
    }

    private fun updatePhaseFromTopology() {
        val allPaths = registry.all()
        val verifiedIds = if (isRemoteBonddConnected) engine.verifiedPathIds() else emptySet()
        val ready = allPaths.filter {
            it.state == "ready" &&
                it.role != LinkRole.DISABLED &&
                it.isBudgetOk() &&
                (!isRemoteBonddConnected || verifiedIds.contains(it.id))
        }
        val aggReady = ready.filter { it.role == LinkRole.AGGREGATE }
        val backupReady = ready.filter { it.role == LinkRole.BACKUP_ONLY }
        val unreachableOthers = if (isRemoteBonddConnected) {
            allPaths.filter {
                it.role != LinkRole.DISABLED &&
                    it.network != null &&
                    !verifiedIds.contains(it.id)
            }
        } else {
            emptyList()
        }

        when {
            ready.isEmpty() -> {
                strategy = "direct"
                strategyReason = if (isRemoteBonddConnected) {
                    "Exit server ${connectedBonddHost ?: ""} not responding on any active connection."
                } else {
                    "No usable connections available."
                }
                stateMachine.move(TunnelPhase.RECONNECTING)
                emitTunnelError(TunnelError.ServerUnreachable(exhausted = false))
            }
            aggReady.size >= 2 -> {
                strategy = "bonded"
                strategyReason = if (isRemoteBonddConnected) {
                    "Bonded via ${connectedBonddHost ?: "exit server"} · merging ${aggReady.size} connections for all apps."
                } else {
                    "Combining ${aggReady.size} active connections · live real-time telemetry."
                }
                moveToActivePhase(TunnelPhase.BONDED)
            }
            aggReady.size == 1 && backupReady.isNotEmpty() -> {
                strategy = "best-single"
                strategyReason = "${aggReady.first().displayName} active · ${backupReady.first().displayName} standing by as backup."
                moveToActivePhase(TunnelPhase.BONDED)
            }
            aggReady.isEmpty() && backupReady.isNotEmpty() -> {
                strategy = "best-single"
                strategyReason = "Primary connection unavailable. Rerouted to ${backupReady.first().displayName}."
                moveToActivePhase(TunnelPhase.DEGRADED)
            }
            else -> {
                strategy = "best-single"
                strategyReason = if (isRemoteBonddConnected && unreachableOthers.isNotEmpty()) {
                    val skipped = unreachableOthers.joinToString(", ") { it.displayName }
                    "Connected via ${connectedBonddHost ?: "exit server"} on ${ready.first().displayName} · $skipped cannot reach this server."
                } else if (isRemoteBonddConnected) {
                    "Connected via ${connectedBonddHost ?: "exit server"} on ${ready.first().displayName}. Enable a second reachable connection to merge speeds."
                } else {
                    "Connected on ${ready.first().displayName}. Add another link to start bonding."
                }
                moveToActivePhase(TunnelPhase.SINGLE_PATH)
            }
        }
    }

    private fun moveToActivePhase(target: TunnelPhase) {
        if (stateMachine.phase == TunnelPhase.RECONNECTING) {
            stateMachine.move(TunnelPhase.HANDSHAKING)
        }
        if (stateMachine.phase == target) return
        if (stateMachine.canMoveTo(target)) {
            stateMachine.move(target)
        } else if (target == TunnelPhase.DEGRADED && stateMachine.canMoveTo(TunnelPhase.SINGLE_PATH)) {
            stateMachine.move(TunnelPhase.SINGLE_PATH)
        }
    }

    /**
     * Stops the VPN tunnel synchronously when switching to On-Device Boost Mode.
     * Persists desiredConnected = false BEFORE stopSelf() so BootReceiver and Flutter
     * never misclassify an intentional mode switch as SYS-001 (/recovery/killed).
     */
    fun stopForBoostMode() {
        runCatching {
            kotlinx.coroutines.runBlocking {
                SharedNetworkRuntime.flushUsageNow()
                desiredStateStore.setDesiredConnected(false)
            }
        }
        disconnectInternal()
    }

    fun disconnectInternal() {
        tunnelEstablished = false
        speedTest.stop()
        probeJob?.cancel()
        probeJob = null
        isRemoteBonddConnected = false
        connectedBonddHost = null
        SharedNetworkRuntime.remoteTunnelRatesProvider = null
        releaseControlSession()
        val startMs = sessionStartedAtMs
        if (startMs != null) {
            val durSec = ((System.currentTimeMillis() - startMs) / 1000L).coerceAtLeast(1L)
            val perLink: Map<String?, Long?> = registry.all().associate { p ->
                (p.id as String?) to (p.bytesUsedToday.get() as Long?)
            }
            lastSessionSummary = SessionSummaryDto(
                sessionId = "sess-$startMs",
                startedAtMs = startMs,
                durationSec = durSec,
                avgDownMbps = if (sessionSampleCount > 0) sessionDownSum / sessionSampleCount else 0.0,
                avgUpMbps = if (sessionSampleCount > 0) sessionUpSum / sessionSampleCount else 0.0,
                perLinkBytes = perLink,
            )
        }
        serviceScope.launch {
            SharedNetworkRuntime.flushUsageNow()
            desiredStateStore.setDesiredConnected(false)
        }
        stateMachine.move(TunnelPhase.DISCONNECTING)
        engine.stop()
        runCatching { localTunFd?.close() }
        localTunFd = null
        orchestrator.scanCurrentNetworks()
        sessionStartedAtMs = null
        strategy = "direct"
        strategyReason = null
        stateMachine.move(TunnelPhase.IDLE)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
        logEvent("disconnected")
    }

    fun updateLinkRole(linkId: String, role: LinkRole) {
        registry.setRole(linkId, role)
        if (role == LinkRole.DISABLED) {
            registry.get(linkId)?.let {
                it.downMbps = 0.0
                it.upMbps = 0.0
            }
        }
        serviceScope.launch { desiredStateStore.setLinkRole(linkId, role) }
        handleTopologyChange()
    }

    fun updateLinkBudget(linkId: String, mb: Int?) {
        registry.setBudgetMb(linkId, mb)
        serviceScope.launch { desiredStateStore.setLinkBudgetMb(linkId, mb) }
        broadcastSnapshot()
    }

    fun forceBonding(minutes: Int) {
        smartMode.forceBondingFor(minutes)
        broadcastSnapshot()
    }

    fun openCaptivePortal(linkId: String) {
        orchestrator.openCaptivePortal(linkId)
    }

    fun getLastSession(): SessionSummaryDto? = lastSessionSummary

    fun currentSnapshot(): TunnelSnapshot {
        val links = registry.all().map { it.toSnapshot() }
        val active = links.filter { it.state == "ready" && it.role != LinkRole.DISABLED }
        val totalDown = active.sumOf { it.downMbps }
        val totalUp = active.sumOf { it.upMbps }
        val rtts = active.mapNotNull { if (it.rttMs > 0) it.rttMs else null }
        val minRtt = rtts.minOrNull() ?: activeServerRttMs
        val avgLoss = if (active.isEmpty()) 0.0 else active.map { it.lossPercent }.average()
        return TunnelSnapshot(
            phase = stateMachine.phase,
            links = links,
            bondedDownMbps = totalDown,
            bondedUpMbps = totalUp,
            strategy = strategy,
            strategyReason = strategyReason,
            activeError = activeError,
            activeServerId = activeServerId,
            activeServerName = activeServerName,
            activeServerRttMs = activeServerRttMs.takeIf { it > 0 },
            bondedRttMs = minRtt,
            bondedLossPercent = avgLoss,
            peakDownMbps = max(peakDownMbps, totalDown),
            sessionStartedAtMs = sessionStartedAtMs,
            smartModePausedUntilMs = smartMode.pausedUntilMs.takeIf { it > 0 },
            compatibilityMode = links.any { it.compatibilityMode },
        )
    }

    fun diagnosticsLogText(): String = DiagnosticsCollector.nativeLogText()

    private fun handleTopologyChange() {
        if (isRemoteBonddConnected) {
            engine.syncPaths()
        }
        runCatching { setUnderlyingNetworks(registry.activeNetworks()) }
        val cur = stateMachine.phase
        if (cur == TunnelPhase.BONDED ||
            cur == TunnelPhase.DEGRADED ||
            cur == TunnelPhase.SINGLE_PATH ||
            (cur == TunnelPhase.RECONNECTING && tunnelEstablished)
        ) {
            updatePhaseFromTopology()
        }
        updateForegroundNotification()
        broadcastSnapshot()
    }

    private fun handleEngineError(err: TunnelError) {
        emitTunnelError(err)
        if (err is TunnelError.HandshakeRejected) {
            // SEC-001: stop immediately and NEVER auto-retry (ARCH §11.2 #16)
            engine.stop()
            stateMachine.move(TunnelPhase.FAILED)
        }
    }

    private fun emitTunnelError(err: TunnelError) {
        val evt = ErrorEvent(
            code = err.code,
            context = err.context.mapKeys { it.key as String? }.mapValues { it.value as String? },
            timestampMs = System.currentTimeMillis(),
        )
        activeError = evt
        errorListeners.forEach { it(evt) }
        logEvent("error code=${err.code}")
    }

    private fun broadcastSnapshot() {
        val snap = currentSnapshot()
        snapshotListeners.forEach { it(snap) }
    }

    private fun updateForegroundNotification() {
        val snap = currentSnapshot()
        val title = when (snap.phase) {
            TunnelPhase.BONDED -> "NetFuse · Bonded"
            TunnelPhase.DEGRADED -> "NetFuse · Degraded"
            TunnelPhase.SINGLE_PATH -> "NetFuse · One connection"
            TunnelPhase.RECONNECTING -> "NetFuse · Reconnecting"
            else -> "NetFuse"
        }
        val readyCount = snap.links.filterNotNull().count { it.state == "ready" }
        val rttText = if (snap.bondedRttMs > 0) "${snap.bondedRttMs} ms" else "probing"
        val body = "$readyCount ${if (readyCount == 1) "link" else "links"} · ${snap.bondedDownMbps.toInt()} Mbps · $rttText"
        val notif = NotificationBuilder.buildForeground(this, title, body)
        runCatching {
            val nm = getSystemService(NOTIFICATION_SERVICE) as android.app.NotificationManager
            nm.notify(NotificationBuilder.NOTIF_ID_FOREGROUND, notif)
        }
    }

    private fun logEvent(msg: String) {
        DiagnosticsCollector.log("INFO", "BondVpnService", msg)
    }

    override fun onRevoke() {
        // Another VPN started or user revoked VPN consent (ARCH §11.2 #12, VPN-002)
        emitTunnelError(TunnelError.VpnRevoked)
        NotificationBuilder.postAlert(
            this,
            "Tunnel stopped. Another VPN took over.",
            "Only one VPN can run at a time on Android.",
            "Reconnect",
            "netfuse://home?banner=VPN-002",
        )
        disconnectInternal()
        super.onRevoke()
    }

    override fun onDestroy() {
        SharedNetworkRuntime.removeTopologyListener(topologyListener)
        SharedNetworkRuntime.removeLiveMetricsListener(liveMetricsListener)
        SharedNetworkRuntime.remoteTunnelRatesProvider = null
        speedTest.stop()
        probeJob?.cancel()
        isAlive.set(false)
        instance = null
        engine.stop()
        runCatching { localTunFd?.close() }
        localTunFd = null
        serviceScope.cancel()
        super.onDestroy()
    }
}
