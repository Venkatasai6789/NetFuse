import 'dart:async';
import 'dart:math';

import 'bond_api.g.dart';
import 'bond_host_port.dart';

/// Scripted fake of the Kotlin VPN bridge for the prototype flavour,
/// component gallery, golden tests, and journey tests (NAV §9.5).
class FakeBondHostApi implements BondHostPort {
  FakeBondHostApi({
    this.enableLiveJitter = true,
    this.stepScale = 1.0,
    BootState? initialBootState,
    TunnelSnapshot? initialSnapshot,
  })  : _bootState = initialBootState ??
            BootState(
              desiredConnected: false,
              serviceAlive: false,
              crashMarker: false,
              crashCode: null,
              deviceBrand: 'iQOO',
              androidSdkInt: 35,
              vpnPermissionGranted: true,
              batteryOptimizationExempt: false,
              simultaneousWifiCellular: true,
            ),
        _latest = initialSnapshot ?? buildIdleSnapshot() {
    if (enableLiveJitter) {
      _startJitterTimer();
    }
  }

  final bool enableLiveJitter;
  final double stepScale;
  final _random = Random(42);
  final _snapshotCtrl = StreamController<TunnelSnapshot>.broadcast();
  final _errorCtrl = StreamController<ErrorEvent>.broadcast();
  final _selfTestCtrl = StreamController<SelfTestStepEvent>.broadcast();
  final List<Timer> _scheduledTimers = [];
  Timer? _jitterTimer;

  BootState _bootState;
  TunnelSnapshot _latest;
  SessionSummaryDto? _lastSession;
  int? _sessionStartMs;
  final Map<String, int> _sessionStartBytes = {};
  double _sessionDownSum = 0;
  double _sessionUpSum = 0;
  int _sessionSamples = 0;
  final Map<String, (double down, double up, int rtt)> _baselinePerf = {
    'wifi-1': (120.4, 18.2, 14),
    'cell-1': (66.2, 24.1, 31),
    'eth-1': (240.0, 88.5, 7),
    'bt-1': (2.4, 0.9, 74),
  };

  bool uiVisible = true;
  bool nextVpnPermissionGranted = true;
  bool simulateRoleReject = false;
  bool simulateRoleSilent = false;
  bool failNextSelfTest = false;
  bool partialNextSelfTest = false;
  bool strictFailMode = false;
  bool reconnectOnBoot = false;
  String selectedServerId = 'in-maa-1';
  String selectedServerName = 'Chennai';
  int selectedServerRttMs = 18;
  DateTime Function() nowFn = DateTime.now;
  final List<String> recordedCalls = [];

  static LinkSnapshot defaultWifi({
    String id = 'wifi-1',
    String state = 'ready',
    LinkRole role = LinkRole.aggregate,
    double down = 120.4,
    double up = 18.2,
    int rtt = 14,
    double loss = 0.2,
    int bytesUsedToday = 0,
    String displayName = 'Home Wi-Fi 5 GHz',
    int? budgetMb,
    bool compatibilityMode = false,
  }) =>
      LinkSnapshot(
        id: id,
        transport: LinkTransport.wifi,
        role: role,
        state: state,
        downMbps: down,
        upMbps: up,
        rttMs: rtt,
        lossPercent: loss,
        bytesUsedToday: bytesUsedToday,
        displayName: displayName,
        budgetMb: budgetMb,
        avoidRoaming: false,
        wifiThresholdMbps: null,
        signalLabel: 'Strong · 5 GHz · WPA3',
        compatibilityMode: compatibilityMode,
      );

  static LinkSnapshot defaultCellular({
    String id = 'cell-1',
    String state = 'ready',
    LinkRole role = LinkRole.backupOnly,
    double down = 66.2,
    double up = 24.1,
    int rtt = 31,
    double loss = 0.8,
    int bytesUsedToday = 0,
    String displayName = 'Jio 5G · Mobile data',
    int? budgetMb = 1000,
    bool avoidRoaming = true,
    int? wifiThresholdMbps,
  }) =>
      LinkSnapshot(
        id: id,
        transport: LinkTransport.cellular,
        role: role,
        state: state,
        downMbps: down,
        upMbps: up,
        rttMs: rtt,
        lossPercent: loss,
        bytesUsedToday: bytesUsedToday,
        displayName: displayName,
        budgetMb: budgetMb,
        avoidRoaming: avoidRoaming,
        wifiThresholdMbps: wifiThresholdMbps,
        signalLabel: '5G SA · -86 dBm',
        compatibilityMode: false,
      );

  static LinkSnapshot defaultEthernet({
    String id = 'eth-1',
    String state = 'ready',
    LinkRole role = LinkRole.aggregate,
    double down = 240.0,
    double up = 88.5,
    int rtt = 7,
    double loss = 0.0,
    int bytesUsedToday = 0,
    String displayName = 'USB-C Gigabit Ethernet',
  }) =>
      LinkSnapshot(
        id: id,
        transport: LinkTransport.ethernet,
        role: role,
        state: state,
        downMbps: down,
        upMbps: up,
        rttMs: rtt,
        lossPercent: loss,
        bytesUsedToday: bytesUsedToday,
        displayName: displayName,
        budgetMb: null,
        avoidRoaming: false,
        wifiThresholdMbps: null,
        signalLabel: '1000 Mbps Full Duplex',
        compatibilityMode: false,
      );

  static LinkSnapshot defaultBluetooth({
    String id = 'bt-1',
    String state = 'ready',
    LinkRole role = LinkRole.backupOnly,
    double down = 2.4,
    double up = 0.9,
    int rtt = 74,
    double loss = 1.6,
    int bytesUsedToday = 0,
    String displayName = 'Pixel Relay · Bluetooth PAN',
  }) =>
      LinkSnapshot(
        id: id,
        transport: LinkTransport.bluetooth,
        role: role,
        state: state,
        downMbps: down,
        upMbps: up,
        rttMs: rtt,
        lossPercent: loss,
        bytesUsedToday: bytesUsedToday,
        displayName: displayName,
        budgetMb: 512,
        avoidRoaming: true,
        wifiThresholdMbps: null,
        signalLabel: 'PAN · Backup link',
        compatibilityMode: false,
      );

  static TunnelSnapshot buildIdleSnapshot() => TunnelSnapshot(
        phase: TunnelPhase.idle,
        links: [defaultWifi(down: 0, up: 0), defaultCellular(down: 0, up: 0)],
        bondedDownMbps: 0,
        bondedUpMbps: 0,
        strategy: 'direct',
        strategyReason: null,
        activeError: null,
        activeServerId: 'in-maa-1',
        activeServerName: 'Chennai',
        activeServerRttMs: 18,
        bondedRttMs: 0,
        bondedLossPercent: 0,
        peakDownMbps: 0,
        sessionStartedAtMs: null,
        smartModePausedUntilMs: null,
        compatibilityMode: false,
      );

  /// Exhaustive scripted snapshot factory for every [TunnelPhase].
  static TunnelSnapshot snapshotForPhase(
    TunnelPhase phase, {
    ErrorEvent? error,
    String serverName = 'Chennai',
    int serverRttMs = 18,
  }) {
    final nowMs = DateTime(2026, 11, 29, 18, 30).millisecondsSinceEpoch;
    return switch (phase) {
      TunnelPhase.idle => buildIdleSnapshot(),
      TunnelPhase.preparing => TunnelSnapshot(
          phase: TunnelPhase.preparing,
          links: [
            defaultWifi(state: 'probing', down: 0, up: 0),
            defaultCellular(state: 'probing', down: 0, up: 0),
          ],
          bondedDownMbps: 0,
          bondedUpMbps: 0,
          strategy: 'direct',
          strategyReason: null,
          activeError: error,
          activeServerId: 'in-maa-1',
          activeServerName: serverName,
          activeServerRttMs: serverRttMs,
          bondedRttMs: 0,
          bondedLossPercent: 0,
          peakDownMbps: 220,
          sessionStartedAtMs: null,
          smartModePausedUntilMs: null,
          compatibilityMode: false,
        ),
      TunnelPhase.discoveringLinks => TunnelSnapshot(
          phase: TunnelPhase.discoveringLinks,
          links: [
            defaultWifi(state: 'ready', down: 0, up: 0),
            defaultCellular(state: 'probing', down: 0, up: 0),
          ],
          bondedDownMbps: 0,
          bondedUpMbps: 0,
          strategy: 'direct',
          strategyReason: null,
          activeError: error,
          activeServerId: 'in-maa-1',
          activeServerName: serverName,
          activeServerRttMs: serverRttMs,
          bondedRttMs: 14,
          bondedLossPercent: 0,
          peakDownMbps: 220,
          sessionStartedAtMs: null,
          smartModePausedUntilMs: null,
          compatibilityMode: false,
        ),
      TunnelPhase.handshaking => TunnelSnapshot(
          phase: TunnelPhase.handshaking,
          links: [
            defaultWifi(state: 'probing', down: 0, up: 0),
            defaultCellular(state: 'probing', down: 0, up: 0),
          ],
          bondedDownMbps: 0,
          bondedUpMbps: 0,
          strategy: 'direct',
          strategyReason: null,
          activeError: error,
          activeServerId: 'in-maa-1',
          activeServerName: serverName,
          activeServerRttMs: serverRttMs,
          bondedRttMs: 18,
          bondedLossPercent: 0,
          peakDownMbps: 220,
          sessionStartedAtMs: null,
          smartModePausedUntilMs: null,
          compatibilityMode: false,
        ),
      TunnelPhase.bonded => TunnelSnapshot(
          phase: TunnelPhase.bonded,
          links: [
            defaultWifi(role: LinkRole.aggregate),
            defaultCellular(role: LinkRole.aggregate),
          ],
          bondedDownMbps: 186.6,
          bondedUpMbps: 42.3,
          strategy: 'bonded',
          strategyReason: 'Both connections are healthy and adding speed together.',
          activeError: error,
          activeServerId: 'in-maa-1',
          activeServerName: serverName,
          activeServerRttMs: serverRttMs,
          bondedRttMs: 18,
          bondedLossPercent: 0.4,
          peakDownMbps: 231.0,
          sessionStartedAtMs: nowMs - 14 * 60 * 1000,
          smartModePausedUntilMs: null,
          compatibilityMode: false,
        ),
      TunnelPhase.degraded => TunnelSnapshot(
          phase: TunnelPhase.degraded,
          links: [
            defaultWifi(role: LinkRole.aggregate),
            defaultCellular(
              state: 'lost',
              role: LinkRole.aggregate,
              down: 0,
              up: 0,
              rtt: 0,
              loss: 100,
            ),
          ],
          bondedDownMbps: 118.2,
          bondedUpMbps: 17.6,
          strategy: 'best-single',
          strategyReason: 'Mobile data dropped. Traffic rerouted to Home Wi-Fi in 0.8 s.',
          activeError: error,
          activeServerId: 'in-maa-1',
          activeServerName: serverName,
          activeServerRttMs: serverRttMs,
          bondedRttMs: 21,
          bondedLossPercent: 1.2,
          peakDownMbps: 231.0,
          sessionStartedAtMs: nowMs - 14 * 60 * 1000,
          smartModePausedUntilMs: null,
          compatibilityMode: false,
        ),
      TunnelPhase.singlePath => TunnelSnapshot(
          phase: TunnelPhase.singlePath,
          links: [defaultWifi(role: LinkRole.aggregate)],
          bondedDownMbps: 120.4,
          bondedUpMbps: 18.2,
          strategy: 'best-single',
          strategyReason: 'Connected on one link. Add another to start bonding.',
          activeError: error ??
              ErrorEvent(
                code: 'NET-002',
                context: const <String?, String?>{},
                timestampMs: nowMs,
              ),
          activeServerId: 'in-maa-1',
          activeServerName: serverName,
          activeServerRttMs: serverRttMs,
          bondedRttMs: 14,
          bondedLossPercent: 0.2,
          peakDownMbps: 165.0,
          sessionStartedAtMs: nowMs - 8 * 60 * 1000,
          smartModePausedUntilMs: null,
          compatibilityMode: false,
        ),
      TunnelPhase.reconnecting => TunnelSnapshot(
          phase: TunnelPhase.reconnecting,
          links: [
            defaultWifi(state: 'probing', down: 0, up: 0),
            defaultCellular(state: 'probing', down: 0, up: 0),
          ],
          bondedDownMbps: 0,
          bondedUpMbps: 0,
          strategy: 'direct',
          strategyReason: 'Trying the next fastest region.',
          activeError: error ??
              ErrorEvent(
                code: 'SRV-001',
                context: const <String?, String?>{'exhausted': 'false'},
                timestampMs: nowMs,
              ),
          activeServerId: 'in-bom-1',
          activeServerName: 'Mumbai',
          activeServerRttMs: 24,
          bondedRttMs: 0,
          bondedLossPercent: 0,
          peakDownMbps: 231.0,
          sessionStartedAtMs: nowMs - 14 * 60 * 1000,
          smartModePausedUntilMs: null,
          compatibilityMode: false,
        ),
      TunnelPhase.failed => TunnelSnapshot(
          phase: TunnelPhase.failed,
          links: [
            defaultWifi(state: 'lost', down: 0, up: 0, rtt: 0, loss: 100),
            defaultCellular(state: 'lost', down: 0, up: 0, rtt: 0, loss: 100),
          ],
          bondedDownMbps: 0,
          bondedUpMbps: 0,
          strategy: 'direct',
          strategyReason: null,
          activeError: error ??
              ErrorEvent(
                code: 'NET-001',
                context: const <String?, String?>{},
                timestampMs: nowMs,
              ),
          activeServerId: 'in-maa-1',
          activeServerName: serverName,
          activeServerRttMs: serverRttMs,
          bondedRttMs: 0,
          bondedLossPercent: 100,
          peakDownMbps: 231.0,
          sessionStartedAtMs: null,
          smartModePausedUntilMs: null,
          compatibilityMode: false,
        ),
      TunnelPhase.disconnecting => TunnelSnapshot(
          phase: TunnelPhase.disconnecting,
          links: [
            defaultWifi(down: 0, up: 0),
            defaultCellular(down: 0, up: 0),
          ],
          bondedDownMbps: 0,
          bondedUpMbps: 0,
          strategy: 'direct',
          strategyReason: null,
          activeError: null,
          activeServerId: 'in-maa-1',
          activeServerName: serverName,
          activeServerRttMs: serverRttMs,
          bondedRttMs: 0,
          bondedLossPercent: 0,
          peakDownMbps: 231.0,
          sessionStartedAtMs: null,
          smartModePausedUntilMs: null,
          compatibilityMode: false,
        ),
    };
  }

  @override
  Stream<TunnelSnapshot> get snapshots => _snapshotCtrl.stream;

  @override
  Stream<ErrorEvent> get errors => _errorCtrl.stream;

  @override
  Stream<SelfTestStepEvent> get selfTestSteps => _selfTestCtrl.stream;

  void _emit(TunnelSnapshot snap) {
    _latest = snap;
    if (!_snapshotCtrl.isClosed) {
      _snapshotCtrl.add(snap);
    }
  }

  void emitError(String code, {Map<String?, String?> context = const {}}) {
    final evt = ErrorEvent(
      code: code,
      context: context,
      timestampMs: nowFn().millisecondsSinceEpoch,
    );
    if (!_errorCtrl.isClosed) {
      _errorCtrl.add(evt);
    }
  }

  void _cancelScheduled() {
    for (final t in _scheduledTimers) {
      t.cancel();
    }
    _scheduledTimers.clear();
  }

  void _play(List<(int delayMs, TunnelSnapshot Function() build)> steps) {
    _cancelScheduled();
    for (final (delayMs, build) in steps) {
      final scaled = (delayMs * stepScale).round();
      if (scaled <= 0) {
        _emit(build());
      } else {
        _scheduledTimers.add(
          Timer(Duration(milliseconds: scaled), () => _emit(build())),
        );
      }
    }
  }

  TunnelSnapshot _recomputeFromLinks({
    TunnelPhase? forcedPhase,
    ErrorEvent? error,
    String? reasonOverride,
    int? smartPauseUntil,
    bool idleZero = false,
  }) {
    final currentLinks = _latest.links.whereType<LinkSnapshot>().toList();
    final updatedLinks = <LinkSnapshot>[];

    final aggReady = currentLinks
        .where((l) => l.role == LinkRole.aggregate && l.state == 'ready')
        .toList();
    final backupReady = currentLinks
        .where((l) => l.role == LinkRole.backupOnly && l.state == 'ready')
        .toList();
    final failoverActive = aggReady.isEmpty && backupReady.isNotEmpty;

    for (final l in currentLinks) {
      final base = _baselinePerf[l.id] ?? (60.0, 15.0, 25);
      final carriesTraffic = !idleZero &&
          l.state == 'ready' &&
          (l.role == LinkRole.aggregate || (failoverActive && l.id == backupReady.first.id));
      final down = carriesTraffic ? (l.downMbps > 0 ? l.downMbps : base.$1) : 0.0;
      final up = carriesTraffic ? (l.upMbps > 0 ? l.upMbps : base.$2) : 0.0;
      final rtt = l.state == 'lost' || l.state == 'blocked'
          ? 0
          : (l.rttMs > 0 ? l.rttMs : base.$3);
      updatedLinks.add(
        LinkSnapshot(
          id: l.id,
          transport: l.transport,
          role: l.role,
          state: l.state,
          downMbps: double.parse(down.toStringAsFixed(1)),
          upMbps: double.parse(up.toStringAsFixed(1)),
          rttMs: rtt,
          lossPercent: l.lossPercent,
          bytesUsedToday: l.bytesUsedToday,
          displayName: l.displayName,
          budgetMb: l.budgetMb,
          avoidRoaming: l.avoidRoaming,
          wifiThresholdMbps: l.wifiThresholdMbps,
          signalLabel: l.signalLabel,
          compatibilityMode: l.compatibilityMode,
        ),
      );
    }

    final activeCarriers = updatedLinks.where((l) => l.downMbps > 0).toList();
    double totalDown = 0;
    double totalUp = 0;
    int minRtt = 999;
    double avgLoss = 0;
    for (final l in activeCarriers) {
      totalDown += l.downMbps;
      totalUp += l.upMbps;
      if (l.rttMs > 0 && l.rttMs < minRtt) minRtt = l.rttMs;
      avgLoss += l.lossPercent;
    }
    if (activeCarriers.isEmpty) minRtt = 0;

    final TunnelPhase phase;
    final String strategy;
    final String? strategyReason;
    if (forcedPhase != null) {
      phase = forcedPhase;
      strategy = idleZero
          ? 'direct'
          : (activeCarriers.length >= 2 ? 'bonded' : 'best-single');
      strategyReason = reasonOverride;
    } else if (idleZero || _latest.phase == TunnelPhase.idle) {
      phase = TunnelPhase.idle;
      strategy = 'direct';
      strategyReason = null;
    } else if (activeCarriers.isEmpty) {
      phase = TunnelPhase.failed;
      strategy = 'direct';
      strategyReason = reasonOverride ?? 'No usable connections available.';
    } else if (failoverActive) {
      phase = TunnelPhase.degraded;
      strategy = 'best-single';
      strategyReason = reasonOverride ??
          'Primary connection unavailable. Rerouted cleanly to ${activeCarriers.first.displayName}.';
    } else if (activeCarriers.length >= 2) {
      phase = TunnelPhase.bonded;
      strategy = 'bonded';
      strategyReason = reasonOverride ??
          '${activeCarriers.length} connections healthy and combining speed.';
    } else if (backupReady.isNotEmpty) {
      phase = TunnelPhase.bonded;
      strategy = 'best-single';
      strategyReason = reasonOverride ??
          '${activeCarriers.first.displayName} active · ${backupReady.first.displayName} ready for instant backup. Switch Mobile data to Aggregate in Links to combine speeds.';
    } else {
      phase = TunnelPhase.singlePath;
      strategy = 'best-single';
      strategyReason = reasonOverride ??
          'Using ${activeCarriers.first.displayName}. Add another connection to combine speed.';
    }

    final peak = idleZero ? _latest.peakDownMbps : max(_latest.peakDownMbps, totalDown);
    return TunnelSnapshot(
      phase: phase,
      links: updatedLinks,
      bondedDownMbps: double.parse(totalDown.toStringAsFixed(1)),
      bondedUpMbps: double.parse(totalUp.toStringAsFixed(1)),
      strategy: strategy,
      strategyReason: strategyReason,
      activeError: error ?? (phase == TunnelPhase.failed ? _latest.activeError : null),
      activeServerId: selectedServerId,
      activeServerName: selectedServerName,
      activeServerRttMs: selectedServerRttMs,
      bondedRttMs: minRtt == 999 ? 0 : minRtt,
      bondedLossPercent: activeCarriers.isNotEmpty
          ? double.parse((avgLoss / activeCarriers.length).toStringAsFixed(1))
          : 0.0,
      peakDownMbps: double.parse(peak.toStringAsFixed(1)),
      sessionStartedAtMs: idleZero ? null : (_sessionStartMs ?? _latest.sessionStartedAtMs),
      smartModePausedUntilMs: smartPauseUntil ?? _latest.smartModePausedUntilMs,
      compatibilityMode: updatedLinks.any((l) => l.compatibilityMode),
    );
  }

  void _startJitterTimer() {
    _jitterTimer?.cancel();
    _jitterTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!uiVisible) return;
      if (_latest.phase != TunnelPhase.bonded &&
          _latest.phase != TunnelPhase.singlePath &&
          _latest.phase != TunnelPhase.degraded) {
        return;
      }
      var budgetTripped = false;
      final currentLinks = _latest.links.whereType<LinkSnapshot>().toList();
      final aggReady = currentLinks
          .where((l) => l.role == LinkRole.aggregate && l.state == 'ready')
          .toList();
      final backupReady = currentLinks
          .where((l) => l.role == LinkRole.backupOnly && l.state == 'ready')
          .toList();
      final failoverActive = aggReady.isEmpty && backupReady.isNotEmpty;

      final updatedLinks = currentLinks.map((l) {
        final base = _baselinePerf[l.id] ?? (60.0, 15.0, 25);
        final isActiveCarrier = l.state == 'ready' &&
            (l.role == LinkRole.aggregate ||
                (failoverActive && l.id == backupReady.first.id));
        if (!isActiveCarrier) return l;

        final prevDown = l.downMbps > 0 ? l.downMbps : base.$1;
        final prevUp = l.upMbps > 0 ? l.upMbps : base.$2;
        final prevRtt = l.rttMs > 0 ? l.rttMs : base.$3;
        final dDown = (_random.nextDouble() - 0.48) * (base.$1 * 0.09);
        final dUp = (_random.nextDouble() - 0.48) * (base.$2 * 0.12);
        final dRtt = _random.nextInt(5) - 2;
        final newDown = (prevDown + dDown).clamp(base.$1 * 0.55, base.$1 * 1.35);
        final newUp = (prevUp + dUp).clamp(base.$2 * 0.55, base.$2 * 1.35);
        final newRtt = (prevRtt + dRtt).clamp(5, 180);
        final newBytes = l.bytesUsedToday + (newDown * 62500).round();

        final overBudget = l.budgetMb != null &&
            l.budgetMb! > 0 &&
            newBytes >= l.budgetMb! * 1024 * 1024;
        if (overBudget) {
          budgetTripped = true;
        }
        final sigDbm = -82 - _random.nextInt(8);
        final sigLabel = switch (l.transport) {
          LinkTransport.wifi => newDown > 95 ? 'Strong · 5 GHz · WPA3' : 'Good · 5 GHz · WPA3',
          LinkTransport.cellular => '5G SA · $sigDbm dBm',
          LinkTransport.ethernet => '1000 Mbps Full Duplex',
          LinkTransport.bluetooth => 'PAN · Backup link',
        };
        return LinkSnapshot(
          id: l.id,
          transport: l.transport,
          role: overBudget ? LinkRole.backupOnly : l.role,
          state: overBudget ? 'budgetReached' : l.state,
          downMbps: overBudget ? 0 : double.parse(newDown.toStringAsFixed(1)),
          upMbps: overBudget ? 0 : double.parse(newUp.toStringAsFixed(1)),
          rttMs: newRtt,
          lossPercent: double.parse((l.lossPercent + (_random.nextDouble() - 0.5) * 0.2).clamp(0.0, 2.5).toStringAsFixed(1)),
          bytesUsedToday: newBytes,
          displayName: l.displayName,
          budgetMb: l.budgetMb,
          avoidRoaming: l.avoidRoaming,
          wifiThresholdMbps: l.wifiThresholdMbps,
          signalLabel: sigLabel,
          compatibilityMode: l.compatibilityMode,
        );
      }).toList();

      double totalDown = 0;
      double totalUp = 0;
      int minRtt = 999;
      double avgLoss = 0;
      int activeCount = 0;
      for (final l in updatedLinks) {
        if (l.state == 'ready' && l.downMbps > 0) {
          totalDown += l.downMbps;
          totalUp += l.upMbps;
          if (l.rttMs > 0 && l.rttMs < minRtt) minRtt = l.rttMs;
          avgLoss += l.lossPercent;
          activeCount++;
        }
      }
      if (activeCount == 0) minRtt = 0;

      if (activeCount > 0) {
        _sessionDownSum += totalDown;
        _sessionUpSum += totalUp;
        _sessionSamples++;
      }

      final nextPhase = budgetTripped
          ? (activeCount >= 2 ? TunnelPhase.bonded : TunnelPhase.singlePath)
          : _latest.phase;
      final peak = max(_latest.peakDownMbps, totalDown);
      _emit(
        TunnelSnapshot(
          phase: nextPhase,
          links: updatedLinks,
          bondedDownMbps: double.parse(totalDown.toStringAsFixed(1)),
          bondedUpMbps: double.parse(totalUp.toStringAsFixed(1)),
          strategy: activeCount >= 2 ? 'bonded' : 'best-single',
          strategyReason: budgetTripped
              ? 'Mobile data reached its daily budget and was paused.'
              : _latest.strategyReason,
          activeError: _latest.activeError,
          activeServerId: _latest.activeServerId,
          activeServerName: _latest.activeServerName,
          activeServerRttMs: _latest.activeServerRttMs,
          bondedRttMs: minRtt == 999 ? _latest.bondedRttMs : minRtt,
          bondedLossPercent: activeCount > 0
              ? double.parse((avgLoss / activeCount).toStringAsFixed(1))
              : _latest.bondedLossPercent,
          peakDownMbps: double.parse(peak.toStringAsFixed(1)),
          sessionStartedAtMs: _latest.sessionStartedAtMs,
          smartModePausedUntilMs: _latest.smartModePausedUntilMs,
          compatibilityMode: _latest.compatibilityMode,
        ),
      );
    });
  }

  /// Directly push any phase snapshot (for Gallery Hero Lab & phase matrix tests).
  void setPhaseForPreview(TunnelPhase phase, {ErrorEvent? error}) {
    _cancelScheduled();
    _emit(
      snapshotForPhase(
        phase,
        error: error,
        serverName: selectedServerName,
        serverRttMs: selectedServerRttMs,
      ),
    );
  }

  /// Scenario P3: Wi-Fi drops mid-use -> Degraded -> recovers after 6 s.
  void simulateWifiLoss() {
    _play([
      (
        0,
        () {
          final dropped = _latest.links.whereType<LinkSnapshot>().map((l) {
            if (l.transport == LinkTransport.wifi) {
              return LinkSnapshot(
                id: l.id,
                transport: l.transport,
                role: l.role,
                state: 'lost',
                downMbps: 0,
                upMbps: 0,
                rttMs: 0,
                lossPercent: 100,
                bytesUsedToday: l.bytesUsedToday,
                displayName: l.displayName,
                budgetMb: l.budgetMb,
                avoidRoaming: l.avoidRoaming,
                wifiThresholdMbps: l.wifiThresholdMbps,
                signalLabel: 'Signal lost',
                compatibilityMode: l.compatibilityMode,
              );
            }
            return l;
          }).toList();
          _latest = TunnelSnapshot(
            phase: _latest.phase,
            links: dropped,
            bondedDownMbps: _latest.bondedDownMbps,
            bondedUpMbps: _latest.bondedUpMbps,
            strategy: _latest.strategy,
            strategyReason: _latest.strategyReason,
            activeError: _latest.activeError,
            activeServerId: _latest.activeServerId,
            activeServerName: _latest.activeServerName,
            activeServerRttMs: _latest.activeServerRttMs,
            bondedRttMs: _latest.bondedRttMs,
            bondedLossPercent: _latest.bondedLossPercent,
            peakDownMbps: _latest.peakDownMbps,
            sessionStartedAtMs: _latest.sessionStartedAtMs,
            smartModePausedUntilMs: _latest.smartModePausedUntilMs,
            compatibilityMode: _latest.compatibilityMode,
          );
          return _recomputeFromLinks(
            forcedPhase: TunnelPhase.degraded,
            reasonOverride: 'Wi-Fi lost. You are still online via failover.',
          );
        },
      ),
      (
        6000,
        () {
          final restored = _latest.links.whereType<LinkSnapshot>().map((l) {
            if (l.transport == LinkTransport.wifi) {
              return LinkSnapshot(
                id: l.id,
                transport: l.transport,
                role: l.role,
                state: 'ready',
                downMbps: 120.4,
                upMbps: 18.2,
                rttMs: 14,
                lossPercent: 0.2,
                bytesUsedToday: l.bytesUsedToday,
                displayName: l.displayName,
                budgetMb: l.budgetMb,
                avoidRoaming: l.avoidRoaming,
                wifiThresholdMbps: l.wifiThresholdMbps,
                signalLabel: 'Strong · 5 GHz · WPA3',
                compatibilityMode: l.compatibilityMode,
              );
            }
            return l;
          }).toList();
          _latest = TunnelSnapshot(
            phase: TunnelPhase.degraded,
            links: restored,
            bondedDownMbps: _latest.bondedDownMbps,
            bondedUpMbps: _latest.bondedUpMbps,
            strategy: _latest.strategy,
            strategyReason: _latest.strategyReason,
            activeError: _latest.activeError,
            activeServerId: _latest.activeServerId,
            activeServerName: _latest.activeServerName,
            activeServerRttMs: _latest.activeServerRttMs,
            bondedRttMs: _latest.bondedRttMs,
            bondedLossPercent: _latest.bondedLossPercent,
            peakDownMbps: _latest.peakDownMbps,
            sessionStartedAtMs: _latest.sessionStartedAtMs,
            smartModePausedUntilMs: _latest.smartModePausedUntilMs,
            compatibilityMode: _latest.compatibilityMode,
          );
          return _recomputeFromLinks();
        },
      ),
    ]);
  }

  /// Scenario P4: Smart mode detects bonding is slower -> best-single + PERF-001.
  void simulateSlowBonding() {
    _cancelScheduled();
    final err = ErrorEvent(
      code: 'PERF-001',
      context: const <String?, String?>{
        'reason': 'Cellular latency spiked to 148 ms; Wi-Fi alone is 24% faster.',
      },
      timestampMs: nowFn().millisecondsSinceEpoch,
    );
    _emit(
      TunnelSnapshot(
        phase: TunnelPhase.bonded,
        links: [
          defaultWifi(role: LinkRole.aggregate, down: 124.5, up: 19.2, rtt: 14),
          defaultCellular(role: LinkRole.aggregate, down: 11.4, up: 4.1, rtt: 148, loss: 4.2),
        ],
        bondedDownMbps: 124.5,
        bondedUpMbps: 19.2,
        strategy: 'best-single',
        strategyReason:
            'Using your fastest link only, because mobile latency spiked and bonding was slower right now.',
        activeError: err,
        activeServerId: selectedServerId,
        activeServerName: selectedServerName,
        activeServerRttMs: selectedServerRttMs,
        bondedRttMs: 14,
        bondedLossPercent: 0.2,
        peakDownMbps: 231.0,
        sessionStartedAtMs: _latest.sessionStartedAtMs,
        smartModePausedUntilMs: null,
        compatibilityMode: false,
      ),
    );
    emitError('PERF-001', context: err.context);
  }

  /// Scenario P5: Cellular hits 100% of daily data budget.
  void simulateBudgetReached() {
    _cancelScheduled();
    final currentLinks = _latest.links.whereType<LinkSnapshot>().map((l) {
      if (l.transport == LinkTransport.cellular) {
        final budget = l.budgetMb ?? 1024;
        return LinkSnapshot(
          id: l.id,
          transport: l.transport,
          role: LinkRole.backupOnly,
          state: 'budgetReached',
          downMbps: 0,
          upMbps: 0,
          rttMs: l.rttMs,
          lossPercent: l.lossPercent,
          bytesUsedToday: budget * 1024 * 1024,
          displayName: l.displayName,
          budgetMb: budget,
          avoidRoaming: l.avoidRoaming,
          wifiThresholdMbps: l.wifiThresholdMbps,
          signalLabel: l.signalLabel,
          compatibilityMode: l.compatibilityMode,
        );
      }
      return l;
    }).toList();
    _emit(
      TunnelSnapshot(
        phase: TunnelPhase.singlePath,
        links: currentLinks,
        bondedDownMbps: 120.4,
        bondedUpMbps: 18.2,
        strategy: 'best-single',
        strategyReason: 'Jio 5G reached its daily budget and was paused.',
        activeError: null,
        activeServerId: selectedServerId,
        activeServerName: selectedServerName,
        activeServerRttMs: selectedServerRttMs,
        bondedRttMs: 14,
        bondedLossPercent: 0.2,
        peakDownMbps: _latest.peakDownMbps,
        sessionStartedAtMs: _latest.sessionStartedAtMs,
        smartModePausedUntilMs: null,
        compatibilityMode: false,
      ),
    );
  }

  /// Adds a USB Ethernet link live (F6).
  void simulateUsbEthernetAttached() {
    final existing = _latest.links.whereType<LinkSnapshot>().toList();
    if (existing.any((l) => l.transport == LinkTransport.ethernet)) return;
    existing.add(defaultEthernet());
    _latest = TunnelSnapshot(
      phase: _latest.phase,
      links: existing,
      bondedDownMbps: _latest.bondedDownMbps,
      bondedUpMbps: _latest.bondedUpMbps,
      strategy: _latest.strategy,
      strategyReason: _latest.strategyReason,
      activeError: null,
      activeServerId: _latest.activeServerId,
      activeServerName: _latest.activeServerName,
      activeServerRttMs: _latest.activeServerRttMs,
      bondedRttMs: _latest.bondedRttMs,
      bondedLossPercent: _latest.bondedLossPercent,
      peakDownMbps: _latest.peakDownMbps,
      sessionStartedAtMs: _latest.sessionStartedAtMs,
      smartModePausedUntilMs: _latest.smartModePausedUntilMs,
      compatibilityMode: _latest.compatibilityMode,
    );
    _emit(_recomputeFromLinks(idleZero: _latest.phase == TunnelPhase.idle));
  }

  /// Emits USB-001 (unrecognised USB adapter).
  void simulateUnsupportedUsbAdapter() {
    emitError('USB-001');
  }

  /// Marks Wi-Fi as captive portal blocked (NET-003).
  void simulateCaptivePortalWifi() {
    final updated = _latest.links.whereType<LinkSnapshot>().map((l) {
      if (l.transport == LinkTransport.wifi) {
        return LinkSnapshot(
          id: l.id,
          transport: l.transport,
          role: l.role,
          state: 'blocked',
          downMbps: 0,
          upMbps: 0,
          rttMs: 0,
          lossPercent: 100,
          bytesUsedToday: l.bytesUsedToday,
          displayName: 'Airport Free Wi-Fi',
          budgetMb: l.budgetMb,
          avoidRoaming: l.avoidRoaming,
          wifiThresholdMbps: l.wifiThresholdMbps,
          signalLabel: 'Sign in required',
          compatibilityMode: false,
        );
      }
      return l;
    }).toList();
    final err = ErrorEvent(
      code: 'NET-003',
      context: const <String?, String?>{'linkId': 'wifi-1'},
      timestampMs: nowFn().millisecondsSinceEpoch,
    );
    _emit(
      TunnelSnapshot(
        phase: TunnelPhase.degraded,
        links: updated,
        bondedDownMbps: 66.2,
        bondedUpMbps: 24.1,
        strategy: 'best-single',
        strategyReason: 'Wi-Fi requires captive-portal sign in.',
        activeError: err,
        activeServerId: _latest.activeServerId,
        activeServerName: _latest.activeServerName,
        activeServerRttMs: _latest.activeServerRttMs,
        bondedRttMs: 31,
        bondedLossPercent: 0.8,
        peakDownMbps: _latest.peakDownMbps,
        sessionStartedAtMs: _latest.sessionStartedAtMs,
        smartModePausedUntilMs: null,
        compatibilityMode: false,
      ),
    );
    emitError('NET-003', context: err.context);
  }

  /// Scenario P7: Set killed or crash boot flag.
  void setBootStateForTest(BootState next) {
    _bootState = next;
  }

  @override
  Future<void> connect(String serverId) async {
    recordedCalls.add('connect:$serverId');
    selectedServerId = serverId;
    selectedServerName = switch (serverId) {
      'in-maa-1' => 'Chennai',
      'in-bom-1' => 'Mumbai',
      'sg-sin-1' => 'Singapore',
      _ => 'Automatic · Chennai',
    };
    selectedServerRttMs = switch (serverId) {
      'in-maa-1' => 18,
      'in-bom-1' => 24,
      'sg-sin-1' => 61,
      _ => 18,
    };
    if (!_bootState.vpnPermissionGranted) {
      emitError('VPN-001');
      _emit(
        _recomputeFromLinks(
          forcedPhase: TunnelPhase.failed,
          error: ErrorEvent(
            code: 'VPN-001',
            context: const <String?, String?>{},
            timestampMs: nowFn().millisecondsSinceEpoch,
          ),
          idleZero: true,
        ),
      );
      return;
    }
    _bootState = BootState(
      desiredConnected: true,
      serviceAlive: true,
      crashMarker: _bootState.crashMarker,
      crashCode: _bootState.crashCode,
      deviceBrand: _bootState.deviceBrand,
      androidSdkInt: _bootState.androidSdkInt,
      vpnPermissionGranted: _bootState.vpnPermissionGranted,
      batteryOptimizationExempt: _bootState.batteryOptimizationExempt,
      simultaneousWifiCellular: _bootState.simultaneousWifiCellular,
    );
    _sessionStartMs = nowFn().millisecondsSinceEpoch;
    _sessionDownSum = 0;
    _sessionUpSum = 0;
    _sessionSamples = 0;
    _sessionStartBytes
      ..clear()
      ..addEntries(
        _latest.links
            .whereType<LinkSnapshot>()
            .map((l) => MapEntry(l.id, l.bytesUsedToday)),
      );

    _play([
      (0, () => _recomputeFromLinks(forcedPhase: TunnelPhase.preparing, idleZero: true)),
      (700, () => _recomputeFromLinks(forcedPhase: TunnelPhase.discoveringLinks, idleZero: true)),
      (1400, () => _recomputeFromLinks(forcedPhase: TunnelPhase.handshaking, idleZero: true)),
      (2100, () => _recomputeFromLinks()),
    ]);
  }

  @override
  Future<void> disconnect() async {
    recordedCalls.add('disconnect');
    final nowMs = nowFn().millisecondsSinceEpoch;
    final startMs = _sessionStartMs ?? _latest.sessionStartedAtMs;
    if (startMs != null) {
      final elapsedSec = max(1, ((nowMs - startMs) / 1000).round());
      final avgDown = _sessionSamples > 0
          ? _sessionDownSum / _sessionSamples
          : _latest.bondedDownMbps;
      final avgUp = _sessionSamples > 0
          ? _sessionUpSum / _sessionSamples
          : _latest.bondedUpMbps;
      _lastSession = SessionSummaryDto(
        sessionId: 'sess-$nowMs',
        startedAtMs: startMs,
        durationSec: elapsedSec,
        avgDownMbps: double.parse(avgDown.toStringAsFixed(1)),
        avgUpMbps: double.parse(avgUp.toStringAsFixed(1)),
        perLinkBytes: {
          for (final l in _latest.links.whereType<LinkSnapshot>())
            l.id: max(0, l.bytesUsedToday - (_sessionStartBytes[l.id] ?? 0)),
        },
      );
    }
    _sessionStartMs = null;
    _bootState = BootState(
      desiredConnected: false,
      serviceAlive: false,
      crashMarker: _bootState.crashMarker,
      crashCode: _bootState.crashCode,
      deviceBrand: _bootState.deviceBrand,
      androidSdkInt: _bootState.androidSdkInt,
      vpnPermissionGranted: _bootState.vpnPermissionGranted,
      batteryOptimizationExempt: _bootState.batteryOptimizationExempt,
      simultaneousWifiCellular: _bootState.simultaneousWifiCellular,
    );
    _play([
      (0, () => _recomputeFromLinks(forcedPhase: TunnelPhase.disconnecting, idleZero: true)),
      (350, () => _recomputeFromLinks(forcedPhase: TunnelPhase.idle, idleZero: true)),
    ]);
  }

  @override
  Future<void> setLinkRole(String linkId, LinkRole role) async {
    recordedCalls.add('setLinkRole:$linkId:${role.name}');
    if (simulateRoleSilent) {
      await Future<void>.delayed(const Duration(seconds: 2));
      return;
    }
    if (simulateRoleReject) {
      throw StateError('Simulated service rejection');
    }
    final updated = _latest.links.whereType<LinkSnapshot>().map((l) {
      if (l.id != linkId) return l;
      return LinkSnapshot(
        id: l.id,
        transport: l.transport,
        role: role,
        state: role == LinkRole.disabled
            ? 'ready'
            : (l.state == 'budgetReached' ? 'budgetReached' : 'ready'),
        downMbps: role == LinkRole.disabled ? 0 : l.downMbps,
        upMbps: role == LinkRole.disabled ? 0 : l.upMbps,
        rttMs: l.rttMs,
        lossPercent: l.lossPercent,
        bytesUsedToday: l.bytesUsedToday,
        displayName: l.displayName,
        budgetMb: l.budgetMb,
        avoidRoaming: l.avoidRoaming,
        wifiThresholdMbps: l.wifiThresholdMbps,
        signalLabel: l.signalLabel,
        compatibilityMode: l.compatibilityMode,
      );
    }).toList();
    _latest = TunnelSnapshot(
      phase: _latest.phase,
      links: updated,
      bondedDownMbps: _latest.bondedDownMbps,
      bondedUpMbps: _latest.bondedUpMbps,
      strategy: _latest.strategy,
      strategyReason: _latest.strategyReason,
      activeError: _latest.activeError,
      activeServerId: _latest.activeServerId,
      activeServerName: _latest.activeServerName,
      activeServerRttMs: _latest.activeServerRttMs,
      bondedRttMs: _latest.bondedRttMs,
      bondedLossPercent: _latest.bondedLossPercent,
      peakDownMbps: _latest.peakDownMbps,
      sessionStartedAtMs: _latest.sessionStartedAtMs,
      smartModePausedUntilMs: _latest.smartModePausedUntilMs,
      compatibilityMode: _latest.compatibilityMode,
    );
    _emit(
      _recomputeFromLinks(
        idleZero: _latest.phase == TunnelPhase.idle ||
            _latest.phase == TunnelPhase.disconnecting,
      ),
    );
  }

  @override
  Future<void> setLinkBudgetMb(String linkId, int? megabytes) async {
    recordedCalls.add('setLinkBudgetMb:$linkId:$megabytes');
    final updated = _latest.links.whereType<LinkSnapshot>().map((l) {
      if (l.id != linkId) return l;
      final stillOver = megabytes != null && l.bytesUsedToday >= megabytes * 1024 * 1024;
      return LinkSnapshot(
        id: l.id,
        transport: l.transport,
        role: l.role,
        state: stillOver ? 'budgetReached' : (l.state == 'budgetReached' ? 'ready' : l.state),
        downMbps: stillOver ? 0 : l.downMbps,
        upMbps: stillOver ? 0 : l.upMbps,
        rttMs: l.rttMs,
        lossPercent: l.lossPercent,
        bytesUsedToday: l.bytesUsedToday,
        displayName: l.displayName,
        budgetMb: megabytes,
        avoidRoaming: l.avoidRoaming,
        wifiThresholdMbps: l.wifiThresholdMbps,
        signalLabel: l.signalLabel,
        compatibilityMode: l.compatibilityMode,
      );
    }).toList();
    _latest = TunnelSnapshot(
      phase: _latest.phase,
      links: updated,
      bondedDownMbps: _latest.bondedDownMbps,
      bondedUpMbps: _latest.bondedUpMbps,
      strategy: _latest.strategy,
      strategyReason: _latest.strategyReason,
      activeError: _latest.activeError,
      activeServerId: _latest.activeServerId,
      activeServerName: _latest.activeServerName,
      activeServerRttMs: _latest.activeServerRttMs,
      bondedRttMs: _latest.bondedRttMs,
      bondedLossPercent: _latest.bondedLossPercent,
      peakDownMbps: _latest.peakDownMbps,
      sessionStartedAtMs: _latest.sessionStartedAtMs,
      smartModePausedUntilMs: _latest.smartModePausedUntilMs,
      compatibilityMode: _latest.compatibilityMode,
    );
    _emit(_recomputeFromLinks(idleZero: _latest.phase == TunnelPhase.idle));
  }

  @override
  Future<void> setLinkPolicy(LinkPolicyUpdate policy) async {
    recordedCalls.add('setLinkPolicy:${policy.linkId}');
    final updated = _latest.links.whereType<LinkSnapshot>().map((l) {
      if (l.id != policy.linkId) return l;
      return LinkSnapshot(
        id: l.id,
        transport: l.transport,
        role: l.role,
        state: l.state,
        downMbps: l.downMbps,
        upMbps: l.upMbps,
        rttMs: l.rttMs,
        lossPercent: l.lossPercent,
        bytesUsedToday: l.bytesUsedToday,
        displayName: policy.customName ?? l.displayName,
        budgetMb: l.budgetMb,
        avoidRoaming: policy.avoidRoaming,
        wifiThresholdMbps: policy.wifiFallbackThresholdMbps,
        signalLabel: l.signalLabel,
        compatibilityMode: l.compatibilityMode,
      );
    }).toList();
    _emit(
      TunnelSnapshot(
        phase: _latest.phase,
        links: updated,
        bondedDownMbps: _latest.bondedDownMbps,
        bondedUpMbps: _latest.bondedUpMbps,
        strategy: _latest.strategy,
        strategyReason: _latest.strategyReason,
        activeError: _latest.activeError,
        activeServerId: _latest.activeServerId,
        activeServerName: _latest.activeServerName,
        activeServerRttMs: _latest.activeServerRttMs,
        bondedRttMs: _latest.bondedRttMs,
        bondedLossPercent: _latest.bondedLossPercent,
        peakDownMbps: _latest.peakDownMbps,
        sessionStartedAtMs: _latest.sessionStartedAtMs,
        smartModePausedUntilMs: _latest.smartModePausedUntilMs,
        compatibilityMode: _latest.compatibilityMode,
      ),
    );
  }

  @override
  Future<void> renameLink(String linkId, String name) async {
    recordedCalls.add('renameLink:$linkId:$name');
    final target = _latest.links.whereType<LinkSnapshot>().where((l) => l.id == linkId).firstOrNull;
    if (target == null) return;
    await setLinkPolicy(
      LinkPolicyUpdate(
        linkId: linkId,
        avoidRoaming: target.avoidRoaming,
        wifiFallbackThresholdMbps: target.wifiThresholdMbps,
        customName: name,
      ),
    );
  }

  @override
  Future<void> setFailMode(bool strict) async {
    recordedCalls.add('setFailMode:$strict');
    strictFailMode = strict;
  }

  @override
  Future<void> setReconnectOnBoot(bool enabled) async {
    recordedCalls.add('setReconnectOnBoot:$enabled');
    reconnectOnBoot = enabled;
  }

  @override
  Future<void> forceBonding(int durationMinutes) async {
    recordedCalls.add('forceBonding:$durationMinutes');
    final untilMs = durationMinutes > 0
        ? nowFn().add(Duration(minutes: durationMinutes)).millisecondsSinceEpoch
        : null;
    _emit(
      TunnelSnapshot(
        phase: TunnelPhase.bonded,
        links: _latest.links,
        bondedDownMbps: 162.4,
        bondedUpMbps: 36.2,
        strategy: 'bonded',
        strategyReason: 'Forced bonding active for $durationMinutes min.',
        activeError: null,
        activeServerId: _latest.activeServerId,
        activeServerName: _latest.activeServerName,
        activeServerRttMs: _latest.activeServerRttMs,
        bondedRttMs: 28,
        bondedLossPercent: 0.7,
        peakDownMbps: _latest.peakDownMbps,
        sessionStartedAtMs: _latest.sessionStartedAtMs,
        smartModePausedUntilMs: untilMs,
        compatibilityMode: _latest.compatibilityMode,
      ),
    );
  }

  @override
  Future<void> switchServerRegion(String serverId) async {
    recordedCalls.add('switchServerRegion:$serverId');
    selectedServerId = serverId;
    selectedServerName = switch (serverId) {
      'in-maa-1' => 'Chennai',
      'in-bom-1' => 'Mumbai',
      'sg-sin-1' => 'Singapore',
      _ => 'Automatic · Chennai',
    };
    selectedServerRttMs = switch (serverId) {
      'in-maa-1' => 18,
      'in-bom-1' => 24,
      'sg-sin-1' => 61,
      _ => 18,
    };
    if (_latest.phase == TunnelPhase.idle) {
      _emit(_recomputeFromLinks(forcedPhase: TunnelPhase.idle, idleZero: true));
      return;
    }
    _play([
      (0, () => _recomputeFromLinks(forcedPhase: TunnelPhase.reconnecting, idleZero: true, reasonOverride: 'Switching region to $selectedServerName…')),
      (1600, () => _recomputeFromLinks()),
    ]);
  }

  @override
  Future<TunnelSnapshot> currentSnapshot() async {
    recordedCalls.add('currentSnapshot');
    return _latest;
  }

  @override
  Future<BootState> getBootState() async => _bootState;

  @override
  Future<void> clearCrashMarker() async {
    recordedCalls.add('clearCrashMarker');
    _bootState = BootState(
      desiredConnected: _bootState.desiredConnected,
      serviceAlive: _bootState.serviceAlive,
      crashMarker: false,
      crashCode: null,
      deviceBrand: _bootState.deviceBrand,
      androidSdkInt: _bootState.androidSdkInt,
      vpnPermissionGranted: _bootState.vpnPermissionGranted,
      batteryOptimizationExempt: _bootState.batteryOptimizationExempt,
      simultaneousWifiCellular: _bootState.simultaneousWifiCellular,
    );
  }

  @override
  Future<bool> isVpnPermissionGranted() async => _bootState.vpnPermissionGranted;

  @override
  Future<void> requestVpnPermission() async {
    recordedCalls.add('requestVpnPermission');
    _bootState = BootState(
      desiredConnected: _bootState.desiredConnected,
      serviceAlive: _bootState.serviceAlive,
      crashMarker: _bootState.crashMarker,
      crashCode: _bootState.crashCode,
      deviceBrand: _bootState.deviceBrand,
      androidSdkInt: _bootState.androidSdkInt,
      vpnPermissionGranted: nextVpnPermissionGranted,
      batteryOptimizationExempt: _bootState.batteryOptimizationExempt,
      simultaneousWifiCellular: _bootState.simultaneousWifiCellular,
    );
    if (!nextVpnPermissionGranted) {
      emitError('VPN-001');
    }
  }

  @override
  Future<void> openBatterySettings() async {
    recordedCalls.add('openBatterySettings');
    _bootState = BootState(
      desiredConnected: _bootState.desiredConnected,
      serviceAlive: _bootState.serviceAlive,
      crashMarker: _bootState.crashMarker,
      crashCode: _bootState.crashCode,
      deviceBrand: _bootState.deviceBrand,
      androidSdkInt: _bootState.androidSdkInt,
      vpnPermissionGranted: _bootState.vpnPermissionGranted,
      batteryOptimizationExempt: true,
      simultaneousWifiCellular: _bootState.simultaneousWifiCellular,
    );
  }

  @override
  Future<void> openNetworkSettings() async {
    recordedCalls.add('openNetworkSettings');
  }

  @override
  Future<void> openCaptivePortal(String linkId) async {
    recordedCalls.add('openCaptivePortal:$linkId');
    final scaled = (1200 * stepScale).round();
    Future<void> resolvePortal() async {
      final updated = _latest.links.whereType<LinkSnapshot>().map((l) {
        if (l.id != linkId) return l;
        return LinkSnapshot(
          id: l.id,
          transport: l.transport,
          role: l.role,
          state: 'ready',
          downMbps: 84.5,
          upMbps: 14.2,
          rttMs: 22,
          lossPercent: 0.3,
          bytesUsedToday: l.bytesUsedToday,
          displayName: l.displayName,
          budgetMb: l.budgetMb,
          avoidRoaming: l.avoidRoaming,
          wifiThresholdMbps: l.wifiThresholdMbps,
          signalLabel: 'Signed in · 5 GHz',
          compatibilityMode: l.compatibilityMode,
        );
      }).toList();
      _latest = TunnelSnapshot(
        phase: _latest.phase,
        links: updated,
        bondedDownMbps: _latest.bondedDownMbps,
        bondedUpMbps: _latest.bondedUpMbps,
        strategy: _latest.strategy,
        strategyReason: _latest.strategyReason,
        activeError: null,
        activeServerId: _latest.activeServerId,
        activeServerName: _latest.activeServerName,
        activeServerRttMs: _latest.activeServerRttMs,
        bondedRttMs: _latest.bondedRttMs,
        bondedLossPercent: _latest.bondedLossPercent,
        peakDownMbps: _latest.peakDownMbps,
        sessionStartedAtMs: _latest.sessionStartedAtMs,
        smartModePausedUntilMs: _latest.smartModePausedUntilMs,
        compatibilityMode: _latest.compatibilityMode,
      );
      _emit(_recomputeFromLinks(idleZero: _latest.phase == TunnelPhase.idle));
    }

    if (scaled <= 0) {
      await resolvePortal();
    } else {
      _scheduledTimers.add(
        Timer(Duration(milliseconds: scaled), () => unawaited(resolvePortal())),
      );
    }
  }

  @override
  Future<void> probeNewLink(LinkTransport transport) async {
    recordedCalls.add('probeNewLink:${transport.name}');
    final existing = _latest.links.whereType<LinkSnapshot>().toList();
    if (existing.any((l) => l.transport == transport)) return;
    final added = switch (transport) {
      LinkTransport.ethernet => defaultEthernet(
          down: _latest.phase == TunnelPhase.idle ? 0 : 240.0,
          up: _latest.phase == TunnelPhase.idle ? 0 : 88.5,
        ),
      LinkTransport.bluetooth => defaultBluetooth(
          down: 0,
          up: 0,
        ),
      LinkTransport.cellular => defaultCellular(
          id: 'cell-2',
          displayName: 'Secondary Phone Tether',
          role: LinkRole.backupOnly,
          down: 0,
          up: 0,
        ),
      LinkTransport.wifi => defaultWifi(),
    };
    existing.add(added);
    _latest = TunnelSnapshot(
      phase: _latest.phase,
      links: existing,
      bondedDownMbps: _latest.bondedDownMbps,
      bondedUpMbps: _latest.bondedUpMbps,
      strategy: _latest.strategy,
      strategyReason: _latest.strategyReason,
      activeError: _latest.activeError,
      activeServerId: _latest.activeServerId,
      activeServerName: _latest.activeServerName,
      activeServerRttMs: _latest.activeServerRttMs,
      bondedRttMs: _latest.bondedRttMs,
      bondedLossPercent: _latest.bondedLossPercent,
      peakDownMbps: _latest.peakDownMbps,
      sessionStartedAtMs: _latest.sessionStartedAtMs,
      smartModePausedUntilMs: _latest.smartModePausedUntilMs,
      compatibilityMode: _latest.compatibilityMode,
    );
    _emit(_recomputeFromLinks(idleZero: _latest.phase == TunnelPhase.idle));
  }

  @override
  Future<void> discoverLinksNow() async {
    recordedCalls.add('discoverLinksNow');
    _emit(_recomputeFromLinks(idleZero: _latest.phase == TunnelPhase.idle));
  }

  @override
  Future<LinkTestResult> testLink(String linkId) async {
    recordedCalls.add('testLink:$linkId');
    final link = _latest.links.whereType<LinkSnapshot>().where((l) => l.id == linkId).firstOrNull;
    return LinkTestResult(
      linkId: linkId,
      reachable: link?.state != 'lost' && link?.state != 'blocked',
      rttMs: link?.rttMs ?? 19,
      lossPercent: link?.lossPercent ?? 0.3,
      mtu: 1280,
      summaryCode: link?.state == 'blocked' ? 'NET-003' : 'OK',
    );
  }

  @override
  Future<void> startSelfTest() async {
    recordedCalls.add('startSelfTest');
    final links = _latest.links.whereType<LinkSnapshot>().toList();
    final readyLinks = links.where((l) => l.state == 'ready' && l.role != LinkRole.disabled).length;
    final steps = [
      (
        150,
        SelfTestStepEvent(
          stepId: 'links',
          status: readyLinks > 0 ? 'pass' : 'fail',
          detailCode: readyLinks > 0 ? null : 'NET-001',
          valueText: readyLinks > 0
              ? '$readyLinks ${readyLinks == 1 ? 'connection' : 'connections'} online'
              : 'No active connections',
        ),
      ),
      (
        450,
        SelfTestStepEvent(
          stepId: 'server',
          status: failNextSelfTest ? 'fail' : 'pass',
          detailCode: failNextSelfTest ? 'SRV-001' : null,
          valueText: failNextSelfTest
              ? 'Unreachable'
              : '$selectedServerName · $selectedServerRttMs ms',
        ),
      ),
      (
        750,
        SelfTestStepEvent(
          stepId: 'handshake',
          status: failNextSelfTest
              ? 'fail'
              : (partialNextSelfTest ? 'partial' : 'pass'),
          detailCode: partialNextSelfTest ? 'UDP_FALLBACK' : null,
          valueText: partialNextSelfTest ? 'Compatibility mode (TCP/443)' : 'X25519 + AEAD verified',
        ),
      ),
      (
        1050,
        SelfTestStepEvent(
          stepId: 'dns_ipv6',
          status: failNextSelfTest ? 'fail' : 'pass',
          detailCode: null,
          valueText: 'No leaks detected',
        ),
      ),
      (
        1350,
        SelfTestStepEvent(
          stepId: 'mtu',
          status: failNextSelfTest ? 'fail' : 'pass',
          detailCode: null,
          valueText: '1280 bytes optimal',
        ),
      ),
    ];
    for (final (delayMs, evt) in steps) {
      final scaled = (delayMs * stepScale).round();
      if (scaled <= 0) {
        if (!_selfTestCtrl.isClosed) _selfTestCtrl.add(evt);
      } else {
        _scheduledTimers.add(
          Timer(Duration(milliseconds: scaled), () {
            if (!_selfTestCtrl.isClosed) _selfTestCtrl.add(evt);
          }),
        );
      }
    }
  }

  @override
  Future<SessionSummaryDto?> getLastSessionSummary() async => _lastSession;

  @override
  Future<String?> getAccessToken() async => 'demo-short-lived-token';

  @override
  Future<void> clearDeviceCredentials() async {
    recordedCalls.add('clearDeviceCredentials');
    _lastSession = null;
    await disconnect();
  }

  @override
  Future<String> getRedactedDiagnosticsLog() async {
    final ts = nowFn().toUtc().toIso8601String();
    final links = _latest.links.whereType<LinkSnapshot>().toList();
    final buf = StringBuffer()
      ..writeln('$ts INFO phase=${_latest.phase.name} server=$selectedServerId rtt_ms=$selectedServerRttMs links=${links.length}');
    for (final l in links) {
      buf.writeln('$ts INFO link=${l.id} role=${l.role.name} state=${l.state} down=${l.downMbps}Mbps rtt_ms=${l.rttMs} loss=${l.lossPercent}%');
    }
    buf.writeln('$ts INFO scheduler=ecf mtu=1280 dns=tunnel ipv6=contained');
    return buf.toString();
  }

  @override
  Future<Map<String, ({int wifiBytes, int cellularBytes, int ethernetBytes, int bluetoothBytes})>>
      getDailyUsageHistory() async => const {};

  @override
  void setUiVisible(bool visible) {
    uiVisible = visible;
  }

  @override
  void dispose() {
    _cancelScheduled();
    _jitterTimer?.cancel();
    unawaited(_snapshotCtrl.close());
    unawaited(_errorCtrl.close());
    unawaited(_selfTestCtrl.close());
  }
}
