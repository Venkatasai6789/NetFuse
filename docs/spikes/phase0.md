# Phase 0 Hardware & Transport Spike Report (ARCH §17 · Prompt 16)

> **Target Test Device Recorded:** `vivo I2508` · Android 17 (API 37, `arm64-v8a`)  
> **Target `minSdk`:** `29` (Android 10, recorded in `docs/adr/0001-decisions.md` & `app/android/app/build.gradle.kts`)  
> **Overall Execution Status:** `UNVERIFIED` (echo server `server/cmd/echo/main.go` and `NetworkOrchestrator` bound-socket implementation ready; physical two-network / VPS live capture pending user execution of `docs/device/16.md`).

---

## Spike (a) — Simultaneous Wi-Fi + Cellular Up (`ConnectivityManager.requestNetwork`)
- **Question:** Does Android keep `TRANSPORT_CELLULAR` active concurrently while `TRANSPORT_WIFI` is the default route on `vivo I2508`?
- **Method:** `NetworkOrchestrator` issues `cm.requestNetwork(cellularReq, cellularCallback)` and pins one `DatagramSocket` via `vpnService.protect(s)` + `network.bindSocket(s)` per network, sending numbered probes to `server/cmd/echo` for 60 s.
- **Expected Go Criterion:** Both sockets transmit and receive continuously for 60 s and echo returns **two distinct public source IP addresses**.
- **Result:** `UNVERIFIED (awaiting live run against server/cmd/echo on two networks)`
- **Go / No-Go:** Pending `docs/device/16.md` Steps 1–2.

## Spike (b) — Background Stability & OEM Power Management
- **Question:** Does the `specialUse` VPN foreground service survive screen-off and app swipe-away on `vivo I2508` (Funtouch OS / OriginOS)?
- **Method:** Start `BondVpnService` in `device` flavour, swipe app from recents, observe ongoing notification and 60 s packet continuity.
- **Result:** `UNVERIFIED (awaiting on-device soak in docs/device/15.md & 16.md)`
- **Mitigation Implemented:** `OB-06` / `S-53` OEM battery guide + `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` + `SYS-001` killed-service detection via `DesiredStateStore`.

## Spike (c) — USB-C Ethernet Adapter (`TRANSPORT_ETHERNET`)
- **Question:** Does `TRANSPORT_ETHERNET` appear as an independent `Network` alongside Wi-Fi and Cellular?
- **Method:** Plug a USB-C Ethernet dongle into the test device while Wi-Fi and mobile data are on; inspect `LinkRegistry` snapshot on Links tab (`S-20`).
- **Result:** `UNVERIFIED (requires physical USB-C Ethernet adapter)`
- **Fallback:** Unknown / unsupported adapter emits `USB-001` toast without disrupting existing links.

## Spike (d) — Bluetooth PAN & USB-Tethered Relay Phone
- **Question:** Can Bluetooth PAN (`TRANSPORT_BLUETOOTH`) or a second phone over USB tethering serve as an auxiliary path?
- **Method:** Pair Bluetooth tethering device / connect USB-tethered relay phone; observe `NetworkOrchestrator` callback & echo RTT/throughput.
- **Result:** `UNVERIFIED (requires secondary Bluetooth/USB relay handset)`
- **Fallback:** Failed PAN emits `BT-001` toast.

## Spike (e) — Server-Side Glorytun / Multipath Baseline (User-Run Server Task)
- **Question:** What single-flow and multi-flow throughput overhead does UDP bonding incur on the target VPS?
- **Exact Server Commands for User Verification (run on Linux VPS, NOT on build host):**
  ```bash
  # 1. Start echo & bondd on VPS (UDP 9000 for echo, UDP 51820 for bondd)
  go run ./cmd/echo &
  sudo ./infra/bondd-host.sh
  # 2. Measure single-path baseline vs 8-stream iperf3 through TUN gateway (10.8.0.1)
  iperf3 -s -B 10.8.0.1
  # From client through bonded tunnel:
  iperf3 -c 10.8.0.1 -P 8 -t 60
  ```
- **Result:** `UNVERIFIED (awaiting VPS deployment)`
