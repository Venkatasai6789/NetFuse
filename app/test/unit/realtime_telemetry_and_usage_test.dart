import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netfuse/core/theme/theme.dart';
import 'package:netfuse/core/widgets/widgets.dart';
import 'package:netfuse/data/bridge/bond_api.g.dart';
import 'package:netfuse/data/bridge/bridge_providers.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';
import 'package:netfuse/data/diagnostics/diagnostics_sync_service.dart';
import 'package:netfuse/data/repositories/repositories.dart';
import 'package:netfuse/features/dashboard/home_screen.dart';
import 'package:netfuse/features/diagnostics/diagnostics_screen.dart';
import 'package:netfuse/features/links/links_screen.dart';
import 'package:netfuse/features/usage/usage_screen.dart';

import '../helpers/pump_nf.dart';

void main() {
  group('Real-time speed & per-network usage regression tests', () {
    test(
      'formatLiveSpeed formats 0, Kbps, <100 Mbps, and >=100 Mbps cleanly',
      () {
        expect(formatLiveSpeed(0), (value: '0', unit: 'Mbps'));
        expect(formatLiveSpeed(0.0004), (value: '0', unit: 'Mbps'));
        expect(formatLiveSpeed(0.42), (value: '420', unit: 'Kbps'));
        expect(formatLiveSpeed(4.86), (value: '4.9', unit: 'Mbps'));
        expect(formatLiveSpeed(46.72), (value: '46.7', unit: 'Mbps'));
        expect(formatLiveSpeed(342.4), (value: '342', unit: 'Mbps'));
      },
    );

    test('formatBytesCompact & formatBytesSplit preserve KB/MB/GB real-time resolution', () {
      expect(formatBytesCompact(0), '0 KB');
      expect(formatBytesCompact(768), '768 B');
      expect(formatBytesCompact(348 * 1024), '348 KB');
      expect(formatBytesCompact((3.45 * 1024 * 1024).round()), '3.45 MB');
      expect(formatBytesCompact((42.6 * 1024 * 1024).round()), '42.6 MB');
      expect(
        formatBytesCompact((1.42 * 1024 * 1024 * 1024).round()),
        '1.42 GB',
      );

      expect(formatBytesSplit(348 * 1024), (value: '348', unit: 'KB'));
      expect(formatBytesSplit((42.6 * 1024 * 1024).round()), (
        value: '42.6',
        unit: 'MB',
      ));
    });

    test('UsageLedgerNotifier records sub-512KB live updates with zero synthetic seed and hydrates history', () {
      final ledger = UsageLedgerNotifier();

      // Zero fake data initially
      expect(ledger.todayTotalBytes(), 0);
      expect(ledger.totalBytesForDays(30), 0);
      expect(ledger.buildDays(7).every((d) => d.totalGb == 0), isTrue);

      // Hydrate persisted historical day
      final yesterday = DateTime.now().subtract(const Duration(days: 1));
      final yIso = UsageLedgerNotifier.isoDay(yesterday);
      ledger.hydrateFromHistory({
        yIso: (
          wifiBytes: 120 * 1024 * 1024,
          cellularBytes: 18 * 1024 * 1024,
          ethernetBytes: 0,
          bluetoothBytes: 0,
        ),
      });
      expect(ledger.totalBytesForDays(7), 138 * 1024 * 1024);

      // Record small real-time snapshot update (< 512 KB) — must reflect immediately!
      final snap = TunnelSnapshot(
        phase: TunnelPhase.bonded,
        links: [
          FakeBondHostApi.defaultWifi(bytesUsedToday: 180 * 1024),
          FakeBondHostApi.defaultCellular(bytesUsedToday: 64 * 1024),
        ],
        bondedDownMbps: 14.2,
        bondedUpMbps: 3.1,
        strategy: 'bonded',
        bondedRttMs: 22,
        bondedLossPercent: 0,
        peakDownMbps: 14.2,
        compatibilityMode: false,
      );
      ledger.recordFromSnapshot(snap);

      expect(ledger.todayTotalBytes(), 244 * 1024);
      expect(ledger.totalBytesForDays(7), 138 * 1024 * 1024 + 244 * 1024);
    });

    testWidgets(
      'HomeScreen hero locks Download axis against outer-ring taps and toggles on axis pill tap',
      (tester) async {
        final snap = TunnelSnapshot(
          phase: TunnelPhase.bonded,
          links: [
            FakeBondHostApi.defaultWifi(
              down: 120.0,
              up: 15.4,
              bytesUsedToday: 45 * 1024 * 1024,
            ),
            FakeBondHostApi.defaultCellular(
              role: LinkRole.aggregate,
              down: 80.0,
              up: 10.2,
              bytesUsedToday: 12 * 1024 * 1024,
            ),
          ],
          bondedDownMbps: 200.0,
          bondedUpMbps: 25.6,
          strategy: 'bonded',
          strategyReason:
              'Combining 2 active connections · live real-time telemetry.',
          activeServerId: 'in-bom-1',
          activeServerName: 'Mumbai',
          activeServerRttMs: 22,
          bondedRttMs: 22,
          bondedLossPercent: 0.0,
          peakDownMbps: 240.0,
          compatibilityMode: false,
        );
        final fake = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: snap,
        );
        addTearDown(fake.dispose);

        await pumpNf(
          tester,
          const Scaffold(body: HomeScreen()),
          dark: true,
          disableAnimations: true,
          overrides: [
            bondHostPortProvider.overrideWithValue(fake),
            fakeBondHostApiProvider.overrideWithValue(fake),
            settingsRepositoryProvider.overrideWithValue(
              InMemorySettingsRepository(
                const AppSettings(onboardingDone: true, coachMarksDone: true),
              ),
            ),
          ],
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Defaults to Download with companion Upload readout
        expect(find.text('↓ Mbps down'), findsOneWidget);
        expect(find.text('↑ 25.6 Mbps up'), findsOneWidget);
        expect(find.text('45.0 MB today'), findsOneWidget);
        expect(find.text('12.0 MB today'), findsOneWidget);

        // Tapping top of outer tick ring must NOT flip axis accidentally
        final ringRect = tester.getRect(find.byType(NfTickRing));
        await tester.tapAt(Offset(ringRect.center.dx, ringRect.top + 8));
        await tester.pump();
        expect(find.text('↓ Mbps down'), findsOneWidget);

        // Tapping the explicit axis pill flips cleanly to Upload & shows Download companion
        await tester.tap(find.text('↓ Mbps down'));
        await tester.pump();
        expect(find.text('↑ Mbps up'), findsOneWidget);
        expect(find.text('↓ 200 Mbps down'), findsOneWidget);
      },
    );

    testWidgets(
      'UsageScreen shows real-time KB/MB per-connection breakdown with zero fake data',
      (tester) async {
        final snap = TunnelSnapshot(
          phase: TunnelPhase.bonded,
          links: [
            FakeBondHostApi.defaultWifi(
              down: 18.4,
              up: 4.2,
              bytesUsedToday: 640 * 1024,
            ),
            FakeBondHostApi.defaultCellular(
              role: LinkRole.aggregate,
              down: 0.5,
              up: 0.2,
              bytesUsedToday: 128 * 1024,
            ),
          ],
          bondedDownMbps: 18.9,
          bondedUpMbps: 4.4,
          strategy: 'bonded',
          bondedRttMs: 24,
          bondedLossPercent: 0.0,
          peakDownMbps: 24.0,
          compatibilityMode: false,
        );
        final fake = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: snap,
        );
        addTearDown(fake.dispose);

        await pumpNf(
          tester,
          const Scaffold(body: UsageScreen()),
          dark: true,
          disableAnimations: true,
          overrides: [
            bondHostPortProvider.overrideWithValue(fake),
            fakeBondHostApiProvider.overrideWithValue(fake),
            settingsRepositoryProvider.overrideWithValue(
              InMemorySettingsRepository(
                const AppSettings(onboardingDone: true, coachMarksDone: true),
              ),
            ),
          ],
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Live usage by connection'), findsOneWidget);
        expect(find.text('640 KB'), findsOneWidget);
        expect(find.text('128 KB'), findsAtLeastNWidgets(1));
        expect(find.text('↓ 18.4 Mbps · ↑ 4.2 Mbps'), findsOneWidget);
        expect(find.text('↓ 500 Kbps · ↑ 200 Kbps'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'LinkDetailScreen saves increased budget, avoids nav overlap, and removes sleep markers',
      (tester) async {
        final snap = TunnelSnapshot(
          phase: TunnelPhase.idle,
          links: [
            FakeBondHostApi.defaultCellular(
              role: LinkRole.backupOnly,
              down: 0.08,
              up: 0.05,
              budgetMb: 1000,
              bytesUsedToday: 256 * 1024,
            ),
          ],
          bondedDownMbps: 0.08,
          bondedUpMbps: 0.05,
          strategy: 'direct',
          bondedRttMs: 42,
          bondedLossPercent: 0.0,
          peakDownMbps: 10.0,
          compatibilityMode: false,
        );
        final fake = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: snap,
        );
        addTearDown(fake.dispose);

        await pumpNf(
          tester,
          const LinkDetailScreen(linkId: 'cell-1'),
          dark: true,
          disableAnimations: true,
          overrides: [
            bondHostPortProvider.overrideWithValue(fake),
            fakeBondHostApiProvider.overrideWithValue(fake),
            settingsRepositoryProvider.overrideWithValue(
              InMemorySettingsRepository(
                const AppSettings(onboardingDone: true, coachMarksDone: true),
              ),
            ),
          ],
        );
        await tester.pump(const Duration(milliseconds: 50));

        // Live hero + 2x2 bento grid + Y-axis rail + bottom nav clearance >= 152 dp
        expect(find.text('Kbps down'), findsOneWidget);
        expect(find.byType(NfStatTile), findsNWidgets(4));
        expect(find.text('Download'), findsAtLeastNWidgets(1));
        expect(find.text('80'), findsAtLeastNWidgets(1));
        expect(find.text('Kbps'), findsAtLeastNWidgets(1));
        expect(find.text('Connection stability'), findsOneWidget);
        expect(find.text('Offline'), findsOneWidget);
        expect(find.text('Bonded'), findsOneWidget);
        final scrollView = tester.widget<SingleChildScrollView>(
          find.byType(SingleChildScrollView),
        );
        final pad = scrollView.padding! as EdgeInsets;
        expect(
          pad.bottom,
          greaterThanOrEqualTo(NfSpace.scrollBottomClearance + NfSpace.s32),
        );

        // Tapping the "5 GB" budget preset saves to the bridge and updates status immediately
        await tester.ensureVisible(find.text('5 GB'));
        await tester.tap(find.text('5 GB'));
        await tester.pump(const Duration(milliseconds: 60));
        expect(
          (await fake.currentSnapshot()).links
              .whereType<LinkSnapshot>()
              .first
              .budgetMb,
          5000,
        );
        expect(find.text('Saved · 5 GB'), findsOneWidget);

        // Tapping "No limit" preset clears budgetMb to null
        await tester.tap(find.text('No limit').last);
        await tester.pump(const Duration(milliseconds: 60));
        expect(
          (await fake.currentSnapshot()).links
              .whereType<LinkSnapshot>()
              .first
              .budgetMb,
          isNull,
        );
        expect(find.text('Saved · No limit'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'LinkDetailScreen at 360dp with 12 state segments & No limit has zero overflow',
      (tester) async {
        final snap = TunnelSnapshot(
          phase: TunnelPhase.idle,
          links: [
            FakeBondHostApi.defaultCellular(
              role: LinkRole.aggregate,
              down: 0.013,
              up: 0.021,
              budgetMb: null,
              bytesUsedToday: 43800 * 1024 * 1024,
            ),
          ],
          bondedDownMbps: 0.013,
          bondedUpMbps: 0.021,
          strategy: 'direct',
          bondedRttMs: 33,
          bondedLossPercent: 0.0,
          peakDownMbps: 10.0,
          compatibilityMode: false,
        );
        final fake = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: snap,
        );
        addTearDown(fake.dispose);

        final historyRepo = _TwelveStateHistoryRepo();
        await pumpNf(
          tester,
          const LinkDetailScreen(linkId: 'cell-1'),
          dark: true,
          size: const Size(360, 786),
          disableAnimations: true,
          overrides: [
            bondHostPortProvider.overrideWithValue(fake),
            fakeBondHostApiProvider.overrideWithValue(fake),
            linkHistoryRepositoryProvider.overrideWithValue(historyRepo),
            settingsRepositoryProvider.overrideWithValue(
              InMemorySettingsRepository(
                const AppSettings(onboardingDone: true, coachMarksDone: true),
              ),
            ),
          ],
        );
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SendDiagnosticsScreen includes redacted AppDiagnosticsBuffer errors in preview',
      (tester) async {
        final fake = FakeBondHostApi(enableLiveJitter: false);
        addTearDown(fake.dispose);

        AppDiagnosticsBuffer.clear();
        AppDiagnosticsBuffer.recordError(
          'FLUTTER_ERROR',
          'Sample error from 192.168.31.114',
        );
        addTearDown(AppDiagnosticsBuffer.clear);
        await pumpNf(
          tester,
          const SendDiagnosticsScreen(),
          dark: true,
          size: const Size(360, 786),
          disableAnimations: true,
          overrides: [
            bondHostPortProvider.overrideWithValue(fake),
            fakeBondHostApiProvider.overrideWithValue(fake),
            settingsRepositoryProvider.overrideWithValue(
              InMemorySettingsRepository(
                const AppSettings(onboardingDone: true, coachMarksDone: true),
              ),
            ),
          ],
        );
        await tester.pump(const Duration(milliseconds: 80));
        final preview = tester.widget<SelectableText>(
          find.byKey(const ValueKey<String>('redacted-preview')),
        );
        expect(preview.data, contains('App errors:'));
        expect(preview.data, contains('FLUTTER_ERROR: Sample error from [ip]'));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Redesigned LinkDetailScreen passes Dark/Light at 393dp & 360dp and 1.0/2.0 text scale with zero overflow',
      (tester) async {
        final snap = TunnelSnapshot(
          phase: TunnelPhase.bonded,
          links: [
            FakeBondHostApi.defaultWifi(
              down: 186.4,
              up: 42.1,
              rtt: 14,
              loss: 0.2,
            ),
            FakeBondHostApi.defaultCellular(
              role: LinkRole.aggregate,
              down: 64.2,
              up: 18.5,
              rtt: 28,
              loss: 0.4,
              budgetMb: 2000,
              bytesUsedToday: 620 * 1024 * 1024,
            ),
          ],
          bondedDownMbps: 250.6,
          bondedUpMbps: 60.6,
          strategy: 'bonded',
          bondedRttMs: 14,
          bondedLossPercent: 0.2,
          peakDownMbps: 260.0,
          compatibilityMode: false,
        );
        final fake = FakeBondHostApi(
          enableLiveJitter: false,
          initialSnapshot: snap,
        );
        addTearDown(fake.dispose);

        for (final frame in [nfFrame393, nfFrame360]) {
          for (final dark in [true, false]) {
            for (final scale in [1.0, 2.0]) {
              await pumpNf(
                tester,
                const LinkDetailScreen(linkId: 'cell-1'),
                size: frame,
                dark: dark,
                textScale: scale,
                disableAnimations: true,
                overrides: [
                  bondHostPortProvider.overrideWithValue(fake),
                  fakeBondHostApiProvider.overrideWithValue(fake),
                  settingsRepositoryProvider.overrideWithValue(
                    InMemorySettingsRepository(
                      const AppSettings(
                        onboardingDone: true,
                        coachMarksDone: true,
                      ),
                    ),
                  ),
                ],
              );
              await tester.pump(const Duration(milliseconds: 60));
              expect(tester.takeException(), isNull);
            }
          }
        }
      },
    );
  });
}

class _TwelveStateHistoryRepo extends LiveLinkHistoryRepository {
  @override
  List<StateHistorySegment> stateHistory(String linkId) {
    return [
      for (var i = 0; i < 12; i++)
        StateHistorySegment(
          label: '13:${i.toString().padLeft(2, '0')}',
          level: (i % 3) + 1,
        ),
    ];
  }
}
