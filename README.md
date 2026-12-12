<div align="center">

<img src="logo.png" alt="NetFuse Logo" width="104" />

# NetFuse

**Combine Wi-Fi, 5G/LTE, USB Ethernet, and Bluetooth into one faster, steadier Android connection.**

[![Platform](https://img.shields.io/badge/Android-10%2B%20(API%2029%2B)-3DDC84?style=flat-square&logo=android&logoColor=white)](app/android)
[![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?style=flat-square&logo=flutter&logoColor=white)](app/pubspec.yaml)
[![Kotlin](https://img.shields.io/badge/Kotlin-Native%20Core-7F52FF?style=flat-square&logo=kotlin&logoColor=white)](app/android/app/src/main/kotlin/com/netfuse/netfuse)
[![Go](https://img.shields.io/badge/Go-1.24%20Engine%20%26%20Server-00ADD8?style=flat-square&logo=go&logoColor=white)](server/go.mod)

</div>

---

NetFuse is an Android multi-link networking application built with **Flutter**, **Kotlin**, and **Go**. It keeps Wi-Fi and mobile data active at the same time and offers two modes:

- **On-Device Boost (No VPS needed):** Splits HTTP downloads across interfaces, runs an embedded Go BitTorrent engine (`torrentengine.aar`), and streams video via Media3 using per-interface socket binding.
- **VPS / VPN Bonding:** Routes device traffic through a Kotlin `VpnService` (`BondVpnService`) with `X25519` + `ChaCha20-Poly1305` encryption to a self-hosted Go bonding server (`bondd`).

---

## Application Screenshots

### Live Hardware Captures (`vivo I2508` · Wi-Fi + 5G)

<table>
  <tr>
    <td align="center" valign="top" width="33%">
      <img src="docs/screenshots/device_home_bonded.png" alt="Bonded Home Dashboard (Dark)" width="220" />
      <br /><b>Bonded Dashboard (Obsidian Dark)</b>
      <br /><sub>Live 159 Mbps combined speed across Wi-Fi and Airtel 5G with real-time download, upload, latency, and packet-loss sparklines.</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/screenshots/device_home_light.png" alt="Bonded Home Dashboard (Light)" width="220" />
      <br /><b>Bonded Dashboard (Frost Light)</b>
      <br /><sub>Light-theme dashboard displaying 187 Mbps bonded throughput, the On-Device / VPS mode toggle, and Smart Mode status.</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/screenshots/device_links_speedtest.png" alt="Combined Multi-Link Speed Test" width="220" />
      <br /><b>Multi-Link Speed Test</b>
      <br /><sub>Per-connection and merged speed test measuring Wi-Fi (38.8↓ / 62.7↑ Mbps) and 5G (180↓ / 22.4↑ Mbps) together at 219↓ / 85.0↑ Mbps.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" valign="top" width="33%">
      <img src="docs/screenshots/device_boost_downloading.png" alt="On-Device Multi-Link HTTP Boost" width="220" />
      <br /><b>On-Device HTTP Boost (No VPS)</b>
      <br /><sub>Multi-link download splitting a file across Wi-Fi (54.5 Mbps) and Mobile 5G (68.5 Mbps) simultaneously for 123.1 Mbps total speed.</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/screenshots/device_boost_player.png" alt="Media3 Multi-Link Video Player" width="220" />
      <br /><b>Media3 Stream Player</b>
      <br /><sub>Built-in adaptive video player showing multi-link buffer health (<code>WI-FI + 5G</code>), Picture-in-Picture, audio track selection, and quality controls.</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <img src="docs/screenshots/emu_link_detail.png" alt="Per-Link Telemetry" width="220" />
      <br /><b>Individual Connection Telemetry</b>
      <br /><sub>Detailed per-link screen with live download/upload rates, RTT latency, packet loss, and historical speed charts.</sub>
    </td>
  </tr>
</table>

### App Screens (`Android Emulator`)

<table>
  <tr>
    <td align="center" valign="top" width="25%">
      <img src="docs/screenshots/emu_ob_welcome.png" alt="Onboarding Welcome" width="180" />
      <br /><b>Onboarding</b>
      <br /><sub>11-step guided setup with custom 3D artwork, privacy controls, and connection discovery.</sub>
    </td>
    <td align="center" valign="top" width="25%">
      <img src="docs/screenshots/emu_boost.png" alt="Boost Tab" width="180" />
      <br /><b>Boost Tab</b>
      <br /><sub>Paste any HTTP URL, video stream, or magnet/.torrent file to download or stream without a VPS.</sub>
    </td>
    <td align="center" valign="top" width="25%">
      <img src="docs/screenshots/emu_links.png" alt="Connections & Daily Budget" width="180" />
      <br /><b>Connections &amp; Budgets</b>
      <br /><sub>Switch each link between Aggregate, Backup, or Off and set daily mobile data caps.</sub>
    </td>
    <td align="center" valign="top" width="25%">
      <img src="docs/screenshots/emu_usage.png" alt="Data Usage Ledger" width="180" />
      <br /><b>Usage Ledger</b>
      <br /><sub>Track daily and 30-day data consumption broken down by Wi-Fi, Mobile, and Ethernet.</sub>
    </td>
  </tr>
</table>

---

## Key Features

- **Simultaneous Multi-Network Binding:** Keeps Wi-Fi and cellular radios active together via `ConnectivityManager.requestNetwork()` and `Network.bindSocket()`.
- **On-Device Boost & Streaming:** Throughput-weighted HTTP range slicing, Go `anacrolix/torrent` streaming with `moov` atom prioritization, and Media3 playback.
- **Encrypted Multipath Tunnel:** Ephemeral `X25519` key exchange, `ChaCha20-Poly1305` AEAD, 4096-packet sliding replay window, and automatic UDP → TCP fallback.
- **Cost & Reliability Guardrails:** Cellular defaults to **Backup only** with daily data limits, Smart Mode best-single fallback, and Android Keystore secret storage.

---

## Measured Speed (`vivo I2508`)

| Benchmark | Wi-Fi Only | Mobile 5G Only | NetFuse Combined |
|---|---|---|---|
| **80 MB HTTP Download** | `23.67 s` (`27.0 Mbps`) | `11.76 s` (`54.4 Mbps`) | **`8.32 s` (`76.9 Mbps`)** · Peak **`213.8 Mbps`** |
| **Bound TLS Speed Probe** | `35.5↓ / 50.1↑ Mbps` | `386.8↓ / 39.1↑ Mbps` | **`422.4↓ / 89.1↑ Mbps`** |

---

## Quick Start

```powershell
# 1. Run Flutter tests & build Android APK
cd app
flutter pub get
flutter test
cd android
.\gradlew.bat assembleDeviceDebug
adb install -r ..\build\app\outputs\flutter-apk\app-device-debug.apk
```

```powershell
# 2. Optional: start the self-hosted Go bonding server (Docker)
docker compose -f infra/docker-compose.yml up -d --build
```

---

## Architecture & Documentation

Flutter (`app/lib/`) handles UI, Riverpod state, and Drift persistence over typed Pigeon bridges (`app/pigeons/`) to the Kotlin core (`BondVpnService`, `BoostService`, `NetworkOrchestrator`) and Go engines (`torrent-engine/`, `server/`).

- [Architecture Plan](docs/ARCHITECTURE_PLAN.md) · [Wire Protocol](proto/PROTOCOL.md) · [Threat Model](docs/THREAT_MODEL.md) · [Server Guide](docs/server.md)
