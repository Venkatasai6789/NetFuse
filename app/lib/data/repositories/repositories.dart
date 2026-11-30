import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../bridge/bond_api.g.dart';

@immutable
class ServerRegion {
  const ServerRegion({
    required this.id,
    required this.name,
    required this.country,
    required this.rttMs,
    required this.loadPercent,
    required this.status,
    required this.probeHost,
    this.isAuto = false,
  });

  final String id;
  final String name;
  final String country;
  final int rttMs;
  final int loadPercent;
  final String status; // "healthy", "busy", "degraded"
  final String probeHost;
  final bool isAuto;
}

abstract interface class ServerRepository {
  Future<List<ServerRegion>> fetchServers({bool forceRefresh = false});
  List<ServerRegion> cachedServers();
}

class FakeServerRepository implements ServerRepository {
  FakeServerRepository({this.shouldFail = false});

  bool shouldFail;
  final math.Random _rng = math.Random();
  List<ServerRegion> _current = _defaults;

  static const List<ServerRegion> _defaults = [
    ServerRegion(
      id: 'auto',
      name: 'Automatic',
      country: 'Lowest latency · Chennai',
      rttMs: 18,
      loadPercent: 24,
      status: 'healthy',
      probeHost: 'maa.netfuse.example',
      isAuto: true,
    ),
    ServerRegion(
      id: 'in-maa-1',
      name: 'Chennai',
      country: 'India · South',
      rttMs: 18,
      loadPercent: 24,
      status: 'healthy',
      probeHost: 'maa.netfuse.example',
    ),
    ServerRegion(
      id: 'in-bom-1',
      name: 'Mumbai',
      country: 'India · West',
      rttMs: 24,
      loadPercent: 46,
      status: 'healthy',
      probeHost: 'bom.netfuse.example',
    ),
    ServerRegion(
      id: 'sg-sin-1',
      name: 'Singapore',
      country: 'Asia Pacific',
      rttMs: 61,
      loadPercent: 31,
      status: 'healthy',
      probeHost: 'sin.netfuse.example',
    ),
  ];

  @override
  Future<List<ServerRegion>> fetchServers({bool forceRefresh = false}) async {
    if (shouldFail) {
      throw StateError('SRV-001');
    }
    final nodes = _defaults.where((s) => !s.isAuto).map((s) {
      final rtt = (s.rttMs + _rng.nextInt(7) - 3).clamp(6, 250);
      final load = (s.loadPercent + _rng.nextInt(11) - 5).clamp(5, 95);
      return ServerRegion(
        id: s.id,
        name: s.name,
        country: s.country,
        rttMs: rtt,
        loadPercent: load,
        status: load > 80 ? 'busy' : 'healthy',
        probeHost: s.probeHost,
      );
    }).toList();
    final best = nodes.reduce((a, b) => a.rttMs <= b.rttMs ? a : b);
    _current = [
      ServerRegion(
        id: 'auto',
        name: 'Automatic',
        country: 'Lowest latency · ${best.name}',
        rttMs: best.rttMs,
        loadPercent: best.loadPercent,
        status: best.status,
        probeHost: best.probeHost,
        isAuto: true,
      ),
      ...nodes,
    ];
    return _current;
  }

  @override
  List<ServerRegion> cachedServers() => _current;
}

@immutable
class DeviceRegistration {
  const DeviceRegistration({
    required this.deviceId,
    required this.deviceName,
    required this.registeredAt,
    required this.planAllowanceGb,
    required this.planUsedGb,
    required this.resetDateLabel,
  });

  final String deviceId;
  final String deviceName;
  final DateTime registeredAt;
  final double planAllowanceGb;
  final double planUsedGb;
  final String resetDateLabel;
}

abstract interface class DeviceRepository {
  Future<DeviceRegistration> ensureRegistered({String? deviceBrand});
  void addUsedBytes(int bytes);
  Future<void> removeThisDevice();
  Future<void> renameDevice(String name);
}

class FakeDeviceRepository implements DeviceRepository {
  FakeDeviceRepository() {
    final now = DateTime.now();
    final nextMonth = DateTime(now.year, now.month + 1, 1);
    _resetLabel = DateFormat('d MMM yyyy').format(nextMonth);
    _current = DeviceRegistration(
      deviceId: 'dev-${now.millisecondsSinceEpoch.toRadixString(16)}',
      deviceName: 'Android Device',
      registeredAt: now,
      planAllowanceGb: 100.0,
      planUsedGb: 0.0,
      resetDateLabel: _resetLabel,
    );
  }

  late final String _resetLabel;
  late DeviceRegistration _current;
  int _accumulatedBytes = 0;

  @override
  Future<DeviceRegistration> ensureRegistered({String? deviceBrand}) async {
    if (deviceBrand != null &&
        deviceBrand.isNotEmpty &&
        _current.deviceName == 'Android Device') {
      _current = DeviceRegistration(
        deviceId: _current.deviceId,
        deviceName: deviceBrand,
        registeredAt: _current.registeredAt,
        planAllowanceGb: _current.planAllowanceGb,
        planUsedGb: _accumulatedBytes / (1024 * 1024 * 1024),
        resetDateLabel: _resetLabel,
      );
    }
    return _current;
  }

  @override
  void addUsedBytes(int bytes) {
    if (bytes <= _accumulatedBytes) return;
    _accumulatedBytes = bytes;
    _current = DeviceRegistration(
      deviceId: _current.deviceId,
      deviceName: _current.deviceName,
      registeredAt: _current.registeredAt,
      planAllowanceGb: _current.planAllowanceGb,
      planUsedGb: double.parse((_accumulatedBytes / (1024 * 1024 * 1024)).toStringAsFixed(3)),
      resetDateLabel: _resetLabel,
    );
  }

  @override
  Future<void> removeThisDevice() async {
    _accumulatedBytes = 0;
  }

  @override
  Future<void> renameDevice(String name) async {
    _current = DeviceRegistration(
      deviceId: _current.deviceId,
      deviceName: name,
      registeredAt: _current.registeredAt,
      planAllowanceGb: _current.planAllowanceGb,
      planUsedGb: _current.planUsedGb,
      resetDateLabel: _current.resetDateLabel,
    );
  }
}

@immutable
class AppSettings {
  const AppSettings({
    this.onboardingDone = false,
    this.onboardingStep = 'welcome',
    this.sampleDataMode = false,
    this.coachMarksDone = false,
    this.themeMode = ThemeMode.dark,
    this.localeCode = 'en',
    this.telemetryOptIn = false,
    this.strictFailMode = false,
    this.reconnectOnBoot = false,
    this.reconnectPromptShown = false,
    this.selectedServerId = 'auto',
    this.customBondServer = '',
    this.notificationsDismissed = false,
    this.cellularBudgetPrompted = false,
  });

  final bool onboardingDone;
  final String onboardingStep;
  final bool sampleDataMode;
  final bool coachMarksDone;
  final ThemeMode themeMode;
  final String localeCode;
  final bool telemetryOptIn;
  final bool strictFailMode;
  final bool reconnectOnBoot;
  final bool reconnectPromptShown;
  final String selectedServerId;
  final String customBondServer;
  final bool notificationsDismissed;
  final bool cellularBudgetPrompted;

  AppSettings copyWith({
    bool? onboardingDone,
    String? onboardingStep,
    bool? sampleDataMode,
    bool? coachMarksDone,
    ThemeMode? themeMode,
    String? localeCode,
    bool? telemetryOptIn,
    bool? strictFailMode,
    bool? reconnectOnBoot,
    bool? reconnectPromptShown,
    String? selectedServerId,
    String? customBondServer,
    bool? notificationsDismissed,
    bool? cellularBudgetPrompted,
  }) =>
      AppSettings(
        onboardingDone: onboardingDone ?? this.onboardingDone,
        onboardingStep: onboardingStep ?? this.onboardingStep,
        sampleDataMode: sampleDataMode ?? this.sampleDataMode,
        coachMarksDone: coachMarksDone ?? this.coachMarksDone,
        themeMode: themeMode ?? this.themeMode,
        localeCode: localeCode ?? this.localeCode,
        telemetryOptIn: telemetryOptIn ?? this.telemetryOptIn,
        strictFailMode: strictFailMode ?? this.strictFailMode,
        reconnectOnBoot: reconnectOnBoot ?? this.reconnectOnBoot,
        reconnectPromptShown: reconnectPromptShown ?? this.reconnectPromptShown,
        selectedServerId: selectedServerId ?? this.selectedServerId,
        customBondServer: customBondServer ?? this.customBondServer,
        notificationsDismissed: notificationsDismissed ?? this.notificationsDismissed,
        cellularBudgetPrompted: cellularBudgetPrompted ?? this.cellularBudgetPrompted,
      );
}

abstract interface class SettingsRepository {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
  Future<void> resetOnboarding();
}

class InMemorySettingsRepository implements SettingsRepository {
  InMemorySettingsRepository([AppSettings? initial])
      : _settings = initial ?? const AppSettings();

  AppSettings _settings;

  @override
  Future<AppSettings> load() async => _settings;

  @override
  Future<void> save(AppSettings settings) async {
    _settings = settings;
  }

  @override
  Future<void> resetOnboarding() async {
    _settings = _settings.copyWith(
      onboardingDone: false,
      onboardingStep: 'welcome',
      sampleDataMode: false,
      coachMarksDone: false,
    );
  }
}

class SharedPreferencesSettingsRepository implements SettingsRepository {
  static const _kOnboardingDone = 'nf_onboarding_done';
  static const _kOnboardingStep = 'nf_onboarding_step';
  static const _kSampleData = 'nf_sample_data';
  static const _kCoachMarks = 'nf_coach_marks_done';
  static const _kThemeMode = 'nf_theme_mode';
  static const _kLocale = 'nf_locale';
  static const _kTelemetry = 'nf_telemetry';
  static const _kStrictFail = 'nf_strict_fail';
  static const _kReconnectBoot = 'nf_reconnect_boot';
  static const _kReconnectPrompt = 'nf_reconnect_prompt';
  static const _kServerId = 'nf_server_id';
  static const _kCustomBondServer = 'nf_custom_bond_server';
  static const _kCellPrompt = 'nf_cell_prompted';

  @override
  Future<AppSettings> load() async {
    final p = await SharedPreferences.getInstance();
    final themeStr = p.getString(_kThemeMode) ?? 'dark';
    final theme = switch (themeStr) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    return AppSettings(
      onboardingDone: p.getBool(_kOnboardingDone) ?? false,
      onboardingStep: p.getString(_kOnboardingStep) ?? 'welcome',
      sampleDataMode: p.getBool(_kSampleData) ?? false,
      coachMarksDone: p.getBool(_kCoachMarks) ?? false,
      themeMode: theme,
      localeCode: p.getString(_kLocale) ?? 'en',
      telemetryOptIn: p.getBool(_kTelemetry) ?? false,
      strictFailMode: p.getBool(_kStrictFail) ?? false,
      reconnectOnBoot: p.getBool(_kReconnectBoot) ?? false,
      reconnectPromptShown: p.getBool(_kReconnectPrompt) ?? false,
      selectedServerId: p.getString(_kServerId) ?? 'auto',
      customBondServer: p.getString(_kCustomBondServer) ?? '',
      cellularBudgetPrompted: p.getBool(_kCellPrompt) ?? false,
    );
  }

  @override
  Future<void> save(AppSettings s) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kOnboardingDone, s.onboardingDone);
    await p.setString(_kOnboardingStep, s.onboardingStep);
    await p.setBool(_kSampleData, s.sampleDataMode);
    await p.setBool(_kCoachMarks, s.coachMarksDone);
    await p.setString(
      _kThemeMode,
      switch (s.themeMode) {
        ThemeMode.light => 'light',
        ThemeMode.system => 'system',
        ThemeMode.dark => 'dark',
      },
    );
    await p.setString(_kLocale, s.localeCode);
    await p.setBool(_kTelemetry, s.telemetryOptIn);
    await p.setBool(_kStrictFail, s.strictFailMode);
    await p.setBool(_kReconnectBoot, s.reconnectOnBoot);
    await p.setBool(_kReconnectPrompt, s.reconnectPromptShown);
    await p.setString(_kServerId, s.selectedServerId);
    await p.setString(_kCustomBondServer, s.customBondServer);
    await p.setBool(_kCellPrompt, s.cellularBudgetPrompted);
  }

  @override
  Future<void> resetOnboarding() async {
    final cur = await load();
    await save(
      cur.copyWith(
        onboardingDone: false,
        onboardingStep: 'welcome',
        sampleDataMode: false,
        coachMarksDone: false,
      ),
    );
  }
}

@immutable
class SpeedHistoryPoint {
  const SpeedHistoryPoint({
    required this.timestamp,
    required this.downMbps,
    required this.upMbps,
    required this.rttMs,
    required this.lossPercent,
  });

  final DateTime timestamp;
  final double downMbps;
  final double upMbps;
  final int rttMs;
  final double lossPercent;
}

@immutable
class StateHistorySegment {
  const StateHistorySegment({
    required this.label,
    required this.level, // 0=Offline, 1=Single, 2=Degraded, 3=Bonded
  });

  final String label;
  final int level;
}

abstract interface class LinkHistoryRepository {
  static const String tunnelSeriesId = '__tunnel__';
  static const String bestSingleSeriesId = '__best_single__';

  void recordSnapshot(TunnelSnapshot snap);
  List<SpeedHistoryPoint> speedSeries(String linkId, {String range = '1h'});
  List<StateHistorySegment> stateHistory(String linkId);
}

/// Live in-memory telemetry ring buffer recording actual bridge snapshots tick-by-tick.
class LiveLinkHistoryRepository implements LinkHistoryRepository {
  final Map<String, List<SpeedHistoryPoint>> _series = {};
  final Map<String, List<StateHistorySegment>> _states = {};
  final Map<String, int> _lastLevels = {};

  static const int _maxSamples = 120;

  @override
  void recordSnapshot(TunnelSnapshot snap) {
    final now = DateTime.now();
    _append(
      LinkHistoryRepository.tunnelSeriesId,
      SpeedHistoryPoint(
        timestamp: now,
        downMbps: snap.bondedDownMbps,
        upMbps: snap.bondedUpMbps,
        rttMs: snap.bondedRttMs,
        lossPercent: snap.bondedLossPercent,
      ),
    );

    final readyLinks = snap.links
        .whereType<LinkSnapshot>()
        .where((l) => l.state == 'ready' && l.role != LinkRole.disabled)
        .toList();
    final bestSingleDown = readyLinks.isEmpty
        ? 0.0
        : readyLinks.map((l) => l.downMbps).reduce(math.max);
    final bestSingleUp = readyLinks.isEmpty
        ? 0.0
        : readyLinks.map((l) => l.upMbps).reduce(math.max);
    _append(
      LinkHistoryRepository.bestSingleSeriesId,
      SpeedHistoryPoint(
        timestamp: now,
        downMbps: bestSingleDown,
        upMbps: bestSingleUp,
        rttMs: snap.bondedRttMs,
        lossPercent: snap.bondedLossPercent,
      ),
    );

    final tunnelLevel = switch (snap.phase) {
      TunnelPhase.bonded => 3,
      TunnelPhase.degraded => 2,
      TunnelPhase.singlePath => 1,
      _ => 0,
    };

    for (final link in snap.links.whereType<LinkSnapshot>()) {
      _append(
        link.id,
        SpeedHistoryPoint(
          timestamp: now,
          downMbps: link.downMbps,
          upMbps: link.upMbps,
          rttMs: link.rttMs,
          lossPercent: link.lossPercent,
        ),
      );
      final int lvl;
      if (link.role == LinkRole.disabled ||
          link.state == 'lost' ||
          link.state == 'blocked' ||
          link.state == 'budgetReached') {
        lvl = 0;
      } else if (snap.phase == TunnelPhase.idle) {
        lvl = (link.downMbps > 0.01 || link.upMbps > 0.01) ? 2 : 1;
      } else if ((link.downMbps > 0.01 || link.upMbps > 0.01) && tunnelLevel == 3) {
        lvl = 3;
      } else if (link.downMbps > 0.01 || link.upMbps > 0.01) {
        lvl = 2;
      } else {
        lvl = 1;
      }
      final prev = _lastLevels[link.id];
      final label = DateFormat('HH:mm').format(now);
      if (prev != lvl || (_states[link.id]?.isEmpty ?? true)) {
        _lastLevels[link.id] = lvl;
        final list = _states.putIfAbsent(link.id, () => []);
        list.add(StateHistorySegment(label: label, level: lvl));
        if (list.length > 12) list.removeAt(0);
      }
    }
  }

  void _append(String id, SpeedHistoryPoint pt) {
    final list = _series.putIfAbsent(id, () => []);
    list.add(pt);
    if (list.length > _maxSamples) {
      list.removeAt(0);
    }
  }

  @override
  List<SpeedHistoryPoint> speedSeries(String linkId, {String range = '1h'}) {
    final recorded = _series[linkId];
    if (recorded != null && recorded.length >= 2) {
      return List<SpeedHistoryPoint>.unmodifiable(recorded);
    }
    final now = DateTime.now();
    final seed = recorded?.firstOrNull ??
        SpeedHistoryPoint(
          timestamp: now,
          downMbps: 0,
          upMbps: 0,
          rttMs: 0,
          lossPercent: 0,
        );
    return [
      SpeedHistoryPoint(
        timestamp: now.subtract(const Duration(seconds: 5)),
        downMbps: seed.downMbps,
        upMbps: seed.upMbps,
        rttMs: seed.rttMs,
        lossPercent: seed.lossPercent,
      ),
      seed,
    ];
  }

  @override
  List<StateHistorySegment> stateHistory(String linkId) {
    final list = _states[linkId];
    if (list != null && list.length >= 2) {
      return List<StateHistorySegment>.unmodifiable(list);
    }
    final nowLabel = DateFormat('HH:mm').format(DateTime.now());
    final lvl = _lastLevels[linkId] ?? 0;
    return [
      StateHistorySegment(label: 'Start', level: lvl),
      StateHistorySegment(label: nowLabel, level: lvl),
    ];
  }
}

@immutable
class OemGuide {
  const OemGuide({
    required this.brandId,
    required this.displayName,
    required this.steps,
  });

  final String brandId;
  final String displayName;
  final List<String> steps;
}

class OemGuideRepository {
  static const List<OemGuide> guides = [
    OemGuide(
      brandId: 'iqoo',
      displayName: 'vivo / iQOO',
      steps: [
        'Open Battery settings and choose Background power consumption management.',
        'Find NetFuse and select Allow high background power usage.',
        'Lock NetFuse in the recent apps switcher so Funtouch / OriginOS keeps the service alive.',
        'Enable Autostart for NetFuse under App info → Permissions.',
      ],
    ),
    OemGuide(
      brandId: 'xiaomi',
      displayName: 'Xiaomi / Redmi / POCO',
      steps: [
        'Open App info for NetFuse and turn on Autostart.',
        'Tap Battery saver and select No restrictions.',
        'Lock NetFuse in Recents by long-pressing its card and tapping the padlock.',
      ],
    ),
    OemGuide(
      brandId: 'samsung',
      displayName: 'Samsung',
      steps: [
        'Open App info → Battery and choose Unrestricted.',
        'Go to Device care → Battery → Background usage limits.',
        'Add NetFuse to Never auto sleeping apps.',
      ],
    ),
    OemGuide(
      brandId: 'oneplus',
      displayName: 'OnePlus',
      steps: [
        'Open App info → Battery usage and enable Allow background activity.',
        'Turn on Allow auto launch.',
        'Lock NetFuse in the recent apps carousel.',
      ],
    ),
    OemGuide(
      brandId: 'oppo',
      displayName: 'Oppo / Realme',
      steps: [
        'Open App info → Battery usage and enable Allow background activity.',
        'Enable Allow auto-launch and Allow foreground activity.',
        'Lock NetFuse in Recents so ColorOS does not clear it overnight.',
      ],
    ),
    OemGuide(
      brandId: 'other',
      displayName: 'Other Android devices',
      steps: [
        'Open Android Settings → Apps → NetFuse → App battery usage.',
        'Select Unrestricted (or Don’t optimise).',
        'Keep the persistent NetFuse notification allowed so Android treats the tunnel as active.',
      ],
    ),
  ];

  OemGuide forBrand(String brand) {
    final lower = brand.toLowerCase();
    if (lower.contains('iqoo') || lower.contains('vivo')) return guides[0];
    if (lower.contains('xiaomi') || lower.contains('redmi') || lower.contains('poco')) {
      return guides[1];
    }
    if (lower.contains('samsung')) return guides[2];
    if (lower.contains('oneplus')) return guides[3];
    if (lower.contains('oppo') || lower.contains('realme')) return guides[4];
    return guides[5];
  }
}
