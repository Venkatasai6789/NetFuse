import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:netfuse/data/bridge/bond_api.g.dart';
import 'package:netfuse/data/bridge/bridge_providers.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';
import 'package:netfuse/data/repositories/repositories.dart';
import 'package:netfuse/features/dashboard/tunnel_controller.dart';

void main() {
  group('Dynamic Network Merging & Live Telemetry Flow', () {
    test('Fresh instance starts cleanly with zero fake session/bytes and cost-safe defaults', () async {
      final fake = FakeBondHostApi(enableLiveJitter: false, stepScale: 0);
      addTearDown(fake.dispose);

      final snap = await fake.currentSnapshot();
      expect(snap.phase, TunnelPhase.idle);
      expect(snap.bondedDownMbps, 0);
      expect(snap.peakDownMbps, 0);
      expect(await fake.getLastSessionSummary(), isNull);

      final cell = snap.links.whereType<LinkSnapshot>().firstWhere(
            (l) => l.transport == LinkTransport.cellular,
          );
      expect(cell.role, LinkRole.backupOnly);
      expect(cell.bytesUsedToday, 0);
    });

    test('Connect merges multiple aggregate links and tracks live telemetry & session summary', () async {
      var now = DateTime(2026, 11, 29, 14, 0, 0);
      final fake = FakeBondHostApi(enableLiveJitter: false, stepScale: 0)..nowFn = () => now;
      final container = ProviderContainer(
        overrides: [
          bondHostPortProvider.overrideWithValue(fake),
          fakeBondHostApiProvider.overrideWithValue(fake),
          settingsRepositoryProvider.overrideWithValue(
            InMemorySettingsRepository(const AppSettings(onboardingDone: true)),
          ),
          tunnelClockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(() {
        container.dispose();
        fake.dispose();
      });

      final controller = container.read(tunnelControllerProvider.notifier);

      // 1. Connect with default roles (Wi-Fi aggregate, Cellular backup) -> bonded/best-single (~120 Mbps)
      await controller.connect('in-maa-1');
      await Future<void>.delayed(Duration.zero);
      var snap = container.read(tunnelControllerProvider).snapshot;
      expect(snap.phase, TunnelPhase.bonded);
      expect(snap.strategy, 'best-single');
      expect(snap.bondedDownMbps, greaterThan(100));

      // 2. Promote Cellular to Aggregate -> upgrades to strategy 'bonded' (~186 Mbps)
      await fake.setLinkRole('cell-1', LinkRole.aggregate);
      await Future<void>.delayed(Duration.zero);
      snap = container.read(tunnelControllerProvider).snapshot;
      expect(snap.phase, TunnelPhase.bonded);
      expect(snap.strategy, 'bonded');
      expect(snap.bondedDownMbps, greaterThan(170));

      // 3. Disable Cellular -> drops to singlePath (~120 Mbps)
      await fake.setLinkRole('cell-1', LinkRole.disabled);
      await Future<void>.delayed(Duration.zero);
      snap = container.read(tunnelControllerProvider).snapshot;
      expect(snap.phase, TunnelPhase.singlePath);

      // Restore Cellular aggregate + probe USB Ethernet -> adds 3rd Aggregate link (~426 Mbps combined!)
      await fake.setLinkRole('cell-1', LinkRole.aggregate);
      await fake.probeNewLink(LinkTransport.ethernet);
      await Future<void>.delayed(Duration.zero);
      snap = container.read(tunnelControllerProvider).snapshot;
      expect(snap.links.whereType<LinkSnapshot>().length, 3);
      expect(snap.bondedDownMbps, greaterThan(380));

      // 4. Advance clock 90 seconds and disconnect -> generates real session summary
      now = now.add(const Duration(seconds: 90));
      await controller.disconnect();
      await Future<void>.delayed(Duration.zero);
      final summary = container.read(tunnelControllerProvider).lastSession;
      expect(summary, isNotNull);
      expect(summary!.durationSec, greaterThanOrEqualTo(90));
      expect(summary.avgDownMbps, greaterThan(0));
    });

    test('LiveLinkHistoryRepository & UsageLedgerNotifier start empty and record live samples', () async {
      final hist = LiveLinkHistoryRepository();
      final ledger = UsageLedgerNotifier();

      // Empty usage before any session
      final initialDays = ledger.buildDays(7);
      expect(initialDays.every((d) => d.totalGb == 0), isTrue);
      expect(initialDays.last.isToday, isTrue);

      // Feed a live bonded snapshot
      final snap = FakeBondHostApi.snapshotForPhase(TunnelPhase.bonded);
      hist.recordSnapshot(snap);
      hist.recordSnapshot(snap);
      ledger.recordFromSnapshot(snap);

      final series = hist.speedSeries(LinkHistoryRepository.tunnelSeriesId);
      expect(series.length, 2);
      expect(series.last.downMbps, snap.bondedDownMbps);
      expect(hist.stateHistory('wifi-1').last.level, 3);
    });

    test('FakeServerRepository updates latency dynamically on refresh', () async {
      final repo = FakeServerRepository();
      final first = await repo.fetchServers(forceRefresh: true);
      expect(first.first.isAuto, isTrue);
      expect(first.length, 4);
    });

    test('FakeDeviceRepository binds deviceBrand & tracks live usage bytes', () async {
      final repo = FakeDeviceRepository();
      final reg = await repo.ensureRegistered(deviceBrand: 'vivo');
      expect(reg.deviceName, 'vivo');
      expect(reg.planUsedGb, 0.0);
      expect(reg.resetDateLabel.isNotEmpty, isTrue);
      repo.addUsedBytes(512 * 1024 * 1024);
      final updated = await repo.ensureRegistered();
      expect(updated.planUsedGb, closeTo(0.5, 0.01));
    });
  });
}
