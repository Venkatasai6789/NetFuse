# ADR-0002: Android Foreground Service Type, Permissions & State Machine Cancel Edges

Date: 29 Nov 2026
Status: Accepted

## 1. Foreground Service Declaration (Android 14+ / API 34+)
Following the AOSP `ToyVpn` reference implementation and Android 14 foreground-service type requirements:
- Declare `<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />`
- Declare `<uses-permission android:name="android.permission.FOREGROUND_SERVICE_SPECIAL_USE" />`
- Declare `BondVpnService` with `android:foregroundServiceType="specialUse"` and `<property android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE" android:value="vpn" />`.
- Invoke `ServiceCompat.startForeground(this, NOTIF_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)` on API 34+.
- **Play Policy Note:** Google Play requires a VPN Service declaration explaining NetFuse's core multipath tunnel functionality and justifying `specialUse` FGS (`vpn`) in the Play Console App Content form before production rollout (`docs/RELEASE_CHECKLIST.md`).

## 2. TunnelStateMachine Cancel Transitions (`CONFLICTS` C8)
`ARCH` §7.6 state diagram transitions to `DISCONNECTING` from `BONDED`, `DEGRADED`, and `SINGLE_PATH`, while `NAV` §2.5 & §5.2 require tapping Cancel or Back during connection establishment to invoke `disconnect()`.
- **Decision:** Add explicit legal transitions `{PREPARING, DISCOVERING_LINKS, HANDSHAKING, RECONNECTING} -> DISCONNECTING` in `TunnelStateMachine`.
- Illegal transitions throw `IllegalStateException` in `BuildConfig.DEBUG` and log + ignore in release builds.

## 3. Probe Interval & Failure Detection
- Active paths send `PROBE` every `300 ms`.
- Three consecutive missed probes (`900 ms`, under the `1 s` target in `ARCH` §3) mark a path unhealthy and trigger immediate rerouting (`< 2 s` failover target).
- Idle/blocked paths probe slowly every `10 s` to detect captive-portal completion or link recovery without draining battery.
