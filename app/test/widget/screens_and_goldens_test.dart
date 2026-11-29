import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netfuse/core/theme/theme.dart';
import 'package:netfuse/core/widgets/widgets.dart';
import 'package:netfuse/data/bridge/bond_api.g.dart';
import 'package:netfuse/data/bridge/bridge_providers.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';
import 'package:netfuse/data/repositories/repositories.dart';
import 'package:netfuse/features/dashboard/home_screen.dart';
import 'package:netfuse/features/diagnostics/diagnostics_screen.dart';
import 'package:netfuse/features/links/links_screen.dart';
import 'package:netfuse/features/onboarding/onboarding_screen.dart';
import 'package:netfuse/features/settings/settings_screen.dart';
import 'package:netfuse/features/usage/usage_screen.dart';

import '../helpers/pump_nf.dart';

Future<void> _captureScreenPng(
  WidgetTester tester,
  String relativePath,
) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey<String>('capture-root')),
  );
  final image = await boundary.toImage(pixelRatio: 2.0);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File(relativePath);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(data!.buffer.asUint8List());
  image.dispose();
}

List<Override> _testOverrides(FakeBondHostApi fake, {bool onboardingDone = true}) {
  return [
    bondHostPortProvider.overrideWithValue(fake),
    fakeBondHostApiProvider.overrideWithValue(fake),
    settingsRepositoryProvider.overrideWithValue(
      InMemorySettingsRepository(
        AppSettings(onboardingDone: onboardingDone, coachMarksDone: true),
      ),
    ),
  ];
}

Widget _wrapCapture(Widget child, {bool showTabBar = true, int activeTab = 0}) {
  return RepaintBoundary(
    key: const ValueKey<String>('capture-root'),
    child: Builder(
      builder: (context) => DecoratedBox(
        decoration: context.nf.canvasDecoration,
        child: Scaffold(
          backgroundColor: NfColors.transparent,
          body: Stack(
            children: [
              Positioned.fill(child: child),
              if (showTabBar)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: NfTabBar(
                    currentIndex: activeTab,
                    onSelect: (_) {},
                    items: const [
                      NfTabItem(label: 'Home', icon: NfIconData.home, activeIcon: NfIconData.homeFilled),
                      NfTabItem(label: 'Links', icon: NfIconData.links, activeIcon: NfIconData.linksFilled),
                      NfTabItem(label: 'Usage', icon: NfIconData.usage, activeIcon: NfIconData.usageFilled),
                      NfTabItem(label: 'Settings', icon: NfIconData.settings, activeIcon: NfIconData.settingsFilled),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

void main() {
  const evidenceDir = '../docs/evidence/gate-a';

  group('Gate A Visual Evidence & Screen Verification', () {
    testWidgets('Capture Home Bonded in Obsidian (dark) and Frost (light) at 393x852', (tester) async {
      for (final dark in [true, false]) {
        final fake = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded),
        );
        addTearDown(fake.dispose);

        await pumpNf(
          tester,
          _wrapCapture(const HomeScreen(), activeTab: 0),
          dark: dark,
          disableAnimations: true,
          overrides: _testOverrides(fake),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        await tester.runAsync(
          () => _captureScreenPng(
            tester,
            '$evidenceDir/ours-home-bonded-${dark ? 'dark' : 'light'}.png',
          ),
        );
      }
    });

    testWidgets('Capture Home Idle, Degraded, Failed, Links, Usage, Diagnostics, Settings & Onboarding', (tester) async {
      // Home Idle Dark
      final fakeIdle = FakeBondHostApi(enableLiveJitter: false);
      addTearDown(fakeIdle.dispose);
      await pumpNf(
        tester,
        _wrapCapture(const HomeScreen(), activeTab: 0),
        dark: true,
        disableAnimations: true,
        overrides: _testOverrides(fakeIdle),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() => _captureScreenPng(tester, '$evidenceDir/ours-home-idle-dark.png'));

      // Home Degraded Dark
      final fakeDeg = FakeBondHostApi(
        enableLiveJitter: false,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.degraded),
      );
      addTearDown(fakeDeg.dispose);
      await pumpNf(
        tester,
        _wrapCapture(const HomeScreen(), activeTab: 0),
        dark: true,
        disableAnimations: true,
        overrides: _testOverrides(fakeDeg),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() => _captureScreenPng(tester, '$evidenceDir/ours-home-degraded-dark.png'));

      // Home Failed Dark (coral bottom glow — compared against REF-D1 Heart)
      final fakeFailed = FakeBondHostApi(
        enableLiveJitter: false,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.failed),
      );
      addTearDown(fakeFailed.dispose);
      await pumpNf(
        tester,
        _wrapCapture(const HomeScreen(), activeTab: 0),
        dark: true,
        disableAnimations: true,
        overrides: _testOverrides(fakeFailed),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() => _captureScreenPng(tester, '$evidenceDir/ours-home-failed-dark.png'));

      // Links Dark & Light
      for (final dark in [true, false]) {
        final fakeLinks = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded),
        );
        addTearDown(fakeLinks.dispose);
        await pumpNf(
          tester,
          _wrapCapture(const LinksScreen(), activeTab: 1),
          dark: dark,
          disableAnimations: true,
          overrides: _testOverrides(fakeLinks),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        await tester.runAsync(
          () => _captureScreenPng(tester, '$evidenceDir/ours-links-${dark ? 'dark' : 'light'}.png'),
        );
      }

      // Usage Dark & Light
      for (final dark in [true, false]) {
        final fakeUsage = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded),
        );
        addTearDown(fakeUsage.dispose);
        await pumpNf(
          tester,
          _wrapCapture(const UsageScreen(), activeTab: 2),
          dark: dark,
          disableAnimations: true,
          overrides: _testOverrides(fakeUsage),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        await tester.runAsync(
          () => _captureScreenPng(tester, '$evidenceDir/ours-usage-${dark ? 'dark' : 'light'}.png'),
        );
      }

      // Link Detail Dark & Light
      for (final dark in [true, false]) {
        final fakeDet = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded),
        );
        addTearDown(fakeDet.dispose);
        await pumpNf(
          tester,
          _wrapCapture(const LinkDetailScreen(linkId: 'wifi-1'), showTabBar: false),
          dark: dark,
          disableAnimations: true,
          overrides: _testOverrides(fakeDet),
        );
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        await tester.runAsync(
          () => _captureScreenPng(tester, '$evidenceDir/ours-link-detail-${dark ? 'dark' : 'light'}.png'),
        );
      }

      // Diagnostics & Settings & Onboarding Welcome Dark
      final fakeDiag = FakeBondHostApi(
        enableLiveJitter: false,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded),
      );
      addTearDown(fakeDiag.dispose);
      await pumpNf(
        tester,
        _wrapCapture(const DiagnosticsScreen(), showTabBar: false),
        dark: true,
        disableAnimations: true,
        overrides: _testOverrides(fakeDiag),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() => _captureScreenPng(tester, '$evidenceDir/ours-diagnostics-dark.png'));

      for (final dark in [true, false]) {
        await pumpNf(
          tester,
          _wrapCapture(const SettingsScreen(), activeTab: 3),
          dark: dark,
          disableAnimations: true,
          overrides: _testOverrides(fakeDiag),
        );
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(
          () => _captureScreenPng(
            tester,
            '$evidenceDir/ours-settings-${dark ? 'dark' : 'light'}.png',
          ),
        );
      }

      await pumpNf(
        tester,
        _wrapCapture(const OnboardingScreen(step: 'welcome'), showTabBar: false),
        dark: true,
        disableAnimations: true,
        overrides: _testOverrides(fakeDiag, onboardingDone: false),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() => _captureScreenPng(tester, '$evidenceDir/ours-ob-welcome-dark.png'));
    });

    testWidgets('Adaptive & Text Scale 2.0 + Real-Data Resilience (Prompt 14 & 20)', (tester) async {
      // 32-char Wi-Fi name, emoji & RTL name, 1200 Mbps, 0 Mbps, 100% loss, 6 links
      final extremeLinks = [
        FakeBondHostApi.defaultWifi(
          id: 'w1',
          displayName: 'VeryLongCorporateGuestWiFi5GHzNet',
          down: 999.9,
          up: 245.5,
          rtt: 4,
          loss: 0.0,
        ),
        FakeBondHostApi.defaultCellular(
          id: 'c1',
          displayName: 'شبكة الجوال 5G · Jio True5G Ultra',
          down: 200.1,
          up: 44.0,
          rtt: 185,
          loss: 100.0,
          state: 'lost',
        ),
        FakeBondHostApi.defaultEthernet(id: 'e1', down: 0, up: 0, rtt: 0, loss: 0),
        FakeBondHostApi.defaultBluetooth(id: 'b1'),
      ];
      final extremeSnap = TunnelSnapshot(
        phase: TunnelPhase.bonded,
        links: extremeLinks,
        bondedDownMbps: 1200.0,
        bondedUpMbps: 289.5,
        strategy: 'bonded',
        strategyReason: 'Four simultaneous links active.',
        activeError: null,
        activeServerId: 'in-maa-1',
        activeServerName: 'Chennai',
        activeServerRttMs: 18,
        bondedRttMs: 9,
        bondedLossPercent: 12.5,
        peakDownMbps: 1200.0,
        sessionStartedAtMs: 0,
        smartModePausedUntilMs: null,
        compatibilityMode: true,
      );

      for (final frame in [nfFrame360, nfFrame393]) {
        for (final scale in [1.0, 2.0]) {
          final fake = FakeBondHostApi(
            enableLiveJitter: false,
            initialSnapshot: extremeSnap,
          );
          addTearDown(fake.dispose);
          await pumpNf(
            tester,
            _wrapCapture(const HomeScreen(), activeTab: 0),
            size: frame,
            dark: true,
            textScale: scale,
            disableAnimations: true,
            overrides: _testOverrides(fake),
          );
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull);
        }
      }
    });
  });
}
