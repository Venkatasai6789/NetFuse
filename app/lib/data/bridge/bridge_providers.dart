import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/router/boot_state.dart';
import '../../core/widgets/nf_charts.dart';
import '../api/netfuse_api_client.dart';
import '../repositories/repositories.dart';
import 'bond_api.g.dart';
import 'bond_host_port.dart';
import 'boost_host_port.dart';
import 'fake_bond_host_api.dart';
import 'fake_boost_host_api.dart';
import 'real_bond_host_api.dart';
import 'real_boost_host_api.dart';

/// Build flavor: "device" on Android runtime unless NF_FLAVOR="prototype" or running in flutter test.
final appFlavorProvider = Provider<String>((ref) {
  const envFlavor = String.fromEnvironment('NF_FLAVOR', defaultValue: '');
  if (envFlavor.isNotEmpty) return envFlavor;
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      !Platform.environment.containsKey('FLUTTER_TEST')) {
    return 'device';
  }
  return 'prototype';
});

final fakeBondHostApiProvider = Provider<FakeBondHostApi>((ref) {
  final fake = FakeBondHostApi();
  ref.onDispose(fake.dispose);
  return fake;
});

final bondHostPortProvider = Provider<BondHostPort>((ref) {
  final flavor = ref.watch(appFlavorProvider);
  if (flavor == 'device') {
    final real = RealBondHostApi();
    ref.onDispose(real.dispose);
    return real;
  }
  return ref.watch(fakeBondHostApiProvider);
});

final fakeBoostHostApiProvider = Provider<FakeBoostHostApi>((ref) {
  final fake = FakeBoostHostApi();
  ref.onDispose(fake.dispose);
  return fake;
});

final boostHostPortProvider = Provider<BoostHostPort>((ref) {
  final flavor = ref.watch(appFlavorProvider);
  if (flavor == 'device') {
    final real = RealBoostHostApi();
    ref.onDispose(real.dispose);
    return real;
  }
  return ref.watch(fakeBoostHostApiProvider);
});

final serverRepositoryProvider = Provider<ServerRepository>((ref) {
  final flavor = ref.watch(appFlavorProvider);
  if (flavor == 'device') {
    const apiBaseUrl = String.fromEnvironment(
      'NF_API_BASE_URL',
      defaultValue: 'https://api.netfuse.example',
    );
    final port = ref.watch(bondHostPortProvider);
    return RealServerRepository(NetFuseApiClient(baseUrl: apiBaseUrl, port: port));
  }
  return FakeServerRepository();
});

final deviceRepositoryProvider = Provider<DeviceRepository>((ref) {
  return FakeDeviceRepository();
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SharedPreferencesSettingsRepository();
});

final linkHistoryRepositoryProvider = Provider<LinkHistoryRepository>((ref) {
  return LiveLinkHistoryRepository();
});

final oemGuideRepositoryProvider = Provider<OemGuideRepository>((ref) {
  return OemGuideRepository();
});

final tunnelSnapshotStreamProvider = StreamProvider<TunnelSnapshot>((ref) async* {
  final port = ref.watch(bondHostPortProvider);
  yield await port.currentSnapshot();
  yield* port.snapshots;
});

final serverListProvider = FutureProvider<List<ServerRegion>>((ref) async {
  return ref.watch(serverRepositoryProvider).fetchServers(forceRefresh: true);
});

final deviceRegistrationProvider = FutureProvider<DeviceRegistration>((ref) async {
  final boot = ref.watch(bootStateProvider);
  return ref.read(deviceRepositoryProvider).ensureRegistered(deviceBrand: boot.deviceBrand);
});

/// Accumulates real-time usage per transport in exact integer bytes across the active session
/// and persisted calendar history (zero random or simulated data).
typedef DailyUsageBytesRecord = ({int wifiBytes, int cellBytes, int ethBytes, int btBytes});

class UsageLedgerNotifier extends StateNotifier<Map<String, DailyUsageBytesRecord>> {
  UsageLedgerNotifier() : super(const {});

  static String isoDay(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  /// Hydrates real persisted daily per-network byte totals from native storage.
  void hydrateFromHistory(
    Map<String, ({int wifiBytes, int cellularBytes, int ethernetBytes, int bluetoothBytes})> history,
  ) {
    if (history.isEmpty) return;
    final next = Map<String, DailyUsageBytesRecord>.of(state);
    var changed = false;
    for (final entry in history.entries) {
      final prev = next[entry.key];
      final merged = (
        wifiBytes: math.max(prev?.wifiBytes ?? 0, entry.value.wifiBytes),
        cellBytes: math.max(prev?.cellBytes ?? 0, entry.value.cellularBytes),
        ethBytes: math.max(prev?.ethBytes ?? 0, entry.value.ethernetBytes),
        btBytes: math.max(prev?.btBytes ?? 0, entry.value.bluetoothBytes),
      );
      if (prev == null || prev != merged) {
        next[entry.key] = merged;
        changed = true;
      }
    }
    if (changed) {
      state = next;
    }
  }

  void recordFromSnapshot(TunnelSnapshot snap) {
    final today = isoDay(DateTime.now());
    int wifiBytes = 0;
    int cellBytes = 0;
    int ethBytes = 0;
    int btBytes = 0;
    for (final link in snap.links.whereType<LinkSnapshot>()) {
      final b = link.bytesUsedToday < 0 ? 0 : link.bytesUsedToday;
      switch (link.transport) {
        case LinkTransport.wifi:
          wifiBytes += b;
        case LinkTransport.cellular:
          cellBytes += b;
        case LinkTransport.ethernet:
          ethBytes += b;
        case LinkTransport.bluetooth:
          btBytes += b;
      }
    }
    final prev = state[today];
    final nextRec = (
      wifiBytes: math.max(prev?.wifiBytes ?? 0, wifiBytes),
      cellBytes: math.max(prev?.cellBytes ?? 0, cellBytes),
      ethBytes: math.max(prev?.ethBytes ?? 0, ethBytes),
      btBytes: math.max(prev?.btBytes ?? 0, btBytes),
    );
    if (prev != null && prev == nextRec) {
      return;
    }
    state = {
      ...state,
      today: nextRec,
    };
  }

  int todayTotalBytes() {
    final rec = state[isoDay(DateTime.now())];
    if (rec == null) return 0;
    return rec.wifiBytes + rec.cellBytes + rec.ethBytes + rec.btBytes;
  }

  int totalBytesForDays(int count) {
    final now = DateTime.now();
    int total = 0;
    for (var i = 0; i < count; i++) {
      final dt = DateTime(now.year, now.month, now.day - i);
      final rec = state[isoDay(dt)];
      if (rec != null) {
        total += rec.wifiBytes + rec.cellBytes + rec.ethBytes + rec.btBytes;
      }
    }
    return total;
  }

  List<NfUsageBarDay> buildDays(int count) {
    final now = DateTime.now();
    const weekLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const gb = 1024.0 * 1024.0 * 1024.0;
    return List.generate(count, (i) {
      final dt = DateTime(now.year, now.month, now.day - (count - 1 - i));
      final iso = isoDay(dt);
      final rec = state[iso];
      final isToday = i == count - 1;
      final wifiGb = (rec?.wifiBytes ?? 0) / gb;
      final cellGb = (rec?.cellBytes ?? 0) / gb;
      final ethGb = (rec?.ethBytes ?? 0) / gb;

      return NfUsageBarDay(
        isoDate: iso,
        shortLabel: count <= 7 ? weekLabels[dt.weekday - 1] : '${dt.day}',
        wifiGb: wifiGb,
        cellularGb: cellGb,
        ethernetGb: ethGb,
        isToday: isToday,
      );
    });
  }
}

final usageLedgerProvider = StateNotifierProvider<UsageLedgerNotifier,
    Map<String, DailyUsageBytesRecord>>((ref) {
  return UsageLedgerNotifier();
});
