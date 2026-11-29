# NetFuse Bridge Gap Analysis (Flutter ↔ Kotlin Pigeon Contract)

Base contract in `ARCH` §7.2 defines `connect`, `disconnect`, `setLinkRole`, `setLinkBudgetMb`, `setFailMode`, `currentSnapshot`, `isVpnPermissionGranted`, and `requestVpnPermission`, plus `TunnelSnapshot` and `ErrorEvent` streams.

Below are every additional command, query, and event required by `FLOW` (OB-00..OB-12, F1..F11, §6.2, §7) and `NAV` (S-00..S-72, P1..P7):

| # | Name | Kind | Signature (Dart Pigeon) | Needed by Flow / Screen | Notes |
|---|---|---|---|---|---|
| G1 | `getBootState` | HostApi call | `BootState getBootState()` (`desiredConnected`, `serviceAlive`, `crashMarker`, `crashCode`, `deviceBrand`, `androidSdkInt`, `vpnPermissionGranted`, `batteryOptimizationExempt`, `simultaneousWifiCellular`) | OB-00, OB-04, OB-06, OB-07, S-72 (`SYS-001`, `SYS-002`), `NAV` §2.3 redirects | Single atomic snapshot on app boot so router redirects cleanly |
| G2 | `clearCrashMarker` | HostApi call | `void clearCrashMarker()` | S-72 (`SYS-002`) | Ensures crash recovery screen is shown only once per crash |
| G3 | `openBatterySettings` | HostApi call | `void openBatterySettings()` | OB-06, S-53, S-72 (`SYS-001`) | OEM deep link or Android battery optimization settings |
| G4 | `openNetworkSettings` | HostApi call | `void openNetworkSettings()` | `NET-001`, `BT-001`, OB-07 | Launches system Wi-Fi / Mobile / Bluetooth settings |
| G5 | `openCaptivePortal` | HostApi call | `void openCaptivePortal(String linkId)` | S-20, S-21 (`NET-003`), OB-07 | Triggers Android `ConnectivityManager.reportNetworkConnectivity` / captive portal browser |
| G6 | `setLinkPolicy` | HostApi call | `void setLinkPolicy(LinkPolicyUpdate policy)` (`linkId`, `avoidRoaming`, `wifiFallbackThresholdMbps`, `customName`) | OB-08, S-20, S-21 (F3) | Persists per-link policies in Kotlin `DataStore` |
| G7 | `renameLink` | HostApi call | `void renameLink(String linkId, String name)` | S-20 long-press menu, S-21 (F3) | User-friendly link label |
| G8 | `testLink` | HostApi call | `LinkTestResult testLink(String linkId)` (`linkId`, `reachable`, `rttMs`, `lossPercent`, `mtu`, `summaryCode`) | S-20 long-press, S-21 ("Test this connection") | Probes a single link on demand |
| G9 | `runSelfTest` | HostApi call + Event stream | `void startSelfTest()` + `SelfTestStepEvent` (`stepId`, `status`, `detailCode`, `valueText`) | OB-10, S-40 (F7) | Streams 5 steps: links internet, server reachable, handshake, DNS/IPv6 leak, MTU |
| G10 | `forceBonding` | HostApi call | `void forceBonding(int durationMinutes)` | S-10, S-12 (`PERF-001`, F4) | Pauses Smart Mode for 10 min (or 0 to re-enable immediately) |
| G11 | `switchServerRegion` | HostApi call | `void switchServerRegion(String serverId)` | S-51, `SRV-001` (F8) | Graceful reconnect to new region while preserving session state |
| G12 | `setReconnectOnBoot` | HostApi call | `void setReconnectOnBoot(bool enabled)` | S-50, F10, D3 | Stored in Kotlin `DataStore` for `BOOT_COMPLETED` receiver |
| G13 | `getLastSessionSummary` | HostApi call | `SessionSummaryDto? getLastSessionSummary()` (`sessionId`, `startedAtMs`, `durationSec`, `avgDownMbps`, `avgUpMbps`, `perLinkBytes`) | S-10 idle, S-11 (F2) | Supplies real session summary upon disconnect |
| G14 | `getAccessToken` | HostApi call | `String? getAccessToken()` | Control plane API (`Prompt 17`) | Kotlin owns Keystore refresh token; Dart receives short-lived access token only in memory |
| G15 | `clearDeviceCredentials` | HostApi call | `void clearDeviceCredentials()` | S-56 ("Remove this device") | Wipes Keystore credentials and disconnects cleanly |
| G16 | `getRedactedDiagnosticsLog` | HostApi call | `String getRedactedDiagnosticsLog()` | S-41 (F7) | Returns Kotlin ring-buffer structured log (already free of payloads) for Dart redaction preview |
| G17 | `onVpnPermissionResult` | Event stream / ErrorEvent | Included in `ErrorEvent` (`VPN-001`) + `TunnelSnapshot` phase transition | OB-05, F1 | Emits grant/denial cleanly |
| G18 | `TunnelSnapshot` enrichments | Data model fields | Add `activeServerId`, `activeServerName`, `activeServerRttMs`, `bondedRttMs`, `bondedLossPercent`, `peakDownMbps`, `sessionStartedAtMs`, `smartModePausedUntilMs`, `compatibilityMode` + per-link `displayName`, `budgetMb`, `avoidRoaming`, `wifiThresholdMbps`, `signalLabel`, `compatibilityMode` | S-10, S-12, S-20, S-21, S-30, NF-20, NF-22 | Avoids splitting live tunnel state across ad-hoc channels |

All HostApi methods are implemented on Kotlin (`RealBondHostApi`) wrapped in a safe error-catching envelope, and mirrored in `FakeBondHostApi` for `prototype` flavour & golden/journey tests.
