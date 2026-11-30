# NetFuse Gate B Error Matrix — All 16 Catalogued Codes (`FLOW` §6.2 · Prompt 20 Task 1)

> Maps every error code in `FLOW` §6.2 from real-stack trigger → Kotlin/Go emission → Flutter `AppFailure` & UI surface.
> Automated unit/widget verification is complete across Flutter (`error_mapping_test.dart`, `db_and_api_test.dart`, `components_and_errors_test.dart`), Kotlin (`ErrorMapperAndCrashTest.kt`), and Go (`api_test.go`, `proto_test.go`). Physical-device live screenshots on the real VPS stack are marked `UNVERIFIED` pending VPS deployment.

| Code | Sealed Type (`AppFailure` / `TunnelError`) | UI Surface (`FLOW` §6.2) | Real-Stack Trigger | Automated Test Status | Real-Device / VPS Capture |
|---|---|---|---|---|---|
| `NET-001` | `NoUsableLinks` | Blocking full-screen (`S-70`) | Airplane mode / all links off | **PASS** (Flutter + Kotlin) | `UNVERIFIED` (needs device + VPS) |
| `NET-002` | `OnlyOneLink` | Warning banner (`NF-50`) | Disable Wi-Fi or mobile so only 1 link remains | **PASS** (Flutter + Kotlin) | `UNVERIFIED` |
| `NET-003` | `LinkNoInternet` | Card chip + `"Sign in required"` | Connect to unvalidated / captive-portal Wi-Fi | **PASS** (Flutter + Kotlin) | `UNVERIFIED` |
| `VPN-001` | `VpnPermissionDenied` | Bottom sheet (`NF-51`) | Deny Android VPN consent dialog on fresh install | **PASS** (Flutter + Kotlin) | `UNVERIFIED` |
| `VPN-002` | `VpnRevoked` | Actionable banner + notification (`F11`) | Activate another VPN app (`BondVpnService.onRevoke`) | **PASS** (Flutter + Kotlin) | `UNVERIFIED` |
| `SRV-001` | `ServerUnreachable` | Banner -> Blocking when exhausted | Stop `cmd/api` / `cmd/bondd` or `X-NF-Force-Error: SRV-001` | **PASS** (Flutter Dio + Kotlin + Go test written) | `UNVERIFIED` |
| `SRV-002` | `AuthExpired` | Bottom sheet (`NF-51`) | Revoke / replay refresh token or `X-NF-Force-Error: SRV-002` | **PASS** (Flutter Dio + Kotlin + Go test written) | `UNVERIFIED` |
| `SRV-003` | `ServerBusy` | Toast / Banner | Drain mode (`SIGTERM`) or `X-NF-Force-Error: SRV-003` | **PASS** (Flutter Dio + Kotlin + Go test written) | `UNVERIFIED` |
| `SRV-004` | `QuotaExceeded` | Blocking full-screen (`S-70`, shows `quotaResetAt`) | Exceed `NF_QUOTA_MB` or `X-NF-Force-Error: SRV-004` | **PASS** (Flutter Dio + Kotlin + Go test written) | `UNVERIFIED` |
| `SEC-001` | `HandshakeRejected` | Security full-screen (`S-71`, **static glow, no auto-retry, Back disabled**) | Tampered header/tag, bad server pubkey, or `X-NF-Force-Error: SEC-001` | **PASS** (Flutter + Kotlin + Go test written) | `UNVERIFIED` |
| `SYS-001` | `ServiceKilled` | Recovery screen (`/recovery/killed`) | `adb shell am force-stop com.netfuse.app` while connected | **PASS** (Flutter + Kotlin) | `UNVERIFIED` |
| `SYS-002` | `CrashRecovered` | Recovery screen (`/recovery/crash`) | Uncaught background exception writing `CrashMarkerStore` | **PASS** (Flutter + Kotlin) | `UNVERIFIED` |
| `PERF-001` | `BondingSlowerThanSingle` | Info banner + `Why?` sheet (`S-12`) | Unequal links (`< 10%` gain or `> 1.25×` p95 RTT) | **PASS** (Flutter + Kotlin SmartMode) | `UNVERIFIED` |
| `USB-001` | `UsbAdapterNotRecognised` | Toast (`NF-53`) | Unsupported USB Ethernet adapter | **PASS** (Flutter + Kotlin) | `UNVERIFIED` |
| `BT-001` | `BluetoothPanFailed` | Toast (`NF-53`) | Failed Bluetooth PAN tethering link | **PASS** (Flutter + Kotlin) | `UNVERIFIED` |
| `GEN-000` | `UnknownFailure` | Banner + `Send diagnostics` | Unexpected exception class or `X-NF-Force-Error: GEN-000` | **PASS** (Flutter Dio + Kotlin + Go test written) | `UNVERIFIED` |
