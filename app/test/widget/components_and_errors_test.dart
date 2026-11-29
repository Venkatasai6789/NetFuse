import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netfuse/core/error/app_failure.dart';
import 'package:netfuse/core/l10n/app_localizations.dart';
import 'package:netfuse/core/theme/theme.dart';
import 'package:netfuse/core/widgets/widgets.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';
import 'package:netfuse/features/errors/error_presentation.dart';
import 'package:netfuse/features/errors/error_presenter_host.dart';
import 'package:netfuse/features/gallery/gallery_screen.dart';

import '../helpers/pump_nf.dart';

void main() {
  group('Primitives, gauges, cards & charts verification (Prompts 4–6)', () {
    testWidgets('No stock Material widgets appear in NetFuse component trees', (tester) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);

      await pumpNf(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                NfAppBar.title(title: 'Test', onBack: () {}),
                NfButton(label: 'Primary', onPressed: () {}),
                NfSwitch(value: true, label: 'Switch', onChanged: (_) {}),
                NfSlider(valueMb: 1000, onChanged: (_) {}),
                NfTextField(controller: ctrl, label: 'Name'),
                NfLinkCard(link: FakeBondHostApi.defaultWifi(), onRoleChanged: (_) {}),
                const NfStatTile(value: '186', unit: 'Mbps', label: 'Download'),
                const NfListRow(title: 'Row', subtitle: 'Caption', showChevron: true),
                NfTabBar(
                  currentIndex: 0,
                  onSelect: (_) {},
                  items: const [
                    NfTabItem(label: 'Home', icon: NfIconData.home, activeIcon: NfIconData.homeFilled),
                    NfTabItem(label: 'Links', icon: NfIconData.links, activeIcon: NfIconData.linksFilled),
                    NfTabItem(label: 'Usage', icon: NfIconData.usage, activeIcon: NfIconData.usageFilled),
                    NfTabItem(label: 'Settings', icon: NfIconData.settings, activeIcon: NfIconData.settingsFilled),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.byType(TextButton), findsNothing);
      expect(find.byType(Switch), findsNothing);
      expect(find.byType(Slider), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(AppBar), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(Card), findsNothing);
      expect(find.byType(ListTile), findsNothing);
      expect(find.byType(Chip), findsNothing);
    });

    test('NfTickRing litTicks equals round(value / peak * tickCount) for all 3 variants', () {
      for (final v in NfTickRingVariant.values) {
        final total = NfTickRing.tickCountFor(v);
        expect(NfTickRing.litCountFor(value: 0, peak: 200, variant: v), 0);
        expect(NfTickRing.litCountFor(value: 100, peak: 200, variant: v), (0.5 * total).round());
        expect(NfTickRing.litCountFor(value: 186, peak: 231, variant: v), ((186 / 231) * total).round());
        expect(NfTickRing.litCountFor(value: 300, peak: 200, variant: v), total);
      }
    });

    test('downsampleMinMax reduces 10,000 points to <=240 while keeping global min & max', () {
      final raw = List<double>.generate(10000, (i) => (i % 137).toDouble());
      raw[1234] = -42.5;
      raw[8765] = 998.75;
      final out = downsampleMinMax(raw);
      expect(out.length, lessThanOrEqualTo(240));
      expect(out.contains(-42.5), isTrue);
      expect(out.contains(998.75), isTrue);
    });

    test('MotionBudget permits at most 2 concurrent regions and delays the 3rd by 60 ms', () {
      final budget = MotionBudget(maxConcurrent: 2);
      expect(budget.acquire('hero-glow'), Duration.zero);
      expect(budget.acquire('tick-ring'), Duration.zero);
      expect(budget.acquire('link-card'), NfMotion.choreographyDelay);
      expect(budget.delayedCount, 1);
      budget.release('tick-ring');
      expect(budget.acquire('link-card'), Duration.zero);
    });

    testWidgets('NfButton loading state locks exact width', (tester) async {
      await pumpNf(
        tester,
        Scaffold(
          body: Center(child: NfButton(key: const Key('btn'), label: 'Connect now', onPressed: () {})),
        ),
      );
      final idleWidth = tester.getSize(find.byKey(const Key('btn'))).width;

      await pumpNf(
        tester,
        Scaffold(
          body: Center(child: NfButton(key: const Key('btn'), label: 'Connect now', loading: true, onPressed: () {})),
        ),
      );
      final loadingWidth = tester.getSize(find.byKey(const Key('btn'))).width;
      expect(loadingWidth, equals(idleWidth));
    });

    testWidgets('NfSlider fires 3 selection haptics when dragged across 300 MB', (tester) async {
      final haptics = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments.toString());
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });

      int? val = 500;
      await pumpNf(
        tester,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: StatefulBuilder(
              builder: (context, setState) => NfSlider(
                key: const Key('budget-slider'),
                valueMb: val,
                minMb: 100,
                maxMb: 1100,
                stepMb: 100,
                allowNoLimit: false,
                onChanged: (v) => setState(() => val = v),
              ),
            ),
          ),
        ),
      );

      final trackFinder = find.byKey(const ValueKey<String>('nf-slider-track'));
      final rect = tester.getRect(trackFinder);
      final gesture = await tester.startGesture(Offset(rect.left + rect.width * 0.4, rect.center.dy));
      await gesture.moveTo(Offset(rect.left + rect.width * 0.5, rect.center.dy));
      await tester.pump();
      await gesture.moveTo(Offset(rect.left + rect.width * 0.6, rect.center.dy));
      await tester.pump();
      await gesture.moveTo(Offset(rect.left + rect.width * 0.7, rect.center.dy));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(val, 800);
      expect(haptics.length, greaterThanOrEqualTo(3));
    });

    testWidgets('NfLinkCard announces canonical TalkBack semantics', (tester) async {
      await pumpNf(
        tester,
        Scaffold(
          body: NfLinkCard(link: FakeBondHostApi.defaultWifi()),
        ),
      );
      expect(
        find.bySemanticsLabel(RegExp('Wi-Fi, ready, 120 down, 18 up, 14 milliseconds')),
        findsOneWidget,
      );
    });

    testWidgets('Gallery renders without overflow on 393x852 and 360x640 at 1.0 and 2.0 text scale', (tester) async {
      for (final frame in [nfFrame393, nfFrame360]) {
        for (final dark in [true, false]) {
          for (final scale in [1.0, 2.0]) {
            await pumpNf(
              tester,
              const GalleryScreen(initialPage: 0),
              size: frame,
              dark: dark,
              textScale: scale,
              disableAnimations: true,
            );
            expect(tester.takeException(), isNull);
          }
        }
      }
    });
  });

  group('Error catalogue & presentation compliance (Prompt 7, FLOW §6.2)', () {
    testWidgets('all 16 codes obey copy rules, zero raw text, and SEC-001 never auto-retries', (tester) async {
      late AppLocalizations l10n;
      await pumpNf(
        tester,
        Builder(
          builder: (context) {
            l10n = AppLocalizations.of(context);
            return const SizedBox.shrink();
          },
        ),
      );

      final forbidden = RegExp(r'\b(Exception|Stack|null|multipath)\b', caseSensitive: false);
      for (final code in allCataloguedErrorCodes) {
        final failure = failureFromCode(code);
        final p = presentFailure(failure, l10n);

        final words = p.title.trim().split(RegExp(r'\s+')).length;
        expect(words, inInclusiveRange(2, 6), reason: 'Title "${p.title}" for $code outside 2–6 words');
        expect(forbidden.hasMatch(p.title), isFalse);
        expect(forbidden.hasMatch(p.message), isFalse);
        expect(p.title.contains(code), isFalse, reason: 'Code $code leaked into title');
        expect(p.message.contains(code), isFalse, reason: 'Code $code leaked into body');

        if (code == 'SEC-001') {
          expect(p.autoRetryAllowed, isFalse);
          expect(p.glow, GlowKind.security);
          expect(glowSpecs[p.glow]!.animated, isFalse);
        }
      }
    });

    test('BannerCooldownTracker enforces 10-minute reappear cap & ErrorLog retains max 50', () {
      var now = DateTime(2026, 11, 29, 12, 0);
      final tracker = BannerCooldownTracker(clock: () => now);
      expect(tracker.canShow('VPN-002'), isTrue);
      tracker.recordDismiss('VPN-002');
      expect(tracker.canShow('VPN-002'), isFalse);
      now = now.add(const Duration(minutes: 9));
      expect(tracker.canShow('VPN-002'), isFalse);
      now = now.add(const Duration(minutes: 2));
      expect(tracker.canShow('VPN-002'), isTrue);

      final log = ErrorLogNotifier();
      for (var i = 0; i < 55; i++) {
        log.record(const ServerBusy());
      }
      expect(log.state.length, 50);
    });
  });
}
