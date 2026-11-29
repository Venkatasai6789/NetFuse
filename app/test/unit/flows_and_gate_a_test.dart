import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netfuse/core/l10n/app_localizations.dart';
import 'package:netfuse/core/router/boot_state.dart';
import 'package:netfuse/data/bridge/bond_api.g.dart';
import 'package:netfuse/data/bridge/bridge_providers.dart';
import 'package:netfuse/data/bridge/fake_bond_host_api.dart';
import 'package:netfuse/features/dashboard/tunnel_controller.dart';
import 'package:netfuse/features/diagnostics/diagnostics_screen.dart';
import 'package:netfuse/features/links/links_screen.dart';
import 'package:netfuse/features/usage/usage_screen.dart';

import '../helpers/pump_nf.dart';

void main() {
  group('Router redirects & deep links (NAV §2.3, Prompt 8 & 13)', () {
    test('every NAV §2.3 redirect row behaves accurately', () {
      expect(
        resolveAppRedirect(const AppBootState(loading: true), '/home'),
        '/splash',
      );
      expect(
        resolveAppRedirect(
          const AppBootState(loading: false, onboardingDone: false, onboardingStep: 'privacy'),
          '/home',
        ),
        '/onboarding/privacy',
      );
      expect(
        resolveAppRedirect(
          const AppBootState(loading: false, onboardingDone: true, crashMarker: true),
          '/home',
        ),
        '/recovery/crash',
      );
      expect(
        resolveAppRedirect(
          const AppBootState(
            loading: false,
            onboardingDone: true,
            desiredConnected: true,
            serviceAlive: false,
          ),
          '/home',
        ),
        '/recovery/killed',
      );
      expect(
        resolveAppRedirect(
          const AppBootState(loading: false, onboardingDone: true),
          '/home',
        ),
        isNull,
      );
    });

    test('notification routes (FLOW F11) & netfuse:// deep links normalize cleanly', () {
      expect(routeForNotification('foreground'), '/home');
      expect(routeForNotification('linkLost'), '/links');
      expect(routeForNotification('anotherVpn'), '/home?banner=VPN-002');
      expect(routeForNotification('budgetReached', linkId: 'cell-1'), '/links/cell-1');
      expect(routeForNotification('serviceKilled'), '/recovery/killed');

      expect(normalizeDeepLink(Uri.parse('netfuse://links/wifi-1')), '/links/wifi-1');
      expect(normalizeDeepLink(Uri.parse('netfuse://home/diagnostics')), '/home/diagnostics');
      expect(normalizeDeepLink(Uri.parse('netfuse://unknown/thing')), '/home');
    });

    test('onboarding skippable table matches FLOW §4 exactly', () {
      expect(nonSkippableOnboardingSteps, containsAll(['welcome', 'privacy', 'vpn', 'connections']));
      expect(
        skippableOnboardingSteps,
        containsAll(['how-it-works', 'notifications', 'keep-running', 'protect-data', 'server', 'self-test']),
      );
      expect(skippableOnboardingSteps.intersection(nonSkippableOnboardingSteps), isEmpty);
    });
  });

  group('Home state matrix, collapsing hero & staleness (Prompt 10)', () {
    test('heroProgress follows exact NAV §5.3 curve', () {
      expect(heroProgress(0), 0.0);
      expect(heroProgress(8), 0.0);
      expect(heroProgress(84), closeTo(0.5, 0.001));
      expect(heroProgress(160), 1.0);
      expect(heroProgress(400), 1.0);
    });

    test('freshnessOf classifies <3s live, 3-10s stale, >=10s lost', () {
      expect(freshnessOf(const Duration(seconds: 2)), Freshness.live);
      expect(freshnessOf(const Duration(seconds: 3)), Freshness.stale);
      expect(freshnessOf(const Duration(seconds: 9)), Freshness.stale);
      expect(freshnessOf(const Duration(seconds: 10)), Freshness.lost);
    });

    testWidgets('homeVmFor covers all 10 TunnelPhase values without error', (tester) async {
      late AppLocalizations l10n;
      await pumpNf(
        tester,
        Builder(
          builder: (ctx) {
            l10n = AppLocalizations.of(ctx);
            return const SizedBox.shrink();
          },
        ),
      );
      for (final phase in TunnelPhase.values) {
        final snap = FakeBondHostApi.snapshotForPhase(phase);
        final vm = homeVmFor(snap, l10n);
        expect(vm.pillText.isNotEmpty, isTrue);
      }
    });
  });

  group('Links authoritative role policy & defaults (Prompt 11)', () {
    test('defaultRoleForTransport keeps cellular & bluetooth cost-safe', () {
      expect(defaultRoleForTransport(LinkTransport.cellular), LinkRole.backupOnly);
      expect(defaultRoleForTransport(LinkTransport.bluetooth), LinkRole.backupOnly);
      expect(defaultRoleForTransport(LinkTransport.wifi), LinkRole.aggregate);
      expect(defaultRoleForTransport(LinkTransport.ethernet), LinkRole.aggregate);
    });

    test('LinkPolicyPendingNotifier reverts when service rejects or times out', () async {
      final fake = FakeBondHostApi(enableLiveJitter: false)..simulateRoleReject = true;
      final container = ProviderContainer(
        overrides: [bondHostPortProvider.overrideWithValue(fake)],
      );
      addTearDown(() {
        container.dispose();
        fake.dispose();
      });

      final ok = await container.read(linkPolicyPendingProvider.notifier).setRole(
            linkId: 'cell-1',
            previous: LinkRole.backupOnly,
            next: LinkRole.aggregate,
            changedToast: 'Updated',
            rejectedToast: 'Rejected',
            undoLabel: 'Undo',
          );
      expect(ok, isFalse);
      expect(container.read(linkPolicyPendingProvider).containsKey('cell-1'), isFalse);
    });
  });

  group('BudgetWatcher & Diagnostics Redaction (Prompt 12)', () {
    test('BudgetWatcher fires 80% once and 100% once per day, resets at midnight', () {
      var now = DateTime(2026, 11, 29, 14, 0);
      final watcher = BudgetWatcher(clock: () => now);

      expect(
        watcher.evaluate(linkId: 'cell-1', usedBytes: 700 * 1024 * 1024, budgetMb: 1000),
        isEmpty,
      );
      final at80 = watcher.evaluate(linkId: 'cell-1', usedBytes: 820 * 1024 * 1024, budgetMb: 1000);
      expect(at80.map((e) => e.level), [BudgetAlertLevel.warning80]);
      // Does not fire a second time same day
      expect(
        watcher.evaluate(linkId: 'cell-1', usedBytes: 860 * 1024 * 1024, budgetMb: 1000),
        isEmpty,
      );
      final at100 = watcher.evaluate(linkId: 'cell-1', usedBytes: 1024 * 1024 * 1024, budgetMb: 1000);
      expect(at100.map((e) => e.level), [BudgetAlertLevel.reached100]);

      // Roll over midnight -> resets cleanly
      now = DateTime(2026, 11, 30, 0, 5);
      final nextDay = watcher.evaluate(linkId: 'cell-1', usedBytes: 850 * 1024 * 1024, budgetMb: 1000);
      expect(nextDay.map((e) => e.level), [BudgetAlertLevel.warning80]);
    });

    test('Property test: 500 generated reports strip all IPv4, IPv6, MAC, and SSIDs', () {
      final rng = Random(2026);
      for (var i = 0; i < 500; i++) {
        final ipv4 = '${rng.nextInt(250) + 1}.${rng.nextInt(255)}.${rng.nextInt(255)}.${rng.nextInt(254) + 1}';
        final ipv6 = 'fe80::${rng.nextInt(9999).toRadixString(16)}:${rng.nextInt(9999).toRadixString(16)}:1a2b:3c4d';
        final mac = List.generate(6, (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0')).join(':');
        final ssid = 'CampusWifi_$i';
        final raw = 'link=wifi-1 ssid=$ssid ip=$ipv4 v6=$ipv6 mac=$mac rtt=18ms';
        final clean = redactDiagnostics(raw, ssids: [ssid]);
        expect(clean.contains(ipv4), isFalse);
        expect(clean.contains(ipv6), isFalse);
        expect(clean.contains(mac), isFalse);
        expect(clean.contains(ssid), isFalse);
        expect(clean.contains('[ip]'), isTrue);
        expect(clean.contains('[mac]'), isTrue);
        expect(clean.contains('[wifi]'), isTrue);
      }
    });
  });
}
