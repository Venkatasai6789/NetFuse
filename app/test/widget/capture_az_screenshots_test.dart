import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netfuse/core/l10n/app_localizations.dart';
import 'package:netfuse/core/theme/theme.dart';
import 'package:netfuse/core/widgets/widgets.dart';
import 'package:netfuse/data/bridge/bond_api.g.dart';
import 'package:netfuse/data/bridge/bridge_providers.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';
import 'package:netfuse/data/repositories/repositories.dart';
import 'package:netfuse/features/dashboard/home_screen.dart';
import 'package:netfuse/features/diagnostics/diagnostics_screen.dart';
import 'package:netfuse/features/errors/error_center_screen.dart';
import 'package:netfuse/features/gallery/gallery_screen.dart';
import 'package:netfuse/features/links/links_screen.dart';
import 'package:netfuse/features/onboarding/onboarding_screen.dart';
import 'package:netfuse/features/settings/settings_screen.dart';
import 'package:netfuse/features/usage/usage_screen.dart';

import '../helpers/pump_nf.dart';

const String _captureDir = String.fromEnvironment(
  'CAPTURE_DIR',
  defaultValue: '../docs/evidence/screenshots-after',
);

Future<void> _settleFrames(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _snap(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey<String>('capture-root')),
  );
  final image = await boundary.toImage(pixelRatio: 2.0);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File('$_captureDir/$name');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(data!.buffer.asUint8List());
  image.dispose();
}

List<Override> _overrides(
  FakeBondHostApi fake, {
  bool onboardingDone = true,
  bool coachMarksDone = true,
  bool cellularBudgetPrompted = false,
}) {
  return [
    bondHostPortProvider.overrideWithValue(fake),
    fakeBondHostApiProvider.overrideWithValue(fake),
    settingsRepositoryProvider.overrideWithValue(
      InMemorySettingsRepository(
        AppSettings(
          onboardingDone: onboardingDone,
          coachMarksDone: coachMarksDone,
          cellularBudgetPrompted: cellularBudgetPrompted,
        ),
      ),
    ),
  ];
}

Future<void> _pumpFramed(
  WidgetTester tester,
  Widget child, {
  required List<Override> overrides,
  bool dark = true,
  bool showTabBar = true,
  int activeTab = 0,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = nfFrame393;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      key: ValueKey<String>('cap-$dark-$activeTab-$showTabBar-${child.runtimeType}'),
      overrides: overrides,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: NfTheme.frost(),
        darkTheme: NfTheme.obsidian(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        themeAnimationDuration: Duration.zero,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, appChild) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(disableAnimations: true),
            child: RepaintBoundary(
              key: const ValueKey<String>('capture-root'),
              child: appChild!,
            ),
          );
        },
        home: Builder(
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
                          NfTabItem(
                            label: 'Home',
                            icon: NfIconData.home,
                            activeIcon: NfIconData.homeFilled,
                          ),
                          NfTabItem(
                            label: 'Links',
                            icon: NfIconData.links,
                            activeIcon: NfIconData.linksFilled,
                          ),
                          NfTabItem(
                            label: 'Usage',
                            icon: NfIconData.usage,
                            activeIcon: NfIconData.usageFilled,
                          ),
                          NfTabItem(
                            label: 'Settings',
                            icon: NfIconData.settings,
                            activeIcon: NfIconData.settingsFilled,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('A-Z Full Screen & Interaction Screenshot Suite', (tester) async {
    final layoutErrors = <String>[];
    void drainErr(String label) {
      final ex = tester.takeException();
      if (ex != null) {
        layoutErrors.add('$label: $ex');
      }
    }

    // 02-12: Onboarding A-Z
    final obSteps = [
      ('02_ob_01_welcome.png', 'welcome'),
      ('03_ob_02_how_it_works.png', 'how-it-works'),
      ('04_ob_03_privacy.png', 'privacy'),
      ('05_ob_04_notifications.png', 'notifications'),
      ('06_ob_05_vpn.png', 'vpn'),
      ('07_ob_06_keep_running.png', 'keep-running'),
      ('08_ob_07_connections.png', 'connections'),
      ('09_ob_08_protect_data.png', 'protect-data'),
      ('10_ob_09_server.png', 'server'),
      ('11_ob_10_self_test.png', 'self-test'),
      ('12_ob_11_first_connect.png', 'first-connect'),
    ];
    for (final (file, step) in obSteps) {
      final fake = FakeBondHostApi(enableLiveJitter: false, stepScale: 0);
      await _pumpFramed(
        tester,
        OnboardingScreen(step: step),
        overrides: _overrides(fake, onboardingDone: false),
        showTabBar: false,
      );
      await tester.pump(const Duration(milliseconds: 300));
      drainErr(file);
      await tester.runAsync(() => _snap(tester, file));
      fake.dispose();
    }

    // 13-22: Home S-10 + Interactions (live telemetry seeded into series)
    {
      final fakeIdle = FakeBondHostApi(enableLiveJitter: false, stepScale: 0);
      await _pumpFramed(
        tester,
        const HomeScreen(),
        overrides: _overrides(fakeIdle),
        activeTab: 0,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('13_home_idle');
      await tester.runAsync(() => _snap(tester, '13_home_idle.png'));

      final fakeDisc = FakeBondHostApi(
        enableLiveJitter: false,
        stepScale: 0,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.discoveringLinks),
      );
      await _pumpFramed(
        tester,
        const HomeScreen(),
        overrides: _overrides(fakeDisc),
        activeTab: 0,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('14_home_discovering');
      await tester.runAsync(() => _snap(tester, '14_home_discovering.png'));

      final fakeBonded = FakeBondHostApi(
        enableLiveJitter: false,
        stepScale: 0,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded),
      );
      await _pumpFramed(
        tester,
        const HomeScreen(),
        overrides: _overrides(fakeBonded),
        activeTab: 0,
      );
      await tester.pump(const Duration(milliseconds: 150));
      drainErr('15_home_bonded_dark');
      await tester.runAsync(() => _snap(tester, '15_home_bonded_dark.png'));

      // Tap Download stat tile -> Live Chart Sheet
      final dlFinder = find.text('Download');
      if (dlFinder.evaluate().isNotEmpty) {
        await tester.ensureVisible(dlFinder.first);
        await tester.tap(dlFinder.first);
        await _settleFrames(tester);
        drainErr('17_home_tile_chart_sheet');
        await tester.runAsync(() => _snap(tester, '17_home_tile_chart_sheet.png'));
        final closeBtn = find.text('Close');
        if (closeBtn.evaluate().isNotEmpty) {
          await tester.tap(closeBtn.last);
          await _settleFrames(tester);
        }
      }

      // Tap Why? pill/button -> Smart Mode Sheet
      final whyFinder = find.text('Why?');
      if (whyFinder.evaluate().isNotEmpty) {
        await Scrollable.ensureVisible(
          tester.element(whyFinder.first),
          alignment: 0.45,
        );
        await tester.pump();
        await tester.tap(whyFinder.first);
        await _settleFrames(tester);
        drainErr('18_home_why_smart_sheet');
        await tester.runAsync(() => _snap(tester, '18_home_why_smart_sheet.png'));
        final doneBtn = find.text('Done');
        if (doneBtn.evaluate().isNotEmpty) {
          await tester.tap(doneBtn.last);
          await _settleFrames(tester);
        }
      }

      // Light mode bonded
      await _pumpFramed(
        tester,
        const HomeScreen(),
        overrides: _overrides(fakeBonded),
        dark: false,
        activeTab: 0,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('19_home_bonded_light');
      await tester.runAsync(() => _snap(tester, '19_home_bonded_light.png'));

      // Degraded & Failed
      final fakeDeg = FakeBondHostApi(
        enableLiveJitter: false,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.degraded),
      );
      await _pumpFramed(
        tester,
        const HomeScreen(),
        overrides: _overrides(fakeDeg),
        activeTab: 0,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('20_home_degraded');
      await tester.runAsync(() => _snap(tester, '20_home_degraded.png'));

      final fakeFailed = FakeBondHostApi(
        enableLiveJitter: false,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.failed),
      );
      await _pumpFramed(
        tester,
        const HomeScreen(),
        overrides: _overrides(fakeFailed),
        activeTab: 0,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('21_home_failed');
      await tester.runAsync(() => _snap(tester, '21_home_failed.png'));

      // Real connect + disconnect -> Session Summary S-11
      await fakeBonded.connect('in-maa-1');
      await fakeBonded.disconnect();
      await _pumpFramed(
        tester,
        const SessionSummaryScreen(),
        overrides: _overrides(fakeBonded),
        showTabBar: false,
      );
      await tester.pump(const Duration(milliseconds: 150));
      drainErr('22_session_summary');
      await tester.runAsync(() => _snap(tester, '22_session_summary.png'));

      fakeIdle.dispose();
      fakeDisc.dispose();
      fakeBonded.dispose();
      fakeDeg.dispose();
      fakeFailed.dispose();
    }

    // 23-29: Links S-20..S-22 + Expand + Add Sheet
    {
      final fakeLinks = FakeBondHostApi(
        enableLiveJitter: false,
        stepScale: 0,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded),
      );
      await _pumpFramed(
        tester,
        const LinksScreen(),
        overrides: _overrides(fakeLinks),
        activeTab: 1,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('23_links_default');
      await tester.runAsync(() => _snap(tester, '23_links_default.png'));

      // Tap card to expand drawer cleanly (now tapping card title triggers onTap = expand!)
      final wifiTitle = find.text('Home Wi-Fi 5 GHz');
      if (wifiTitle.evaluate().isNotEmpty) {
        await tester.tap(wifiTitle.first);
        await _settleFrames(tester);
        drainErr('24_links_expanded');
        await tester.runAsync(() => _snap(tester, '24_links_expanded.png'));
      }

      // Tap "+" Add connection button -> Sheet
      final addBtn = find.bySemanticsLabel('Add a connection');
      if (addBtn.evaluate().isNotEmpty) {
        await tester.tap(addBtn.first);
        await _settleFrames(tester);
        drainErr('25_links_add_sheet');
        await tester.runAsync(() => _snap(tester, '25_links_add_sheet.png'));
        final usbRow = find.text('USB Ethernet');
        if (usbRow.evaluate().isNotEmpty) {
          await tester.tap(usbRow.first);
          await _settleFrames(tester);
          drainErr('26_links_usb_added');
          await tester.runAsync(() => _snap(tester, '26_links_usb_added.png'));
        }
      }

      await _pumpFramed(
        tester,
        const LinksScreen(),
        overrides: _overrides(fakeLinks),
        dark: false,
        activeTab: 1,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('27_links_light');
      await tester.runAsync(() => _snap(tester, '27_links_light.png'));

      await _pumpFramed(
        tester,
        const LinkDetailScreen(linkId: 'wifi-1'),
        overrides: _overrides(fakeLinks),
        showTabBar: false,
      );
      await tester.pump(const Duration(milliseconds: 150));
      drainErr('28_link_detail_dark');
      await tester.runAsync(() => _snap(tester, '28_link_detail_dark.png'));
      fakeLinks.dispose();
    }

    // 30-34: Usage S-30..S-31
    {
      final fakeUsage = FakeBondHostApi(
        enableLiveJitter: false,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded),
      );
      await _pumpFramed(
        tester,
        const UsageScreen(),
        overrides: _overrides(fakeUsage),
        activeTab: 2,
      );
      await tester.pump(const Duration(milliseconds: 150));
      drainErr('30_usage_7day_dark');
      await tester.runAsync(() => _snap(tester, '30_usage_7day_dark.png'));

      await _pumpFramed(
        tester,
        const UsageScreen(),
        overrides: _overrides(fakeUsage),
        dark: false,
        activeTab: 2,
      );
      await tester.pump(const Duration(milliseconds: 150));
      drainErr('33_usage_light');
      await tester.runAsync(() => _snap(tester, '33_usage_light.png'));

      final todayIso = UsageLedgerNotifier.isoDay(DateTime.now());
      await _pumpFramed(
        tester,
        DayDetailScreen(isoDay: todayIso),
        overrides: _overrides(fakeUsage),
        showTabBar: false,
      );
      await tester.pump(const Duration(milliseconds: 150));
      drainErr('34_usage_day_detail');
      await tester.runAsync(() => _snap(tester, '34_usage_day_detail.png'));
      fakeUsage.dispose();
    }

    // 35-37: Diagnostics S-40..S-41
    {
      final fakeDiag = FakeBondHostApi(
        enableLiveJitter: false,
        stepScale: 0,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded),
      );
      await _pumpFramed(
        tester,
        const DiagnosticsScreen(),
        overrides: _overrides(fakeDiag),
        showTabBar: false,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('35_diag_ready');
      await tester.runAsync(() => _snap(tester, '35_diag_ready.png'));

      final runBtn = find.text('Run self-test');
      if (runBtn.evaluate().isNotEmpty) {
        await tester.tap(runBtn.first);
        await _settleFrames(tester);
        drainErr('36_diag_complete');
        await tester.runAsync(() => _snap(tester, '36_diag_complete.png'));
      }

      await _pumpFramed(
        tester,
        const SendDiagnosticsScreen(),
        overrides: _overrides(fakeDiag),
        showTabBar: false,
      );
      await tester.pump(const Duration(milliseconds: 200));
      drainErr('37_diag_send');
      await tester.runAsync(() => _snap(tester, '37_diag_send.png'));
      fakeDiag.dispose();
    }

    // 38-45: Settings S-50..S-57
    {
      final fakeSet = FakeBondHostApi(
        enableLiveJitter: false,
        initialSnapshot: FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded),
      );
      final settingsPages = [
        ('38_settings_root.png', const SettingsScreen(), true),
        ('39_settings_region.png', const ServerRegionScreen(), false),
        ('40_settings_failure_mode.png', const FailureModeScreen(), false),
        ('41_settings_keep_running.png', const KeepRunningScreen(), false),
        ('42_settings_appearance.png', const AppearanceScreen(), false),
        ('43_settings_privacy.png', const PrivacyScreen(), false),
        ('44_settings_device.png', const DeviceAccountScreen(), false),
        ('45_settings_about.png', const AboutScreen(), false),
      ];
      for (final (file, page, tabBar) in settingsPages) {
        await _pumpFramed(
          tester,
          page,
          overrides: _overrides(fakeSet),
          showTabBar: tabBar,
          activeTab: 3,
        );
        await tester.pump(const Duration(milliseconds: 200));
        drainErr(file);
        await tester.runAsync(() => _snap(tester, file));
      }
      fakeSet.dispose();
    }

    // 46-50: Errors & Recovery & Gallery
    {
      final fakeErr = FakeBondHostApi(enableLiveJitter: false);
      await _pumpFramed(
        tester,
        const ErrorCenterScreen(),
        overrides: _overrides(fakeErr),
        showTabBar: false,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('46_errors_empty');
      await tester.runAsync(() => _snap(tester, '46_errors_empty.png'));

      await _pumpFramed(
        tester,
        const RecoveryScreen(kind: 'killed'),
        overrides: _overrides(fakeErr),
        showTabBar: false,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('48_recovery_killed');
      await tester.runAsync(() => _snap(tester, '48_recovery_killed.png'));

      await _pumpFramed(
        tester,
        const RecoveryScreen(kind: 'crash'),
        overrides: _overrides(fakeErr),
        showTabBar: false,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('49_recovery_crash');
      await tester.runAsync(() => _snap(tester, '49_recovery_crash.png'));

      await _pumpFramed(
        tester,
        const GalleryScreen(initialPage: 3),
        overrides: _overrides(fakeErr),
        showTabBar: false,
      );
      await tester.pump(const Duration(milliseconds: 100));
      drainErr('50_gallery_cards');
      await tester.runAsync(() => _snap(tester, '50_gallery_cards.png'));
      fakeErr.dispose();
    }

    final report = File('$_captureDir/_layout_audit.txt');
    report.parent.createSync(recursive: true);
    report.writeAsStringSync(
      layoutErrors.isEmpty
          ? 'ZERO layout/overflow exceptions during capture.\n'
          : 'Layout/exception findings:\n${layoutErrors.join('\n')}\n',
    );
  });
}
