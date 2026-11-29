import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/repositories.dart';
import 'bond_api.g.dart';
import 'bond_host_port.dart';
import 'fake_bond_host_api.dart';

/// Build flavor: "prototype" uses [FakeBondHostApi]; "device" wires [RealBondHostApi].
final appFlavorProvider = Provider<String>((ref) {
  return const String.fromEnvironment('NF_FLAVOR', defaultValue: 'prototype');
});

final fakeBondHostApiProvider = Provider<FakeBondHostApi>((ref) {
  final fake = FakeBondHostApi();
  ref.onDispose(fake.dispose);
  return fake;
});

final bondHostPortProvider = Provider<BondHostPort>((ref) {
  // Overridden in main_device.dart (Prompt 15) with RealBondHostApi.
  return ref.watch(fakeBondHostApiProvider);
});

final serverRepositoryProvider = Provider<ServerRepository>((ref) {
  return FakeServerRepository();
});

final deviceRepositoryProvider = Provider<DeviceRepository>((ref) {
  return FakeDeviceRepository();
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SharedPreferencesSettingsRepository();
});

final linkHistoryRepositoryProvider = Provider<LinkHistoryRepository>((ref) {
  return FakeLinkHistoryRepository();
});

final oemGuideRepositoryProvider = Provider<OemGuideRepository>((ref) {
  return OemGuideRepository();
});

final tunnelSnapshotStreamProvider = StreamProvider<TunnelSnapshot>((ref) async* {
  final port = ref.watch(bondHostPortProvider);
  yield await port.currentSnapshot();
  yield* port.snapshots;
});
