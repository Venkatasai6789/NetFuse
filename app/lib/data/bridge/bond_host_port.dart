import 'bond_api.g.dart';

/// Platform-agnostic port between Flutter UI and the tunnel service.
/// Implemented by [FakeBondHostApi] (prototype flavour) and [RealBondHostApi] (device flavour).
abstract interface class BondHostPort {
  Stream<TunnelSnapshot> get snapshots;
  Stream<ErrorEvent> get errors;
  Stream<SelfTestStepEvent> get selfTestSteps;

  Future<void> connect(String serverId);
  Future<void> disconnect();
  Future<void> setLinkRole(String linkId, LinkRole role);
  Future<void> setLinkBudgetMb(String linkId, int? megabytes);
  Future<void> setLinkPolicy(LinkPolicyUpdate policy);
  Future<void> renameLink(String linkId, String name);
  Future<void> setFailMode(bool strict);
  Future<void> setReconnectOnBoot(bool enabled);
  Future<void> forceBonding(int durationMinutes);
  Future<void> switchServerRegion(String serverId);
  Future<TunnelSnapshot> currentSnapshot();
  Future<BootState> getBootState();
  Future<void> clearCrashMarker();
  Future<bool> isVpnPermissionGranted();
  Future<void> requestVpnPermission();
  Future<void> openBatterySettings();
  Future<void> openNetworkSettings();
  Future<void> openCaptivePortal(String linkId);
  Future<void> probeNewLink(LinkTransport transport);
  Future<void> discoverLinksNow();
  Future<LinkTestResult> testLink(String linkId);
  Future<void> startSelfTest();
  Future<SessionSummaryDto?> getLastSessionSummary();
  Future<String?> getAccessToken();
  Future<void> clearDeviceCredentials();
  Future<String> getRedactedDiagnosticsLog();
  Future<Map<String, ({int wifiBytes, int cellularBytes, int ethernetBytes, int bluetoothBytes})>>
      getDailyUsageHistory();

  void setUiVisible(bool visible);
  void dispose();
}
