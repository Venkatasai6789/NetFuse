# Docker Container + External-App Tunnel Setup Evidence

## Implemented Code & Config Changes
1. **`server/cmd/bondd`**:
   - Added Linux kernel `/dev/net/tun` support (`server/cmd/bondd/tun_linux.go`, `server/cmd/bondd/tun_stub.go`) opening `nf-tun0` (`10.8.0.1/16`, MTU `1280`) when `NF_TUN_DEVICE` is set.
   - Added internal HTTP session-sync control API (`server/cmd/bondd/control.go`) on `NF_INTERNAL_ADDR` (`:9103`) wired into `server/cmd/bondd/main.go`.
2. **`server/cmd/api/main.go` & `server/go.sum`**:
   - Added `NF_BONDD_CONTROL_URL` (`http://bondd:9103`) session create/rekey/delete sync, `NF_TCP_PORT` (`8443`), and dynamic request-host endpoint resolution when `NF_PUBLIC_HOST` is blank.
   - Generated `server/go.sum` via `go mod tidy` (`golang:1.24-alpine`) and updated `server/Dockerfile` to copy `go.mod` + `go.sum`.
3. **`infra/`**:
   - Added `server/docker/bondd-entrypoint.sh` configuring `nftables` MASQUERADE NAT (`10.8.0.0/16`) and DNS DNAT (`10.8.0.1:53 -> unbound:53`) before launching `netfuse-bondd`.
   - Updated `infra/bondd-host.sh` and `infra/docker-compose.yml`.
4. **Android Client**:
   - Updated `TunnelEngine.kt`, `BondVpnService.kt`, `network_security_config.xml` (debug), and `settings_screen.dart`.

## Verified Results
- **Flutter & Android**:
  - `flutter analyze`: **0 issues found**
  - `flutter test`: **51/51 passed**
  - `.\gradlew.bat testDeviceDebugUnitTest assembleDeviceDebug`: **BUILD SUCCESSFUL**
- **Go Test Suite (`docker run ... golang:1.24-alpine go test -v ./...`)**:
  - `cmd/api`: `TestControlPlaneLifecycleKeyAgreementAndPrivacyLogs` **PASS**
  - `cmd/bondd`: `TestBondEngineMultipathProbeRekeyAndReturnRouting` **PASS**
  - `internal/proto`: `TestSharedProtocolVectors`, `TestTamperAndReplay`, `FuzzParseAndOpen` **PASS**
  - `internal/reorder`: `TestReorderStrictlyMonotonicUnderLossAndJitter` **PASS**
  - `internal/sched`: `TestSchedulersRespectRolesBudgetsAndECF` **PASS**
- **Docker Compose Runtime (`docker compose -f infra/docker-compose.yml up -d --build`)**:
  - All 4 containers running (`infra-api-1`, `infra-bondd-1`, `infra-caddy-1`, `infra-unbound-1` healthy).
  - `bondd` created `nf-tun0` (`10.8.0.1/16`, MTU `1280`), applied `nftables` NAT/DNAT (`10.8.0.1:53 -> 172.18.0.2:53`) + MASQUERADE (`eth0`), and opened internal control `:9103`.
  - Control-plane smoke test (`POST /v1/devices` -> `POST /v1/sessions` -> `DELETE /v1/sessions/{id}`) synced create/delete into `bondd`.
  - End-to-end encrypted data-plane probe: `UDP PROBE_ACK OK`, `TUNNEL DNS ROUND-TRIP OK (10.8.0.1 -> 10.8.0.4, 89 bytes inner IPv4)` through `bondd -> nf-tun0 -> nftables DNAT/MASQUERADE -> unbound`, and `TCP FALLBACK (:8443) PROBE_ACK OK`.

## Live Hardware + Docker Verification (30 Nov 2026 — `vivo I2508`)
- **Automated Checks (post-final-edit)**:
  - `flutter analyze`: **0 issues found**
  - `flutter test`: **61/61 tests passed** (0 skipped/relaxed)
  - `.\gradlew.bat testDeviceDebugUnitTest assembleDeviceDebug`: **26/26 Kotlin JUnit tests passed** (`BondServerProberTest`: 3, `ErrorMapperAndCrashTest`: 3, `LinkValidationPolicyTest`: 3, `LiveTrafficMonitorTest`: 6, `ProtocolAndReplayTest`: 4, `SchedulerAndSmartModeTest`: 5, `TunnelStateMachineTest`: 2; 0 failures, 0 skipped), **BUILD SUCCESSFUL**
  - Go suite (`golang:1.24-alpine go test -v ./...`): all packages pass (`cmd/api`, `cmd/bondd`, `internal/proto`, `internal/reorder`, `internal/sched`) with `ReplayWindow(4096)` and `infra-api-1`/`infra-bondd-1` rebuilt and running.
- **Server Region Honest Probing (`BondServerProber`)**:
  - `192.168.31.250` -> rejected (`OFFLINE` / `Server unreachable — not saved`).
  - `999.999.999.999` -> rejected (`Invalid server IP or URL`).
  - `192.168.31.101` -> verified (`VERIFIED` mint badge in `live-v2-server-region-verified.png`, `15 ms` on `Wi-Fi · 5 GHz OK`, `AIRTEL · MOBILE DATA NO ROUTE` because a private RFC1918 LAN IP is unreachable over cellular WAN).
- **Live External-App (Chrome) + `bondd` Tunnel (`vivo I2508` -> `192.168.31.101`)**:
  - Connected `vivo I2508` stably over `Wi-Fi · 5 GHz` to Docker `bondd` (`sess_782c156a535d204e`, inner IP `10.8.0.7`, and on final v4 build `10.8.0.4`) with zero `RECONNECTING` / false `SIGN IN` drops (`live-v2-home-connected.png`, `live-v4-home-connected.png`, `live-v4-home-post-chrome.png`).
  - Launched Chrome on `https://fast.com` routed via NetFuse TUN -> `TunnelEngine` -> Docker `bondd` (`nf-tun0`): earlier session `10.8.0.7` transferred `bytesIn=10,050,059` (`15,302` pkts) / `bytesOut=11,296,349` (`14,388` pkts); final v4 build `10.8.0.4` transferred `bytesIn=166,046` (`1,137` pkts) / `bytesOut=1,904,175` (`1,781` pkts), `nf-tun0 RX 136,874 B / TX 2,246,793 B`.
- **Live Individual & Combined Multi-Link Speed Verification on `vivo I2508` (final v4 build)**:
  - **Combined (`live-v4-links-banner.png`)**: `Merged live speed: ↓ 219 Mbps · ↑ 85.0 Mbps` measured simultaneously via bound `Network.bindSocket` TLS streams (`Wi-Fi · 5 GHz`: `↓ 38.8 Mbps / ↑ 62.7 Mbps` @ `113 ms`; `airtel · Mobile data`: `↓ 180 Mbps / ↑ 22.4 Mbps` @ `39 ms`).
  - **Individual (`live-v4-airtel-tested.png`)**: `Test this connection` on `airtel · Mobile data` measured `Down 308 Mbps · Up 22.4 Mbps · RTT 57 ms · MTU 1280 bytes`.
- **Live 2-Path Docker `bondd` Probe (final server build)**:
  - `verify_2path_docker.go` inside `infra_default` sent 180 real encrypted DNS TXT queries split 50/50 (`pathId=0`: `91` pkts / `8,476 B` in, `181` pkts / `19,528 B` out; `pathId=1`: `91` pkts / `8,476 B` in, `1` probe ACK out via `unbound` due to Wi-Fi ECF unmetered bias under 20 KB burst; `TestBondEngineMergesTrafficAcrossTwoAggregatePathsAndRespectsBackupRole` verifies full bulk return splitting).
- **Simultaneous Wi-Fi + Cellular 2-Link Hardware Merge to `bondd` (`UNVERIFIED`)**:
  - `curl` over Airtel `rmnet_data3` / `rmnet_data4` timed out against `<home-wan-ipv4>:8080` and `[<home-wan-ipv6>]:8080` because the home router firewall drops unsolicited inbound WAN packets, and `192.168.31.101` is private RFC1918 LAN (`100.0%` UDP/TCP probe loss from cellular WAN). Live on-phone 2-radio Chrome merging requires either a public cloud VPS or router port-forwarding (`8080/tcp`, `51820/udp`, `8443/tcp`).
