# ADR-0003: Crypto Primitives, Secret Storage, IPv6 Containment & Smart-Mode Measurement

Date: 29 Nov 2026
Status: Accepted

## 1. Client Cryptography Library (`minSdk = 29`)
- Android's built-in `X25519` JCA `KeyAgreement` was added in Android 13 (API 33), whereas `minSdk = 29` (Android 10) must support API 29–32 uniformly.
- **Decision:** Use audited **BouncyCastle (`org.bouncycastle:bcprov-jdk18on:1.79`, MIT licence)** lightweight primitives (`X25519`, `HKDFBytesGenerator` with `SHA256Digest`, and `ChaCha20Poly1305` RFC 8439) across API 29–36 so identical verified crypto runs on JVM unit tests and every Android device. Zero custom primitives.

## 2. Secret Storage Boundary
- Refresh tokens and device credentials live exclusively in Android Kotlin storage encrypted with an Android Keystore AES-256-GCM key (`SecretVault.kt`).
- Flutter Dart NEVER persists tokens or keys in `SharedPreferences` or Drift; Dart requests a short-lived (15 min) access token in memory through Pigeon `getAccessToken()` only when calling control-plane endpoints.

## 3. IPv6 Containment Policy (`ARCH` §13)
- `BondVpnService` routes both `0.0.0.0/0` and `::/0` into the local TUN interface so IPv6 traffic never bypasses the tunnel onto the carrier/Wi-Fi link.
- In v1 single-path/multipath MVP, IPv6 packets captured on the TUN are dropped inside `TunnelEngine` unless server IPv6 egress is explicitly enabled in `GET /v1/config`. This guarantees **zero IPv6 leaks** and is documented in `docs/KNOWN_LIMITATIONS.md`.

## 4. Smart Mode Baseline Measurement (`ARCH` §10.5)
- Every `45 s` (tunable via `GET /v1/config`) and on path membership changes, `SmartModeController` compares the trailing 30 s bonded delivery goodput and p95 RTT against the estimated best single path (measured from per-path `PROBE_ACK` delivery-rate counters + periodic 3 s single-path probe windows when variance is high).
- Bonding stays active when `bondedGoodput >= bestSingle * 1.10 && bondedP95Rtt <= bestSingleP95Rtt * 1.25`. Otherwise NetFuse switches to `best-single`, emits `PERF-001` with plain-language `strategyReason`, and re-evaluates after `45 s`.
- Tapping **Force bonding** calls `forceBonding(10)` to pause Smart Mode for 10 minutes.

## 5. Server TUN Library
- Go `cmd/bondd` uses `golang.zx2c4.com/wireguard/tun` (MIT licence, battle-tested production Linux TUN implementation from WireGuard-Go) behind an internal `tunDevice` interface so unit tests run cleanly without root/TUN privileges.
