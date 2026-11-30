# NetFuse Multipath Lab & Shaping Notes (ARCH §16 · Prompt 19)

> **Status:** Per-path `tc netem` / `tbf` shaping tests are **`BLOCKED`** on the current build workstation (requires a Linux dual-uplink lab router or multi-NIC Linux host + VPS). Live dual-network tests on physical phone (`vivo I2508` over real Wi-Fi + Cellular) are tracked in `docs/device/19.md`.

---

## 1. Per-Path Emulation Commands (Linux Lab Host / Dual-Uplink Router)

When a Linux host with two uplink interfaces (`eth1`, `eth2`) is available, emulate asymmetric latency, loss, and bandwidth caps:

```bash
# Path 1 (eth1): 40 ms +/- 10 ms jitter, 1% random loss
sudo tc qdisc replace dev eth1 root netem delay 40ms 10ms loss 1%

# Path 2 (eth2): 20 Mbps token bucket cap
sudo tc qdisc replace dev eth2 root tbf rate 20mbit burst 32kbit latency 400ms

# Multi-flow throughput verification through tunnel gateway (10.8.0.1)
iperf3 -c 10.8.0.1 -P 8 -t 60

# Cleanup qdiscs after lab run
sudo tc qdisc del dev eth1 root
sudo tc qdisc del dev eth2 root
```

## 2. Automated Chaos Wi-Fi Flapping (Windows PowerShell + ADB)

Run `infra/chaos-wifi.ps1` against the paired Android phone while connected in `device` flavour:

```powershell
pwsh -NoProfile -File infra\chaos-wifi.ps1 -DurationMinutes 30
```

## 3. Target Acceptance Metrics (`ARCH` §19)

| Metric | Target | Measured Result | Status |
|---|---|---|---|
| Time to `BONDED` (Wi-Fi + Cellular) | ≤ 3 s | — | `UNVERIFIED` (awaiting VPS + phone run) |
| Many-flow goodput gain (`iperf3 -P 8`, similar links) | ≥ 1.6× best single link | — | `BLOCKED` (awaiting VPS + dual-link run) |
| Unequal-link Smart Mode protection | Never worse than best single link (`PERF-001`) | Unit-tested in `SchedulerAndSmartModeTest` | `UNVERIFIED` on live RF |
| Mid-download Wi-Fi drop failover | Active TCP survives; banner ≤ 2 s | — | `UNVERIFIED` |
| 30-min chaos soak & 2-hour soak | 0 crashes, 0 stuck phases | — | `UNVERIFIED` |
| Battery overhead (1 h screen-off bonded vs single) | ≤ 8%/h delta | — | `UNVERIFIED` |
