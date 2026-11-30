import 'dart:async';

import 'package:flutter/services.dart';

import 'bond_api.g.dart';
import 'bond_host_port.dart';

/// Production Flutter -> Kotlin bridge backed by generated Pigeon [BondHostApi]
/// and three Android EventChannels (snapshots, errors, self-test steps).
class RealBondHostApi implements BondHostPort {
  RealBondHostApi({BondHostApi? hostApi}) : _api = hostApi ?? BondHostApi();

  final BondHostApi _api;

  static const EventChannel _snapshotChannel =
      EventChannel('com.netfuse.netfuse/snapshots');
  static const EventChannel _errorChannel =
      EventChannel('com.netfuse.netfuse/errors');
  static const EventChannel _selfTestChannel =
      EventChannel('com.netfuse.netfuse/selftest');
  static const MethodChannel _diagChannel =
      MethodChannel('com.netfuse.netfuse/platform_diagnostics');

  final _snapshotCtrl = StreamController<TunnelSnapshot>.broadcast();
  final _errorCtrl = StreamController<ErrorEvent>.broadcast();
  final _selfTestCtrl = StreamController<SelfTestStepEvent>.broadcast();

  StreamSubscription<dynamic>? _snapSub;
  StreamSubscription<dynamic>? _errSub;
  StreamSubscription<dynamic>? _testSub;
  bool _uiVisible = true;

  void _ensureListening() {
    if (_uiVisible && _snapSub == null) {
      _snapSub = _snapshotChannel.receiveBroadcastStream().listen(
        (raw) {
          final snap = _decodeSnapshot(raw);
          if (snap != null && !_snapshotCtrl.isClosed) {
            _snapshotCtrl.add(snap);
          }
        },
        onError: (_) {},
      );
    }
    _errSub ??= _errorChannel.receiveBroadcastStream().listen(
      (raw) {
        final evt = _decodeError(raw);
        if (evt != null && !_errorCtrl.isClosed) {
          _errorCtrl.add(evt);
        }
      },
      onError: (_) {},
    );
    _testSub ??= _selfTestChannel.receiveBroadcastStream().listen(
      (raw) {
        final step = _decodeSelfTestStep(raw);
        if (step != null && !_selfTestCtrl.isClosed) {
          _selfTestCtrl.add(step);
        }
      },
      onError: (_) {},
    );
  }

  @override
  Stream<TunnelSnapshot> get snapshots {
    _ensureListening();
    return _snapshotCtrl.stream;
  }

  @override
  Stream<ErrorEvent> get errors {
    _ensureListening();
    return _errorCtrl.stream;
  }

  @override
  Stream<SelfTestStepEvent> get selfTestSteps {
    _ensureListening();
    return _selfTestCtrl.stream;
  }

  @override
  Future<void> connect(String serverId) => _api.connect(serverId);

  @override
  Future<void> disconnect() => _api.disconnect();

  @override
  Future<void> setLinkRole(String linkId, LinkRole role) =>
      _api.setLinkRole(linkId, role);

  @override
  Future<void> setLinkBudgetMb(String linkId, int? megabytes) =>
      _api.setLinkBudgetMb(linkId, megabytes);

  @override
  Future<void> setLinkPolicy(LinkPolicyUpdate policy) =>
      _api.setLinkPolicy(policy);

  @override
  Future<void> renameLink(String linkId, String name) =>
      _api.renameLink(linkId, name);

  @override
  Future<void> setFailMode(bool strict) => _api.setFailMode(strict);

  @override
  Future<void> setReconnectOnBoot(bool enabled) =>
      _api.setReconnectOnBoot(enabled);

  @override
  Future<void> forceBonding(int durationMinutes) =>
      _api.forceBonding(durationMinutes);

  @override
  Future<void> switchServerRegion(String serverId) =>
      _api.switchServerRegion(serverId);

  @override
  Future<TunnelSnapshot> currentSnapshot() => _api.currentSnapshot();

  @override
  Future<BootState> getBootState() => _api.getBootState();

  @override
  Future<void> clearCrashMarker() => _api.clearCrashMarker();

  @override
  Future<bool> isVpnPermissionGranted() => _api.isVpnPermissionGranted();

  @override
  Future<void> requestVpnPermission() => _api.requestVpnPermission();

  @override
  Future<void> openBatterySettings() async {
    try {
      final res = await _diagChannel.invokeMethod<dynamic>('openBatterySettings');
      if (res is Map && res['opened'] == true) return;
    } on Object {
      // Fall back to Pigeon host API.
    }
    await _api.openBatterySettings();
  }

  @override
  Future<void> openNetworkSettings() => _api.openNetworkSettings();

  @override
  Future<void> openCaptivePortal(String linkId) =>
      _api.openCaptivePortal(linkId);

  @override
  Future<void> probeNewLink(LinkTransport transport) async {
    await _api.openNetworkSettings();
  }

  @override
  Future<void> discoverLinksNow() async {
    try {
      final raw = await _diagChannel.invokeMethod<dynamic>('discoverLinksNow');
      final snap = _decodeSnapshot(raw);
      if (snap != null && !_snapshotCtrl.isClosed) {
        _snapshotCtrl.add(snap);
      }
    } on Object {
      final snap = await _api.currentSnapshot();
      if (!_snapshotCtrl.isClosed) {
        _snapshotCtrl.add(snap);
      }
    }
  }

  @override
  Future<LinkTestResult> testLink(String linkId) => _api.testLink(linkId);

  @override
  Future<void> startSelfTest() => _api.startSelfTest();

  @override
  Future<SessionSummaryDto?> getLastSessionSummary() =>
      _api.getLastSessionSummary();

  @override
  Future<String?> getAccessToken() => _api.getAccessToken();

  @override
  Future<void> clearDeviceCredentials() => _api.clearDeviceCredentials();

  @override
  Future<String> getRedactedDiagnosticsLog() => _api.getRedactedDiagnosticsLog();

  @override
  Future<Map<String, ({int wifiBytes, int cellularBytes, int ethernetBytes, int bluetoothBytes})>>
      getDailyUsageHistory() async {
    try {
      final raw = await _diagChannel.invokeMethod<dynamic>('getDailyUsageHistory');
      if (raw is! Map) return const {};
      final out =
          <String, ({int wifiBytes, int cellularBytes, int ethernetBytes, int bluetoothBytes})>{};
      for (final entry in raw.entries) {
        final key = entry.key?.toString();
        final val = entry.value;
        if (key == null || val is! Map) continue;
        out[key] = (
          wifiBytes: (val['wifiBytes'] as num?)?.toInt() ?? 0,
          cellularBytes: (val['cellularBytes'] as num?)?.toInt() ?? 0,
          ethernetBytes: (val['ethernetBytes'] as num?)?.toInt() ?? 0,
          bluetoothBytes: (val['bluetoothBytes'] as num?)?.toInt() ?? 0,
        );
      }
      return out;
    } on Object {
      return const {};
    }
  }

  @override
  void setUiVisible(bool visible) {
    _uiVisible = visible;
    unawaited(
      _diagChannel
          .invokeMethod<dynamic>('setUiVisible', {'visible': visible})
          .catchError((Object _) => null),
    );
    if (!visible) {
      unawaited(_snapSub?.cancel());
      _snapSub = null;
    } else {
      _ensureListening();
    }
  }

  @override
  void dispose() {
    unawaited(_snapSub?.cancel());
    unawaited(_errSub?.cancel());
    unawaited(_testSub?.cancel());
    unawaited(_snapshotCtrl.close());
    unawaited(_errorCtrl.close());
    unawaited(_selfTestCtrl.close());
  }

  TunnelSnapshot? _decodeSnapshot(dynamic raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final phaseIdx = (map['phase'] as int?) ?? 0;
    final phase = TunnelPhase.values[phaseIdx.clamp(0, TunnelPhase.values.length - 1)];
    final rawLinks = (map['links'] as List?) ?? const [];
    final links = rawLinks.whereType<Map<dynamic, dynamic>>().map((item) {
      final m = Map<String, dynamic>.from(item);
      final tIdx = (m['transport'] as int?) ?? 0;
      final rIdx = (m['role'] as int?) ?? 0;
      return LinkSnapshot(
        id: (m['id'] as String?) ?? '',
        transport: LinkTransport.values[tIdx.clamp(0, LinkTransport.values.length - 1)],
        role: LinkRole.values[rIdx.clamp(0, LinkRole.values.length - 1)],
        state: (m['state'] as String?) ?? 'ready',
        downMbps: (m['downMbps'] as num?)?.toDouble() ?? 0.0,
        upMbps: (m['upMbps'] as num?)?.toDouble() ?? 0.0,
        rttMs: (m['rttMs'] as int?) ?? 0,
        lossPercent: (m['lossPercent'] as num?)?.toDouble() ?? 0.0,
        bytesUsedToday: (m['bytesUsedToday'] as int?) ?? 0,
        displayName: (m['displayName'] as String?) ?? 'Connection',
        budgetMb: m['budgetMb'] as int?,
        avoidRoaming: (m['avoidRoaming'] as bool?) ?? true,
        wifiThresholdMbps: m['wifiThresholdMbps'] as int?,
        signalLabel: m['signalLabel'] as String?,
        compatibilityMode: (m['compatibilityMode'] as bool?) ?? false,
      );
    }).toList();

    return TunnelSnapshot(
      phase: phase,
      links: links,
      bondedDownMbps: (map['bondedDownMbps'] as num?)?.toDouble() ?? 0.0,
      bondedUpMbps: (map['bondedUpMbps'] as num?)?.toDouble() ?? 0.0,
      strategy: (map['strategy'] as String?) ?? 'direct',
      strategyReason: map['strategyReason'] as String?,
      activeError: _decodeError(map['activeError']),
      activeServerId: map['activeServerId'] as String?,
      activeServerName: map['activeServerName'] as String?,
      activeServerRttMs: map['activeServerRttMs'] as int?,
      bondedRttMs: (map['bondedRttMs'] as int?) ?? 0,
      bondedLossPercent: (map['bondedLossPercent'] as num?)?.toDouble() ?? 0.0,
      peakDownMbps: (map['peakDownMbps'] as num?)?.toDouble() ?? 0.0,
      sessionStartedAtMs: map['sessionStartedAtMs'] as int?,
      smartModePausedUntilMs: map['smartModePausedUntilMs'] as int?,
      compatibilityMode: (map['compatibilityMode'] as bool?) ?? false,
    );
  }

  ErrorEvent? _decodeError(dynamic raw) {
    if (raw is! Map) return null;
    final m = Map<String, dynamic>.from(raw);
    final ctxRaw = m['context'] as Map?;
    final ctx = <String?, String?>{};
    if (ctxRaw != null) {
      for (final e in ctxRaw.entries) {
        ctx[e.key?.toString()] = e.value?.toString();
      }
    }
    return ErrorEvent(
      code: (m['code'] as String?) ?? 'GEN-000',
      context: ctx,
      timestampMs: (m['timestampMs'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  SelfTestStepEvent? _decodeSelfTestStep(dynamic raw) {
    if (raw is! Map) return null;
    final m = Map<String, dynamic>.from(raw);
    return SelfTestStepEvent(
      stepId: (m['stepId'] as String?) ?? 'links',
      status: (m['status'] as String?) ?? 'pending',
      detailCode: m['detailCode'] as String?,
      valueText: m['valueText'] as String?,
    );
  }
}
