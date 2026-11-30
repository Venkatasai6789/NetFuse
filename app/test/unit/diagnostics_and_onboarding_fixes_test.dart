import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netfuse/core/router/app_router.dart';
import 'package:netfuse/core/router/boot_state.dart';
import 'package:netfuse/core/widgets/widgets.dart';
import 'package:netfuse/data/bridge/bond_api.g.dart';
import 'package:netfuse/data/bridge/bridge_providers.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';
import 'package:netfuse/data/diagnostics/diagnostics_sync_service.dart';
import 'package:netfuse/data/repositories/repositories.dart';
import 'package:netfuse/features/onboarding/onboarding_screen.dart';
import 'package:netfuse/main.dart';

import '../helpers/pump_nf.dart';

class _CapturingAdapter implements HttpClientAdapter {
  final List<Map<String, dynamic>> postedPayloads = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (requestStream != null) {
      final chunks = await requestStream.toList();
      final bytes = chunks.expand((c) => c).toList();
      final text = utf8.decode(bytes);
      postedPayloads.add(jsonDecode(text) as Map<String, dynamic>);
    }
    return ResponseBody.fromString(
      '{"accepted":true}',
      202,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('Localhost diagnostics sharing & onboarding fixes', () {
    test('DiagnosticsSyncNotifier sends device name, tunnel state, and app errors when toggled ON', () async {
      AppDiagnosticsBuffer.clear();
      AppDiagnosticsBuffer.recordError('SRV-001', 'Simulated probe error');

      final adapter = _CapturingAdapter();
      final dio = Dio(BaseOptions(headers: {'Content-Type': 'application/json'}))
        ..httpClientAdapter = adapter;
      final fake = FakeBondHostApi(
        enableLiveJitter: false,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded),
      );
      final container = ProviderContainer(
        overrides: [
          bondHostPortProvider.overrideWithValue(fake),
          fakeBondHostApiProvider.overrideWithValue(fake),
          diagnosticsSyncProvider.overrideWith(
            (ref) => DiagnosticsSyncNotifier(ref, dio: dio),
          ),
        ],
      );
      addTearDown(() {
        AppDiagnosticsBuffer.clear();
        container.dispose();
        fake.dispose();
      });

      await container.read(diagnosticsSyncProvider.notifier).setEnabled(true);

      expect(adapter.postedPayloads.length, 1);
      final sent = adapter.postedPayloads.first;
      expect(sent['eventType'], 'opt_in_enabled');
      expect((sent['device'] as Map)['deviceName'], isNotEmpty);
      expect((sent['tunnel'] as Map)['phase'], 'bonded');
      final errors = sent['appErrors'] as List;
      expect(errors.any((e) => (e as Map)['code'] == 'SRV-001'), isTrue);

      final syncState = container.read(diagnosticsSyncProvider);
      expect(syncState.enabled, isTrue);
      expect(syncState.phase, DiagnosticsSyncPhase.shared);

      await container.read(diagnosticsSyncProvider.notifier).setEnabled(false);
      expect(container.read(diagnosticsSyncProvider).phase, DiagnosticsSyncPhase.off);
    });

    test('normalizeOnboardingStep handles invalid slugs cleanly', () {
      expect(normalizeOnboardingStep('unknown-slug'), 'welcome');
      expect(normalizeOnboardingStep(null), 'welcome');
      expect(normalizeOnboardingStep('first-connect'), 'first-connect');
      expect(
        resolveAppRedirect(
          const AppBootState(loading: false, onboardingDone: false, onboardingStep: 'bogus'),
          '/home',
        ),
        '/onboarding/welcome',
      );
    });

    testWidgets('OB-06 Open battery settings triggers native call and stays on screen when not yet exempt', (tester) async {
      final fake = FakeBondHostApi(enableLiveJitter: false);
      addTearDown(fake.dispose);

      await pumpNf(
        tester,
        const OnboardingScreen(step: 'keep-running'),
        disableAnimations: true,
        overrides: [
          bondHostPortProvider.overrideWithValue(fake),
          fakeBondHostApiProvider.overrideWithValue(fake),
          settingsRepositoryProvider.overrideWithValue(
            InMemorySettingsRepository(const AppSettings(onboardingDone: false)),
          ),
        ],
      );
      await tester.pump();

      await tester.tap(find.text('Open battery settings'));
      await tester.pump();

      expect(fake.recordedCalls, contains('openBatterySettings'));
      expect(find.text('Keep NetFuse running'), findsOneWidget);
    });

    testWidgets('OB-11 shows BEST LINK ONLY instead of BONDED · 1 LINKS and renders live latency tiles', (tester) async {
      final bestSingleSnap = TunnelSnapshot(
        phase: TunnelPhase.bonded,
        links: [
          FakeBondHostApi.defaultWifi(role: LinkRole.aggregate, down: 112.4, rtt: 16),
          FakeBondHostApi.defaultCellular(role: LinkRole.backupOnly, down: 0, up: 0, rtt: 34),
        ],
        bondedDownMbps: 112.4,
        bondedUpMbps: 19.2,
        strategy: 'best-single',
        strategyReason: 'Wi-Fi active · Mobile data standing by as backup.',
        activeError: null,
        activeServerId: 'in-maa-1',
        activeServerName: 'Chennai',
        activeServerRttMs: 19,
        bondedRttMs: 16,
        bondedLossPercent: 0.2,
        peakDownMbps: 140.0,
        sessionStartedAtMs: 1000,
        smartModePausedUntilMs: null,
        compatibilityMode: false,
      );
      final fake = FakeBondHostApi(
        enableLiveJitter: false,
        initialSnapshot: bestSingleSnap,
      );
      addTearDown(fake.dispose);

      await pumpNf(
        tester,
        const OnboardingScreen(step: 'first-connect'),
        disableAnimations: true,
        overrides: [
          bondHostPortProvider.overrideWithValue(fake),
          fakeBondHostApiProvider.overrideWithValue(fake),
          settingsRepositoryProvider.overrideWithValue(
            InMemorySettingsRepository(const AppSettings(onboardingDone: false)),
          ),
        ],
      );
      await tester.pump();

      expect(find.textContaining('1 LINKS'), findsNothing);
      expect(find.text('BEST LINK ONLY'), findsOneWidget);
      expect(find.text('Internet latency'), findsOneWidget);
      expect(find.text('16'), findsOneWidget);
      expect(find.text('Chennai'), findsOneWidget);
      expect(find.text('19'), findsOneWidget);
      expect(find.text('Go to Home'), findsOneWidget);
    });

    testWidgets('Cold-launch NetFuseApp with onboardingDone=true renders AppShell and 4-tab NfTabBar', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fake = FakeBondHostApi(enableLiveJitter: false);
      addTearDown(fake.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bondHostPortProvider.overrideWithValue(fake),
            fakeBondHostApiProvider.overrideWithValue(fake),
            settingsRepositoryProvider.overrideWithValue(
              InMemorySettingsRepository(const AppSettings(onboardingDone: true, coachMarksDone: true)),
            ),
          ],
          child: const NetFuseApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(AppShell), findsOneWidget);
      expect(find.byType(NfTabBar), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Links'), findsOneWidget);
      expect(find.text('Usage'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    test('resolveAppRedirect never loops when crashMarker and serviceKilled are both true', () {
      const both = AppBootState(
        loading: false,
        onboardingDone: true,
        crashMarker: true,
        desiredConnected: true,
        serviceAlive: false,
      );
      expect(resolveAppRedirect(both, '/home'), '/recovery/crash');
      expect(resolveAppRedirect(both, '/recovery/crash'), isNull);
    });

    testWidgets(
      'Home removes Test combined speed button and Smart mode sheet opens cleanly above NfTabBar',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final bondedSnap = TunnelSnapshot(
          phase: TunnelPhase.bonded,
          links: [
            FakeBondHostApi.defaultWifi(),
            FakeBondHostApi.defaultCellular(),
          ],
          bondedDownMbps: 245.5,
          bondedUpMbps: 64.2,
          strategy: 'bonded',
          strategyReason: 'Live combined: 245.5↓ / 64.2↑ Mbps',
          activeServerId: 'in-maa-1',
          activeServerName: 'Chennai',
          activeServerRttMs: 24,
          bondedRttMs: 24,
          bondedLossPercent: 0.2,
          peakDownMbps: 310.0,
          compatibilityMode: false,
        );
        final fake = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: bondedSnap,
        );
        addTearDown(fake.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              bondHostPortProvider.overrideWithValue(fake),
              fakeBondHostApiProvider.overrideWithValue(fake),
              settingsRepositoryProvider.overrideWithValue(
                InMemorySettingsRepository(
                  const AppSettings(onboardingDone: true, coachMarksDone: true),
                ),
              ),
            ],
            child: const NetFuseApp(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pump(const Duration(milliseconds: 900));
        await tester.pump(const Duration(milliseconds: 250));

        // Manual speed test button is removed
        expect(find.text('Test combined speed'), findsNothing);
        expect(find.text('Stop speed test'), findsNothing);

        // 4 stat tiles are visible on connected Home
        expect(find.text('Download'), findsOneWidget);
        expect(find.text('Upload'), findsOneWidget);
        expect(find.text('Latency'), findsOneWidget);
        expect(find.text('Packet loss'), findsOneWidget);

        // Tap "Why?" (already visible below the hero) to open Smart mode sheet on root navigator ABOVE NfTabBar
        await tester.tap(find.text('Why?'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));

        expect(find.text('Smart mode: Bonded'), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);

        // Verify Done button is unobstructed by NfTabBar (on root navigator) and dismisses cleanly
        await tester.tap(find.text('Done'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));

        expect(find.text('Smart mode: Bonded'), findsNothing);
        expect(find.byType(NfTabBar), findsOneWidget);
      },
    );
  });
}
