package com.netfuse.netfuse

import android.app.Activity
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import com.netfuse.netfuse.boost.BoostPlayerController
import com.netfuse.netfuse.boost.BoostRuntime
import com.netfuse.netfuse.boost.MultiLinkHttpDownloader
import com.netfuse.netfuse.boost.NetworkHttpPool
import com.netfuse.netfuse.boost.SharedModeCoordinator
import com.netfuse.netfuse.boost.TorrentBridgeManager
import com.netfuse.netfuse.bridge.BondHostApi
import com.netfuse.netfuse.bridge.BoostBridge
import com.netfuse.netfuse.bridge.ErrorEvent
import com.netfuse.netfuse.bridge.NetFuseBridge
import com.netfuse.netfuse.bridge.SelfTestStepEvent
import com.netfuse.netfuse.bridge.TunnelSnapshot
import com.netfuse.netfuse.bridge.boost.BoostFlutterApi
import com.netfuse.netfuse.bridge.boost.BoostHostApi
import com.netfuse.netfuse.bridge.boost.BoostPlayerHostApi
import com.netfuse.netfuse.net.DiagnosticsCollector
import com.netfuse.netfuse.net.ServerCatalog
import com.netfuse.netfuse.net.SharedNetworkRuntime
import com.netfuse.netfuse.vpn.BondVpnService
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

class MainActivity : FlutterActivity() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val vpnReqCode = 7001
    private val torrentPickReqCode = 7002
    private var pendingTorrentPickResult: MethodChannel.Result? = null
    private var errorSink: EventChannel.EventSink? = null
    private var boostFlutterApi: BoostFlutterApi? = null
    private var playerController: BoostPlayerController? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val httpPool = NetworkHttpPool()
        if (BoostRuntime.httpRunner == null) {
            BoostRuntime.httpRunner = MultiLinkHttpDownloader(applicationContext, httpPool)
        }
        if (BoostRuntime.torrentRunner == null) {
            BoostRuntime.torrentRunner = TorrentBridgeManager(applicationContext)
        }

        val bridge = NetFuseBridge(
            context = applicationContext,
            activityProvider = { this },
            onRequestVpnConsent = { intent -> startActivityForResult(intent, vpnReqCode) },
        )
        BondHostApi.setUp(flutterEngine.dartExecutor.binaryMessenger, bridge)

        val boostBridge = BoostBridge(applicationContext)
        BoostHostApi.setUp(flutterEngine.dartExecutor.binaryMessenger, boostBridge)

        val playerCtrl = BoostPlayerController(
            context = applicationContext,
            activityProvider = { this },
            httpPool = httpPool,
        )
        playerController = playerCtrl
        BoostPlayerHostApi.setUp(flutterEngine.dartExecutor.binaryMessenger, playerCtrl)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "netfuse/boost_player",
            playerCtrl.createPlatformViewFactory(),
        )

        val flutterApi = BoostFlutterApi(flutterEngine.dartExecutor.binaryMessenger)
        boostFlutterApi = flutterApi
        val mainScope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
        BoostRuntime.jobListeners.add { job ->
            mainScope.launch { runCatching { flutterApi.onJobUpdated(job) } }
        }
        SharedModeCoordinator.modeListeners.add { mode ->
            mainScope.launch { runCatching { flutterApi.onModeChanged(mode.toPigeon()) } }
        }
        playerCtrl.stateListeners.add { st ->
            mainScope.launch { runCatching { flutterApi.onPlayerStateChanged(st) } }
        }

        handleShareIntent(intent)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.netfuse.netfuse/platform_diagnostics")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "collectDeviceDiagnostics" -> {
                        ioScope.launch {
                            val bundle = DiagnosticsCollector.collectBundle(applicationContext)
                            mainHandler.post { result.success(bundle) }
                        }
                    }
                    "probeServers" -> {
                        ioScope.launch {
                            val primaryNet = SharedNetworkRuntime.registry.activeNetworks().firstOrNull()
                            val list = ServerCatalog.probeAll(primaryNet).map { r ->
                                mapOf(
                                    "id" to r.id,
                                    "name" to r.name,
                                    "country" to r.country,
                                    "rttMs" to r.rttMs,
                                    "loadPercent" to r.loadPercent,
                                    "status" to r.status,
                                    "probeHost" to r.probeHost,
                                    "reachable" to r.reachable,
                                    "isAuto" to r.isAuto,
                                )
                            }
                            mainHandler.post { result.success(list) }
                        }
                    }
                    "discoverLinksNow" -> {
                        ioScope.launch {
                            val orch = SharedNetworkRuntime.ensureStarted(applicationContext)
                            orch.scanCurrentNetworks()
                            orch.probeAllReadyLinksAsync()
                            val snap = bridge.currentSnapshot()
                            mainHandler.post { result.success(snapshotToMap(snap)) }
                        }
                    }
                    "openBatterySettings" -> {
                        val (opened, target) = DiagnosticsCollector.openBatterySettings(applicationContext, this)
                        result.success(mapOf("opened" to opened, "target" to target))
                    }
                    "startLiveSpeedTest" -> {
                        ioScope.launch {
                            val svc = BondVpnService.instance
                            val started = if (svc != null) {
                                svc.startLiveSpeedTest()
                            } else {
                                val orch = SharedNetworkRuntime.ensureStarted(applicationContext)
                                orch.scanCurrentNetworks()
                                val allReady = SharedNetworkRuntime.registry.all()
                                    .filter { it.state == "ready" && it.role != com.netfuse.netfuse.bridge.LinkRole.DISABLED && it.isBudgetOk() }
                                val agg = allReady.filter { it.role == com.netfuse.netfuse.bridge.LinkRole.AGGREGATE }
                                val targets = if (agg.isNotEmpty()) agg else allReady
                                if (targets.isEmpty()) {
                                    false
                                } else {
                                    SharedNetworkRuntime.speedTestEngine.start(
                                        targets = targets,
                                        protectSocket = null,
                                        onTick = { tick ->
                                            for (p in SharedNetworkRuntime.registry.all()) {
                                                if (tick.perLinkDownMbps.containsKey(p.id)) {
                                                    p.downMbps = tick.perLinkDownMbps[p.id] ?: 0.0
                                                    p.upMbps = tick.perLinkUpMbps[p.id] ?: 0.0
                                                }
                                            }
                                            val snap = bridge.currentSnapshot()
                                            BondVpnService.snapshotListeners.forEach { it(snap) }
                                        },
                                        onFinished = { dl, ul, _ ->
                                            for ((id, v) in dl) SharedNetworkRuntime.registry.get(id)?.downMbps = v
                                            for ((id, v) in ul) SharedNetworkRuntime.registry.get(id)?.upMbps = v
                                            val snap = bridge.currentSnapshot()
                                            BondVpnService.snapshotListeners.forEach { it(snap) }
                                        },
                                    )
                                    true
                                }
                            }
                            mainHandler.post { result.success(mapOf("started" to started)) }
                        }
                    }
                    "stopLiveSpeedTest" -> {
                        BondVpnService.instance?.stopLiveSpeedTest()
                            ?: SharedNetworkRuntime.speedTestEngine.stop()
                        result.success(mapOf("stopped" to true))
                    }
                    "getSpeedTestPhase" -> {
                        val phase = SharedNetworkRuntime.speedTestEngine.currentPhase.name.lowercase()
                        result.success(mapOf("phase" to phase, "running" to SharedNetworkRuntime.speedTestEngine.isRunning()))
                    }
                    "runCombinedSpeedTest" -> {
                        ioScope.launch {
                            val summary = bridge.runCombinedSpeedTestMap()
                            mainHandler.post { result.success(summary) }
                        }
                    }
                    "getCustomBondServer" -> {
                        ioScope.launch {
                            val store = com.netfuse.netfuse.session.DesiredStateStore(applicationContext)
                            val saved = store.read()
                            mainHandler.post { result.success(saved.customBondServer) }
                        }
                    }
                    "verifyCustomBondServer" -> {
                        val endpoint = (call.argument<String>("endpoint") ?: "").trim()
                        ioScope.launch {
                            val orch = SharedNetworkRuntime.ensureStarted(applicationContext)
                            orch.scanCurrentNetworks()
                            val svc = BondVpnService.instance
                            val report = com.netfuse.netfuse.net.BondServerProber.verify(
                                rawEndpoint = endpoint,
                                paths = SharedNetworkRuntime.registry.all(),
                                protectSocket = svc?.let { service -> { s -> service.protect(s) } },
                            )
                            mainHandler.post { result.success(report.toChannelMap()) }
                        }
                    }
                    "setCustomBondServer" -> {
                        val endpoint = (call.argument<String>("endpoint") ?: "").trim()
                        ioScope.launch {
                            val store = com.netfuse.netfuse.session.DesiredStateStore(applicationContext)
                            if (endpoint.isEmpty()) {
                                store.setCustomBondServer("")
                                mainHandler.post {
                                    result.success(
                                        mapOf(
                                            "saved" to true,
                                            "endpoint" to "",
                                            "reachable" to false,
                                            "reasonCode" to "cleared",
                                        ),
                                    )
                                }
                            } else {
                                val orch = SharedNetworkRuntime.ensureStarted(applicationContext)
                                orch.scanCurrentNetworks()
                                val svc = BondVpnService.instance
                                val report = com.netfuse.netfuse.net.BondServerProber.verify(
                                    rawEndpoint = endpoint,
                                    paths = SharedNetworkRuntime.registry.all(),
                                    protectSocket = svc?.let { service -> { s -> service.protect(s) } },
                                )
                                if (report.reachable) {
                                    store.setCustomBondServer(endpoint)
                                }
                                val payload = report.toChannelMap().toMutableMap()
                                payload["saved"] = report.reachable
                                payload["endpoint"] = if (report.reachable) endpoint else ""
                                mainHandler.post { result.success(payload) }
                            }
                        }
                    }
                    "setUiVisible" -> {
                        val visible = call.argument<Boolean>("visible") ?: true
                        BondVpnService.uiVisible.set(visible)
                        result.success(mapOf("visible" to visible))
                    }
                    "getDailyUsageHistory" -> {
                        ioScope.launch {
                            val store = SharedNetworkRuntime.usageStore(applicationContext)
                            store.loadIfNeeded()
                            val map = store.snapshotMapForChannel()
                            mainHandler.post { result.success(map) }
                        }
                    }
                    "pickTorrentFile" -> {
                        pendingTorrentPickResult = result
                        val pickIntent = Intent(Intent.ACTION_GET_CONTENT).apply {
                            type = "*/*"
                            addCategory(Intent.CATEGORY_OPENABLE)
                        }
                        startActivityForResult(Intent.createChooser(pickIntent, "Choose .torrent file"), torrentPickReqCode)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "com.netfuse.netfuse/snapshots")
            .setStreamHandler(object : EventChannel.StreamHandler {
                private var listener: ((TunnelSnapshot) -> Unit)? = null
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    BondVpnService.uiVisible.set(true)
                    val l: (TunnelSnapshot) -> Unit = { snap ->
                        mainHandler.post { events.success(snapshotToMap(snap)) }
                    }
                    listener = l
                    BondVpnService.snapshotListeners.add(l)
                    l(bridge.currentSnapshot())
                }

                override fun onCancel(arguments: Any?) {
                    listener?.let { BondVpnService.snapshotListeners.remove(it) }
                    listener = null
                    if (BondVpnService.snapshotListeners.isEmpty()) {
                        BondVpnService.uiVisible.set(false)
                    }
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "com.netfuse.netfuse/errors")
            .setStreamHandler(object : EventChannel.StreamHandler {
                private var listener: ((ErrorEvent) -> Unit)? = null
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    errorSink = events
                    val l: (ErrorEvent) -> Unit = { evt ->
                        mainHandler.post { events.success(errorToMap(evt)) }
                    }
                    listener = l
                    BondVpnService.errorListeners.add(l)
                }

                override fun onCancel(arguments: Any?) {
                    listener?.let { BondVpnService.errorListeners.remove(it) }
                    listener = null
                    errorSink = null
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "com.netfuse.netfuse/selftest")
            .setStreamHandler(object : EventChannel.StreamHandler {
                private var listener: ((SelfTestStepEvent) -> Unit)? = null
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    val l: (SelfTestStepEvent) -> Unit = { step ->
                        mainHandler.post { events.success(selfTestToMap(step)) }
                    }
                    listener = l
                    BondVpnService.selfTestListeners.add(l)
                }

                override fun onCancel(arguments: Any?) {
                    listener?.let { BondVpnService.selfTestListeners.remove(it) }
                    listener = null
                }
            })
    }

    @Deprecated("Required for VpnService.prepare consent flow")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == vpnReqCode && resultCode != Activity.RESULT_OK) {
            errorSink?.success(
                mapOf(
                    "code" to "VPN-001",
                    "context" to emptyMap<String, String>(),
                    "timestampMs" to System.currentTimeMillis(),
                ),
            )
        } else if (requestCode == torrentPickReqCode) {
            val pending = pendingTorrentPickResult
            pendingTorrentPickResult = null
            val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (pending != null) {
                if (uri == null) {
                    pending.success(null)
                } else {
                    ioScope.launch {
                        val bytes = runCatching {
                            contentResolver.openInputStream(uri)?.use { it.readBytes() }
                        }.getOrNull()
                        val name = runCatching {
                            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                                ?.use { c -> if (c.moveToFirst()) c.getString(0) else null }
                        }.getOrNull() ?: uri.lastPathSegment
                        mainHandler.post {
                            pending.success(
                                bytes?.let { mapOf("bytes" to it, "name" to name) },
                            )
                        }
                    }
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShareIntent(intent)
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        playerController?.onPictureInPictureChanged(isInPictureInPictureMode)
    }

    private fun handleShareIntent(intent: Intent?) {
        val api = boostFlutterApi ?: return
        if (intent == null) return
        val action = intent.action ?: return
        if (action == Intent.ACTION_SEND) {
            val sharedText = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()
            val streamUri: Uri? = intent.getParcelableExtra(Intent.EXTRA_STREAM)
            if (!sharedText.isNullOrEmpty()) {
                CoroutineScope(Dispatchers.Main).launch {
                    runCatching { api.onShareIntentReceived(sharedText, null, null) }
                }
            } else if (streamUri != null) {
                dispatchTorrentUri(api, streamUri)
            }
        } else if (action == Intent.ACTION_VIEW) {
            val uri = intent.data ?: return
            if (uri.scheme.equals("magnet", ignoreCase = true)) {
                CoroutineScope(Dispatchers.Main).launch {
                    runCatching { api.onShareIntentReceived(uri.toString(), null, null) }
                }
            } else if (!uri.scheme.equals("netfuse", ignoreCase = true)) {
                dispatchTorrentUri(api, uri)
            }
        }
    }

    private fun dispatchTorrentUri(api: BoostFlutterApi, uri: Uri) {
        ioScope.launch {
            val bytes = runCatching {
                contentResolver.openInputStream(uri)?.use { it.readBytes() }
            }.getOrNull()
            val name = runCatching {
                contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                    ?.use { c -> if (c.moveToFirst()) c.getString(0) else null }
            }.getOrNull() ?: uri.lastPathSegment
            CoroutineScope(Dispatchers.Main).launch {
                runCatching { api.onShareIntentReceived(uri.toString(), bytes, name) }
            }
        }
    }

    private fun snapshotToMap(s: TunnelSnapshot): Map<String, Any?> = mapOf(
        "phase" to s.phase.ordinal,
        "links" to s.links.filterNotNull().map { l ->
            mapOf(
                "id" to l.id,
                "transport" to l.transport.ordinal,
                "role" to l.role.ordinal,
                "state" to l.state,
                "downMbps" to l.downMbps,
                "upMbps" to l.upMbps,
                "rttMs" to l.rttMs,
                "lossPercent" to l.lossPercent,
                "bytesUsedToday" to l.bytesUsedToday,
                "displayName" to l.displayName,
                "budgetMb" to l.budgetMb,
                "avoidRoaming" to l.avoidRoaming,
                "wifiThresholdMbps" to l.wifiThresholdMbps,
                "signalLabel" to l.signalLabel,
                "compatibilityMode" to l.compatibilityMode,
            )
        },
        "bondedDownMbps" to s.bondedDownMbps,
        "bondedUpMbps" to s.bondedUpMbps,
        "strategy" to s.strategy,
        "strategyReason" to s.strategyReason,
        "activeError" to s.activeError?.let { errorToMap(it) },
        "activeServerId" to s.activeServerId,
        "activeServerName" to s.activeServerName,
        "activeServerRttMs" to s.activeServerRttMs,
        "bondedRttMs" to s.bondedRttMs,
        "bondedLossPercent" to s.bondedLossPercent,
        "peakDownMbps" to s.peakDownMbps,
        "sessionStartedAtMs" to s.sessionStartedAtMs,
        "smartModePausedUntilMs" to s.smartModePausedUntilMs,
        "compatibilityMode" to s.compatibilityMode,
    )

    private fun errorToMap(e: ErrorEvent): Map<String, Any?> = mapOf(
        "code" to e.code,
        "context" to e.context,
        "timestampMs" to e.timestampMs,
    )

    private fun selfTestToMap(step: SelfTestStepEvent): Map<String, Any?> = mapOf(
        "stepId" to step.stepId,
        "status" to step.status,
        "detailCode" to step.detailCode,
        "valueText" to step.valueText,
    )
}
