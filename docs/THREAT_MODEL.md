# NetFuse Threat Model & Security Audit Summary (ARCH §13 · Prompt 20)

> **IMPORTANT DISCLOSURE (ARCH §13):** This repository has undergone static self-audit and automated cryptographic vector / log-privacy testing only. **An independent third-party security and cryptography audit is mandatory before any public launch.**

---

## 1. Protected Assets
1. **User network payloads & destinations:** Inner IP packets traversing the bonded tunnel.
2. **Directional tunnel keys (`c2s`, `s2c`):** 32-byte ChaCha20-Poly1305 AEAD keys derived per session via X25519 + HKDF-SHA256.
3. **Device authentication credentials:** Refresh tokens (stored exclusively in Android Keystore AES-256-GCM via `SecretVault.kt`, never in Dart or `SharedPreferences`) and short-lived 15-minute access tokens.
4. **Server infrastructure & adjacent private networks:** VPS RFC1918 networks, cloud metadata endpoint (`169.254.169.254`), and SMTP abuse prevention.

---

## 2. Threat Matrix & Implemented Controls

| Threat | Vector | Control Implemented | Verification Status |
|---|---|---|---|
| Passive eavesdropping on Wi-Fi / Cellular | Untrusted ISP / cafe Wi-Fi | End-to-end RFC 8439 ChaCha20-Poly1305 AEAD (BouncyCastle 1.79 on Android, `golang.org/x/crypto` on Go) with 20-byte header bound as AAD; TLS 1.3 via Caddy for control plane | Cross-language vectors (`proto/vectors.json`) **PASS** on Kotlin; Go verification `UNVERIFIED` (no Go binary on host) |
| Active MITM / packet tampering / bad server key | Header/tag flip or rogue server | AEAD tag failure rejects frame silently on server; client emits `SEC-001` full-screen static warning, disables Back (`PopScope`), **never auto-retries** | Verified in `ProtocolAndReplayTest.kt` & `components_and_errors_test.dart` |
| Packet replay across multipath links | Attacker captures Wi-Fi frame and replays on Cellular | 64-packet sliding `ReplayWindow` shared across all `PathID`s per session; read-only `Seen` checked before AEAD, `Mark` called only after tag verification | Verified in `ProtocolAndReplayTest.kt` & `server/internal/proto/proto_test.go` |
| Unauthorized traffic / port scanning against `bondd` | Spoofed UDP/TCP datagrams | `BondEngine.HandleDatagram` drops unknown `SessionID` and unauthenticated frames **silently** (zero error response, zero amplification) | Implemented in `server/cmd/bondd/main.go` |
| IPv6 / DNS leak around VPN tunnel | Carrier IPv6 bypassing IPv4 tunnel | `BondVpnService` captures both `0.0.0.0/0` and `::/0`; inner IPv6 packets dropped cleanly inside `TunnelEngine` (ADR-0003); tunnel DNS pinned to `10.8.0.1` | Implemented in `BondVpnService.kt` & `TunnelEngine.kt`; external leak test `UNVERIFIED` (needs VPS) |
| Secret / PII leakage into logs or diagnostics | Crash logs, server logs, user bug reports | `ErrorMapper` copies only exception class name (never message); `redactDiagnostics()` strips IPv4, IPv6, MAC, SSIDs (500-case property test); Go `cmd/api` logs only `store.HashID` (12-char SHA-256 prefix) | Verified in Flutter & Kotlin unit tests + `api_test.go` |
| Tunnel client pivoting to VPS metadata or sending spam | Inner packets to `169.254.0.0/16`, RFC1918, TCP/25 | `infra/bondd-host.sh` enforces `nftables`/`iptables` `FORWARD DROP` rules for `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `169.254.0.0/16`, and TCP port 25 | Script authored; live VPS run `UNVERIFIED` |
| Cleartext HTTP downgrade in release app | MITM on API traffic | Cleartext `network_security_config.xml` exists **strictly under `src/debug/`**; release builds enforce HTTPS/TLS | Verified by source structure |

---

## 3. Static Privacy & Secret Audit
- **Dart storage check:** Zero refresh tokens or private keys written to `SharedPreferences` or `NetFuseDb` (SQLite stores only `UsageDaily`, `SessionLog` byte totals, and `ErrorLogTable` error codes + redacted context).
- **Vulnerability scans:** `govulncheck ./...` is `UNVERIFIED (Go not installed)`; `flutter pub outdated` recorded during Gate B.
