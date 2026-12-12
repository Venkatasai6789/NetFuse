# Verification Results — Real-Time Speed Monitoring, Persistent Usage, Link Overview & Budget Save Fix

> **Date:** 2026-11-30  
> **Device:** `vivo I2508` (`1080x2358`) · Flavour: `device` (`com.netfuse.app`)

## Automated Checks (Post-Final-Edit)

| Check | Command | Result | Scope & Exact Counts |
|---|---|---|---|
| Flutter static analysis | `flutter analyze` | `PASS` | `No issues found! (ran in 4.5s)` |
| Flutter unit, lint & widget screenshot suite | `flutter test` | `PASS` | `+59: All tests passed!` (`0` failures, `0` skipped) including `360 dp` 12-segment `LinkDetailScreen` zero-overflow test and `SendDiagnosticsScreen` redacted error preview test |
| Kotlin Android unit tests | `.\gradlew.bat :app:testDeviceDebugUnitTest --rerun-tasks` | `PASS` | `23 tests, 0 failures, 0 errors, 0 skipped` (`BondServerProberTest`: 3, `ErrorMapperAndCrashTest`: 3, `LiveTrafficMonitorTest`: 6 including `parseUnsignedSessionId` for `16875447283149045784`, `ProtocolAndReplayTest`: 4, `SchedulerAndSmartModeTest`: 5, `TunnelStateMachineTest`: 2) |
| Device Debug APK build | `flutter build apk --debug --flavor device -t lib/main_device.dart` | `PASS` | Built `app/build/app/outputs/flutter-apk/app-device-debug.apk` in `67.1s`; installed (`Success`) on `vivo I2508` (`192.168.31.114:33655`, `PID 19238`) with `adb reverse tcp:8787 tcp:8787` active |
| Android Gradle Lint | `.\gradlew.bat testDeviceDebugUnitTest lintDeviceDebug` | `UNVERIFIED` (Tooling error) | Failed inside third-party `:permission_handler_android:lintAnalyzeDebug` (`NoSuchMethodError: java.util.List.removeLast()`, JDK 17 vs AGP 9.0 Lint mismatch) |
| Dart formatter baseline | `dart format --output=none --set-exit-if-changed ...` | `UNVERIFIED` | Exited `1` due to Dart 3.14 tall-style formatting differences present in untouched baseline files such as `settings_screen.dart` |

## Visual & Live Device Inspection

- **Regenerated UI Screenshots (`docs/evidence/screenshots-after/`):** Inspected `15_home_bonded_dark.png`, `18_home_why_smart_sheet.png`, `19_home_bonded_light.png`, `23_links_default.png`, `28_link_detail_dark.png`, and `30_usage_7day_dark.png`. Confirmed 100% opaque `#16161C` `NfTabBar`, speed-reactive emerald Home bottom glow, redesigned `NfLinkCard`, and redesigned `LinkDetailScreen` (live hero telemetry bay, `Connection mode` + `Daily data budget` slider/presets/save status card, live Kbps/Mbps `NfDualChart`, `Connection stability` without sleep Moon/Sun markers, and `152 dp+` bottom nav clearance with zero overflows).
- **Live Physical Device Install & Captures (`vivo I2508` via `192.168.31.114:36699`):** `adb install -r` succeeded (`Success`), launched cleanly (`PID 24539`, zero Flutter/Kotlin uncaught exceptions in process logcat), and captured:
  - [`01-device-home.png`](./01-device-home.png): real idle Wi-Fi telemetry (`76 Kbps` down / `70 Kbps` up / `75 ms` ping) & opaque `NfTabBar`.
  - [`02-device-links.png`](./02-device-links.png): live `Connections` tab showing Wi-Fi (`35 Kbps` down / `154 Kbps` up / `73 ms` ping / `32.2 MB today`) and Airtel (`• READY` with persisted `No limit` & `Aggregate` restored cleanly from `DesiredStateStore`, `1 Kbps` down / `3 Kbps` up / `38 ms` ping).
  - [`03-device-usage.png`](./03-device-usage.png): live `Usage` tab with real-time totals and `"Live usage by connection"` section.
  - [`04-device-link-detail-top.png`](./04-device-link-detail-top.png) & [`05-device-link-detail-bottom.png`](./05-device-link-detail-bottom.png) (captured on `192.168.31.114:33655`, `PID 19238`, after the `NF-Y8KSSZ`/`GEN-000` fix): opening `airtel · Mobile data` launched cleanly with zero `"Something went wrong"` overlay (`0` errors in `diag_receiver.py` support code `NF-CPHXP2` and zero `RenderFlex` overflows in process logcat); confirmed `_LinkOverviewHeroCard` (`DOWN | UP | PING | LOSS`), `Connection mode`, `Daily data budget` (`No limit` + preset pills), `Connection stability` (capped `13:32` labels, zero Moon/Sun markers), and `Test this connection` clearing `NfTabBar` cleanly.
- **Interactive On-Device Verification:** `UNVERIFIED` for live interactive `LinkDetailScreen` slider/preset persistence across force-stop/reboot, sustained multi-link download/upload curves, and VPS `bondd` simultaneous forwarding (not automated while the user is holding the handset). Tracked in [docs/device/realtime-monitoring.md](../../device/realtime-monitoring.md).
