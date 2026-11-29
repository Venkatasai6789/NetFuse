import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/data/bridge/bond_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut:
        'android/app/src/main/kotlin/com/netfuse/netfuse/bridge/BondApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.netfuse.netfuse.bridge'),
  ),
)
enum LinkTransport { wifi, cellular, ethernet, bluetooth }

enum LinkRole { aggregate, backupOnly, disabled }

enum TunnelPhase {
  idle,
  preparing,
  discoveringLinks,
  handshaking,
  bonded,
  degraded,
  singlePath,
  reconnecting,
  failed,
  disconnecting,
}

class LinkSnapshot {
  LinkSnapshot({
    required this.id,
    required this.transport,
    required this.role,
    required this.state,
    required this.downMbps,
    required this.upMbps,
    required this.rttMs,
    required this.lossPercent,
    required this.bytesUsedToday,
    required this.displayName,
    this.budgetMb,
    required this.avoidRoaming,
    this.wifiThresholdMbps,
    this.signalLabel,
    required this.compatibilityMode,
  });

  final String id;
  final LinkTransport transport;
  final LinkRole role;
  final String state; // "ready", "probing", "lost", "blocked", "budgetReached", "unsupported"
  final double downMbps;
  final double upMbps;
  final int rttMs;
  final double lossPercent;
  final int bytesUsedToday;
  final String displayName;
  final int? budgetMb;
  final bool avoidRoaming;
  final int? wifiThresholdMbps;
  final String? signalLabel;
  final bool compatibilityMode;
}

/// Errors cross the bridge as CODES, never as exception text.
class ErrorEvent {
  ErrorEvent({
    required this.code,
    required this.context,
    required this.timestampMs,
  });

  final String code;
  final Map<String?, String?> context;
  final int timestampMs;
}

class TunnelSnapshot {
  TunnelSnapshot({
    required this.phase,
    required this.links,
    required this.bondedDownMbps,
    required this.bondedUpMbps,
    required this.strategy,
    this.strategyReason,
    this.activeError,
    this.activeServerId,
    this.activeServerName,
    this.activeServerRttMs,
    required this.bondedRttMs,
    required this.bondedLossPercent,
    required this.peakDownMbps,
    this.sessionStartedAtMs,
    this.smartModePausedUntilMs,
    required this.compatibilityMode,
  });

  final TunnelPhase phase;
  final List<LinkSnapshot?> links;
  final double bondedDownMbps;
  final double bondedUpMbps;
  final String strategy; // "bonded", "best-single", "direct"
  final String? strategyReason;
  final ErrorEvent? activeError;
  final String? activeServerId;
  final String? activeServerName;
  final int? activeServerRttMs;
  final int bondedRttMs;
  final double bondedLossPercent;
  final double peakDownMbps;
  final int? sessionStartedAtMs;
  final int? smartModePausedUntilMs;
  final bool compatibilityMode;
}

class BootState {
  BootState({
    required this.desiredConnected,
    required this.serviceAlive,
    required this.crashMarker,
    this.crashCode,
    required this.deviceBrand,
    required this.androidSdkInt,
    required this.vpnPermissionGranted,
    required this.batteryOptimizationExempt,
    required this.simultaneousWifiCellular,
  });

  final bool desiredConnected;
  final bool serviceAlive;
  final bool crashMarker;
  final String? crashCode;
  final String deviceBrand;
  final int androidSdkInt;
  final bool vpnPermissionGranted;
  final bool batteryOptimizationExempt;
  final bool simultaneousWifiCellular;
}

class LinkPolicyUpdate {
  LinkPolicyUpdate({
    required this.linkId,
    required this.avoidRoaming,
    this.wifiFallbackThresholdMbps,
    this.customName,
  });

  final String linkId;
  final bool avoidRoaming;
  final int? wifiFallbackThresholdMbps;
  final String? customName;
}

class LinkTestResult {
  LinkTestResult({
    required this.linkId,
    required this.reachable,
    required this.rttMs,
    required this.lossPercent,
    required this.mtu,
    required this.summaryCode,
  });

  final String linkId;
  final bool reachable;
  final int rttMs;
  final double lossPercent;
  final int mtu;
  final String summaryCode;
}

class SelfTestStepEvent {
  SelfTestStepEvent({
    required this.stepId,
    required this.status,
    this.detailCode,
    this.valueText,
  });

  final String stepId; // "links", "server", "handshake", "dns_ipv6", "mtu"
  final String status; // "pending", "running", "pass", "partial", "fail"
  final String? detailCode;
  final String? valueText;
}

class SessionSummaryDto {
  SessionSummaryDto({
    required this.sessionId,
    required this.startedAtMs,
    required this.durationSec,
    required this.avgDownMbps,
    required this.avgUpMbps,
    required this.perLinkBytes,
  });

  final String sessionId;
  final int startedAtMs;
  final int durationSec;
  final double avgDownMbps;
  final double avgUpMbps;
  final Map<String?, int?> perLinkBytes;
}

@HostApi()
abstract class BondHostApi {
  void connect(String serverId);
  void disconnect();
  void setLinkRole(String linkId, LinkRole role);
  void setLinkBudgetMb(String linkId, int? megabytes);
  void setLinkPolicy(LinkPolicyUpdate policy);
  void renameLink(String linkId, String name);
  void setFailMode(bool strict);
  void setReconnectOnBoot(bool enabled);
  void forceBonding(int durationMinutes);
  void switchServerRegion(String serverId);
  TunnelSnapshot currentSnapshot();
  BootState getBootState();
  void clearCrashMarker();
  bool isVpnPermissionGranted();
  void requestVpnPermission();
  void openBatterySettings();
  void openNetworkSettings();
  void openCaptivePortal(String linkId);
  @async
  LinkTestResult testLink(String linkId);
  void startSelfTest();
  SessionSummaryDto? getLastSessionSummary();
  String? getAccessToken();
  void clearDeviceCredentials();
  String getRedactedDiagnosticsLog();
}
