package com.netfuse.netfuse

import android.app.Activity
import android.content.Intent
import android.os.Handler
import android.os.Looper
import com.netfuse.netfuse.bridge.BondHostApi
import com.netfuse.netfuse.bridge.ErrorEvent
import com.netfuse.netfuse.bridge.NetFuseBridge
import com.netfuse.netfuse.bridge.SelfTestStepEvent
import com.netfuse.netfuse.bridge.TunnelSnapshot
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
    private var errorSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val bridge = NetFuseBridge(
            context = applicationContext,
            activityProvider = { this },
            onRequestVpnConsent = { intent -> startActivityForResult(intent, vpnReqCode) },
        )
        BondHostApi.setUp(flutterEngine.dartExecutor.binaryMessenger, bridge)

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
