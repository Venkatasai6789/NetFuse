import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netfuse/core/l10n/app_localizations.dart';
import 'package:netfuse/core/router/boot_state.dart';
import 'package:netfuse/core/theme/theme.dart';
import 'package:netfuse/data/bridge/bond_api.g.dart';
import 'package:netfuse/data/bridge/bridge_providers.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';
import 'package:netfuse/data/repositories/repositories.dart';
import 'package:netfuse/features/onboarding/onboarding_screen.dart';

import '../helpers/pump_nf.dart';

const String _evidenceRoot = '../docs/evidence/onboarding-redesign';

Future<void> _precacheOnboardingImages(WidgetTester tester, bool dark) async {
  final ctx = tester.element(find.byType(OnboardingScreen));
  final folder = dark ? 'dark' : 'light';
  const files = [
    'ob00_splash.png',
    'ob01_welcome.png',
    'ob02a_combine.png',
    'ob02b_failover.png',
    'ob02c_smart.png',
    'ob03_privacy.png',
    'ob04_notifications.png',
    'ob05_vpn.png',
    'ob06_keep_running.png',
    'ob07_connections.png',
    'ob08_protect_data.png',
    'ob09_server.png',
    'ob10_selftest.png',
  ];
  await tester.runAsync(() async {
    for (final f in files) {
      await precacheImage(
        AssetImage('assets/images/onboarding/$folder/$f'),
        ctx,
      );
    }
  });
}

Future<void> _snapScreen(WidgetTester tester, String relativePath) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey<String>('ob-capture-root')),
  );
  final image = await boundary.toImage(pixelRatio: 2.0);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File('$_evidenceRoot/$relativePath');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(data!.buffer.asUint8List());
  image.dispose();
}

void main() {
  testWidgets(
    'Redesigned Onboarding captures Dark Obsidian & Light Frost screens with zero overflows',
    (tester) async {
      final layoutErrors = <String>[];

      for (final dark in [true, false]) {
        final themeTag = dark ? 'dark' : 'light';
        for (final step in onboardingStepOrder) {
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = nfFrame393;

          final fake = FakeBondHostApi(
            enableLiveJitter: false,
            stepScale: 0,
            initialSnapshot: step == 'first-connect'
                ? FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded)
                : null,
          );

          await tester.pumpWidget(
            ProviderScope(
              key: ValueKey<String>('ob-$themeTag-$step'),
              overrides: [
                bondHostPortProvider.overrideWithValue(fake),
                fakeBondHostApiProvider.overrideWithValue(fake),
                settingsRepositoryProvider.overrideWithValue(
                  InMemorySettingsRepository(
                    const AppSettings(onboardingDone: false),
                  ),
                ),
              ],
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: NfTheme.frost(),
                darkTheme: NfTheme.obsidian(),
                themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                themeAnimationDuration: Duration.zero,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(disableAnimations: true),
                  child: RepaintBoundary(
                    key: const ValueKey<String>('ob-capture-root'),
                    child: child!,
                  ),
                ),
                home: OnboardingScreen(step: step),
              ),
            ),
          );

          await tester.pump();
          await _precacheOnboardingImages(tester, dark);
          await tester.pump(const Duration(milliseconds: 350));

          if (step == 'self-test') {
            await tester.pump(const Duration(seconds: 2));
          }

          final ex = tester.takeException();
          if (ex != null) {
            layoutErrors.add('$themeTag/$step: $ex');
          }

          await tester.runAsync(
            () => _snapScreen(tester, '$themeTag/${step}_$themeTag.png'),
          );

          // Also capture OB-02 swipe cards 2 & 3
          if (step == 'how-it-works') {
            for (final idx in [1, 2]) {
              await tester.tap(find.text('Next'));
              await tester.pumpAndSettle();
              final swipeEx = tester.takeException();
              if (swipeEx != null) {
                layoutErrors.add('$themeTag/$step-card${idx + 1}: $swipeEx');
              }
              await tester.runAsync(
                () => _snapScreen(tester, '$themeTag/${step}_card${idx + 1}_$themeTag.png'),
              );
            }
          }

          fake.dispose();
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      }

      expect(layoutErrors, isEmpty, reason: layoutErrors.join('\n'));
    },
  );

  testWidgets(
    'Redesigned Onboarding passes 360x640 + 2.0x text scale in Dark and Light with zero overflow',
    (tester) async {
      const stressSteps = ['welcome', 'how-it-works', 'privacy', 'connections', 'protect-data', 'first-connect'];
      for (final dark in [true, false]) {
        for (final step in stressSteps) {
          final fake = FakeBondHostApi(enableLiveJitter: false, stepScale: 0);
          await pumpNf(
            tester,
            OnboardingScreen(step: step),
            size: nfFrame360,
            textScale: 2.0,
            dark: dark,
            disableAnimations: true,
            overrides: [
              bondHostPortProvider.overrideWithValue(fake),
              fakeBondHostApiProvider.overrideWithValue(fake),
              settingsRepositoryProvider.overrideWithValue(
                InMemorySettingsRepository(const AppSettings(onboardingDone: false)),
              ),
            ],
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull, reason: 'Overflow on $step (dark=$dark)');
          fake.dispose();
        }
      }
    },
  );
}
