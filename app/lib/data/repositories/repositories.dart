import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    return _defaults;
  }

  @override
  List<ServerRegion> cachedServers() => _defaults;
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
  Future<DeviceRegistration> ensureRegistered();
  Future<void> removeThisDevice();
  Future<void> renameDevice(String name);
}

class FakeDeviceRepository implements DeviceRepository {
  DeviceRegistration _current = DeviceRegistration(
    deviceId: 'dev-iqoo-15r-84a1',
    deviceName: 'iQOO 15R',
    registeredAt: DateTime(2026, 11, 29, 10, 0),
    planAllowanceGb: 100.0,
    planUsedGb: 18.4,
    resetDateLabel: '1 Dec 2026',
  );

  @override
  Future<DeviceRegistration> ensureRegistered() async => _current;

  @override
  Future<void> removeThisDevice() async {}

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
  List<SpeedHistoryPoint> speedSeries(String linkId, {String range = '1h'});
  List<StateHistorySegment> stateHistory(String linkId);
}

class FakeLinkHistoryRepository implements LinkHistoryRepository {
  @override
  List<SpeedHistoryPoint> speedSeries(String linkId, {String range = '1h'}) {
    final isWifi = linkId.startsWith('wifi');
    final isEth = linkId.startsWith('eth');
    final baseDown = isEth ? 220.0 : (isWifi ? 118.0 : 62.0);
    final baseUp = isEth ? 76.0 : (isWifi ? 18.0 : 22.0);
    final now = DateTime(2026, 11, 29, 18, 30);
    const count = 48;
    return List.generate(count, (i) {
      final wave = ((i * 7) % 11 - 5) * 2.4 + ((i % 4 == 0) ? 7.5 : -2.1);
      final upWave = ((i * 5) % 9 - 4) * 0.9;
      return SpeedHistoryPoint(
        timestamp: now.subtract(Duration(minutes: count - i)),
        downMbps: (baseDown + wave).clamp(12.0, 320.0),
        upMbps: (baseUp + upWave).clamp(4.0, 120.0),
        rttMs: (isWifi ? 14 : 31) + (i % 5),
        lossPercent: (i % 13 == 0) ? 1.4 : 0.2,
      );
    });
  }

  @override
  List<StateHistorySegment> stateHistory(String linkId) => const [
        StateHistorySegment(label: '10AM', level: 3),
        StateHistorySegment(label: '11AM', level: 3),
        StateHistorySegment(label: '12PM', level: 2),
        StateHistorySegment(label: '1PM', level: 1),
        StateHistorySegment(label: '2PM', level: 3),
        StateHistorySegment(label: '3PM', level: 3),
        StateHistorySegment(label: '4PM', level: 3),
        StateHistorySegment(label: '5PM', level: 2),
        StateHistorySegment(label: 'Now', level: 3),
      ];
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
