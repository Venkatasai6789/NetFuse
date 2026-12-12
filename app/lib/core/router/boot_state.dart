import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/bridge/bridge_providers.dart';
import '../../data/repositories/repositories.dart';

/// Ordered onboarding step slugs matching FLOW §4 (OB-01..OB-11).
const List<String> onboardingStepOrder = [
  'welcome', // OB-01 (not skippable)
  'how-it-works', // OB-02 (skippable)
  'privacy', // OB-03 (not skippable)
  'notifications', // OB-04 (skippable; auto-skip < Android 13 / SDK 33)
  'vpn', // OB-05 (not skippable)
  'keep-running', // OB-06 (skippable)
  'connections', // OB-07 (not skippable)
  'protect-data', // OB-08 (skippable -> applies defaults)
  'server', // OB-09 (skippable -> Automatic)
  'self-test', // OB-10 (skippable with warning)
  'first-connect', // OB-11
];

/// Exact skippability table from FLOW §4 Onboarding Rules.
const Set<String> skippableOnboardingSteps = {
  'how-it-works',
  'notifications',
  'keep-running',
  'protect-data',
  'server',
  'self-test',
};

const Set<String> nonSkippableOnboardingSteps = {
  'welcome',
  'privacy',
  'vpn',
  'connections',
  'first-connect',
};

@immutable
class AppBootState {
  const AppBootState({
    this.loading = true,
    this.onboardingDone = false,
    this.onboardingStep = 'welcome',
    this.sampleDataMode = false,
    this.coachMarksDone = false,
    this.desiredConnected = false,
    this.serviceAlive = false,
    this.crashMarker = false,
    this.crashCode,
    this.deviceBrand = 'iQOO',
    this.androidSdkInt = 35,
    this.vpnPermissionGranted = false,
    this.batteryOptimizationExempt = false,
    this.simultaneousWifiCellular = true,
    this.killedDismissed = false,
  });

  final bool loading;
  final bool onboardingDone;
  final String onboardingStep;
  final bool sampleDataMode;
  final bool coachMarksDone;
  final bool desiredConnected;
  final bool serviceAlive;
  final bool crashMarker;
  final String? crashCode;
  final String deviceBrand;
  final int androidSdkInt;
  final bool vpnPermissionGranted;
  final bool batteryOptimizationExempt;
  final bool simultaneousWifiCellular;
  final bool killedDismissed;

  AppBootState copyWith({
    bool? loading,
    bool? onboardingDone,
    String? onboardingStep,
    bool? sampleDataMode,
    bool? coachMarksDone,
    bool? desiredConnected,
    bool? serviceAlive,
    bool? crashMarker,
    String? crashCode,
    String? deviceBrand,
    int? androidSdkInt,
    bool? vpnPermissionGranted,
    bool? batteryOptimizationExempt,
    bool? simultaneousWifiCellular,
    bool? killedDismissed,
  }) =>
      AppBootState(
        loading: loading ?? this.loading,
        onboardingDone: onboardingDone ?? this.onboardingDone,
        onboardingStep: onboardingStep ?? this.onboardingStep,
        sampleDataMode: sampleDataMode ?? this.sampleDataMode,
        coachMarksDone: coachMarksDone ?? this.coachMarksDone,
        desiredConnected: desiredConnected ?? this.desiredConnected,
        serviceAlive: serviceAlive ?? this.serviceAlive,
        crashMarker: crashMarker ?? this.crashMarker,
        crashCode: crashCode ?? this.crashCode,
        deviceBrand: deviceBrand ?? this.deviceBrand,
        androidSdkInt: androidSdkInt ?? this.androidSdkInt,
        vpnPermissionGranted: vpnPermissionGranted ?? this.vpnPermissionGranted,
        batteryOptimizationExempt:
            batteryOptimizationExempt ?? this.batteryOptimizationExempt,
        simultaneousWifiCellular:
            simultaneousWifiCellular ?? this.simultaneousWifiCellular,
        killedDismissed: killedDismissed ?? this.killedDismissed,
      );
}

/// Normalizes an onboarding `:step` slug to a valid step in [onboardingStepOrder].
String normalizeOnboardingStep(String? step) {
  if (step != null && onboardingStepOrder.contains(step)) {
    return step;
  }
  return onboardingStepOrder.first;
}

/// Pure redirect function implementing every row of NAV §2.3.
String? resolveAppRedirect(AppBootState boot, String location) {
  if (location == '/gallery') return null; // Debug-only component gallery
  if (boot.loading) {
    return location == '/splash' ? null : '/splash';
  }
  if (boot.crashMarker) {
    return location == '/recovery/crash' ? null : '/recovery/crash';
  }
  final safeStep = normalizeOnboardingStep(boot.onboardingStep);
  if (!boot.onboardingDone) {
    return location.startsWith('/onboarding') ? null : '/onboarding/$safeStep';
  }
  if (boot.desiredConnected &&
      !boot.serviceAlive &&
      !boot.killedDismissed) {
    return location == '/recovery/killed' ? null : '/recovery/killed';
  }
  if (location == '/splash' || location == '/' || location.isEmpty) {
    return '/home';
  }
  return null;
}

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  AppSettingsNotifier(this._repo) : super(const AppSettings()) {
    _load();
  }

  final SettingsRepository _repo;

  Future<void> _load() async {
    try {
      final loaded = await _repo.load();
      if (mounted) state = loaded;
    } on Object {
      // Headless unit tests without SharedPreferences plugin stay on default AppSettings.
    }
  }

  Future<void> update(AppSettings Function(AppSettings cur) transform) async {
    final next = transform(state);
    state = next;
    await _repo.save(next);
  }

  Future<void> resetOnboarding() async {
    await _repo.resetOnboarding();
    state = await _repo.load();
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettings>((ref) {
  return AppSettingsNotifier(ref.watch(settingsRepositoryProvider));
});

class BootStateNotifier extends StateNotifier<AppBootState> {
  BootStateNotifier(this._ref) : super(const AppBootState());

  final Ref _ref;

  Future<void> initialize() async {
    final port = _ref.read(bondHostPortProvider);
    final settingsRepo = _ref.read(settingsRepositoryProvider);
    final boot = await port.getBootState();
    final settings = await settingsRepo.load();
    _ref.read(appSettingsProvider.notifier).state = settings;

    state = AppBootState(
      loading: false,
      onboardingDone: settings.onboardingDone,
      onboardingStep: settings.onboardingStep,
      sampleDataMode: settings.sampleDataMode,
      coachMarksDone: settings.coachMarksDone,
      desiredConnected: boot.desiredConnected,
      serviceAlive: boot.serviceAlive,
      crashMarker: boot.crashMarker,
      crashCode: boot.crashCode,
      deviceBrand: boot.deviceBrand,
      androidSdkInt: boot.androidSdkInt,
      vpnPermissionGranted: boot.vpnPermissionGranted,
      batteryOptimizationExempt: boot.batteryOptimizationExempt,
      simultaneousWifiCellular: boot.simultaneousWifiCellular,
    );
  }

  Future<void> setOnboardingStep(String step) async {
    final normalized = normalizeOnboardingStep(step);
    if (state.onboardingStep == normalized) return;
    await _ref
        .read(appSettingsProvider.notifier)
        .update((s) => s.copyWith(onboardingStep: normalized));
    state = state.copyWith(onboardingStep: normalized);
  }

  Future<void> completeOnboarding({bool sampleData = false}) async {
    await _ref.read(appSettingsProvider.notifier).update(
          (s) => s.copyWith(
            onboardingDone: true,
            sampleDataMode: sampleData,
          ),
        );
    state = state.copyWith(
      onboardingDone: true,
      sampleDataMode: sampleData,
    );
  }

  Future<void> markCoachMarksDone() async {
    await _ref
        .read(appSettingsProvider.notifier)
        .update((s) => s.copyWith(coachMarksDone: true));
    state = state.copyWith(coachMarksDone: true);
  }

  Future<void> clearCrash() async {
    await _ref.read(bondHostPortProvider).clearCrashMarker();
    state = state.copyWith(crashMarker: false);
  }

  void dismissKilledRecovery() {
    state = state.copyWith(killedDismissed: true);
  }

  Future<void> refreshNativeFlags() async {
    final boot = await _ref.read(bondHostPortProvider).getBootState();
    state = state.copyWith(
      vpnPermissionGranted: boot.vpnPermissionGranted,
      batteryOptimizationExempt: boot.batteryOptimizationExempt,
      serviceAlive: boot.serviceAlive,
      desiredConnected: boot.desiredConnected,
    );
  }

  Future<void> resetForDeviceRemoval() async {
    await _ref.read(appSettingsProvider.notifier).resetOnboarding();
    state = state.copyWith(
      onboardingDone: false,
      onboardingStep: 'welcome',
      sampleDataMode: false,
      coachMarksDone: false,
      desiredConnected: false,
      serviceAlive: false,
    );
  }

  /// Test helper to jump straight into an initialized boot state.
  void setForTest(AppBootState next) {
    state = next;
  }
}

final bootStateProvider =
    StateNotifierProvider<BootStateNotifier, AppBootState>(
  (ref) => BootStateNotifier(ref),
);

/// Maps Flows F11 notification kinds to app routes (Prompt 13).
String routeForNotification(
  String kind, {
  String? linkId,
}) =>
    switch (kind) {
      'foreground' => '/home',
      'linkLost' => '/links',
      'anotherVpn' => '/home?banner=VPN-002',
      'budgetReached' => '/links/${linkId ?? 'cell-1'}',
      'serviceKilled' => '/recovery/killed',
      _ => '/home',
    };

/// Normalises custom scheme `netfuse://...` URIs to internal go_router paths (NAV §2.3).
String normalizeDeepLink(Uri uri) {
  if (uri.scheme == 'netfuse') {
    final host = uri.host;
    final path = uri.path;
    final combined = host.isEmpty ? path : '/$host$path';
    if (combined.startsWith('/home') ||
        combined.startsWith('/boost') ||
        combined.startsWith('/links') ||
        combined.startsWith('/usage') ||
        combined.startsWith('/settings') ||
        combined.startsWith('/recovery') ||
        combined.startsWith('/onboarding')) {
      return uri.hasQuery ? '$combined?${uri.query}' : combined;
    }
    return '/home';
  }
  return uri.path.isEmpty ? '/home' : uri.path;
}
