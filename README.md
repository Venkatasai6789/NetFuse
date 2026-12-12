<div align="center">

<img src="logo.png" alt="NetFuse Logo" width="96" />

# NetFuse

**Combine Wi-Fi, 5G/LTE, USB Ethernet, and Bluetooth into one faster, steadier Android connection.**

[![Platform](https://img.shields.io/badge/Android-10%2B%20(API%2029%2B)-3DDC84?style=flat-square&logo=android&logoColor=white)](app/android)
[![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?style=flat-square&logo=flutter&logoColor=white)](app/pubspec.yaml)
[![Kotlin](https://img.shields.io/badge/Kotlin-Native%20Core-7F52FF?style=flat-square&logo=kotlin&logoColor=white)](app/android/app/src/main/kotlin/com/netfuse/netfuse)
[![Go](https://img.shields.io/badge/Go-1.24%20Engine%20%26%20Server-00ADD8?style=flat-square&logo=go&logoColor=white)](server/go.mod)

</div>

---

NetFuse is an Android multi-link networking app built with **Flutter**, **Kotlin**, and **Go**. It keeps Wi-Fi and mobile data active simultaneously and supports two modes:

- **On-Device Boost (No VPS needed):** Multi-link HTTP downloader, Go BitTorrent engine (`torrentengine.aar`), and Media3 video streamer using per-interface socket binding.
- **VPS / VPN Bonding:** Whole-device encrypted tunnel (`VpnService` + `ChaCha20-Poly1305`) aggregating traffic through a self-hosted Go server (`bondd`).

---

## Screenshots

### Real Device (`vivo I2508` · Wi-Fi + 5G)

<table>
  <tr>
    <td align="center" width="33%">
      <img src="docs/screenshots/device_home_bonded.png" alt="Bonded Home Dashboard" width="220" />
      <br /><sub><b>Bonded Dashboard (Dark)</b><br/>159 Mbps combined Wi-Fi + 5G</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/device_home_light.png" alt="Bonded Home Light Theme" width="220" />
      <br /><sub><b>Bonded Dashboard (Light)</b><br/>187 Mbps · Frost theme</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/device_links_speedtest.png" alt="Combined Speed Test" width="220" />
      <br /><sub><b>Multi-Link Speed Test</b><br/>219↓ / 85.0↑ Mbps merged</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <img src="docs/screenshots/device_boost_downloading.png" alt="On-Device Multi-Link Boost" width="220" />
      <br /><sub><b>On-Device Boost</b><br/>123.1 Mbps (Wi-Fi + Mobile)</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/device_boost_player.png" alt="Media3 Stream Player" width="220" />
      <br /><sub><b>Media3 Stream Player</b><br/>Multi-link buffer &amp; PiP</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/screenshots/emu_link_detail.png" alt="Per-Link Telemetry" width="220" />
      <br /><sub><b>Per-Link Telemetry</b><br/>Live rate, RTT &amp; loss</sub>
    </td>
  </tr>
</table>

### App Walkthrough (`Android Emulator`)

<table>
  <tr>
    <td align="center" width="25%">
      <img src="docs/screenshots/emu_ob_welcome.png" alt="Onboarding Welcome" width="175" />
      <br /><sub><b>Onboarding</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/emu_boost.png" alt="Boost Downloader" width="175" />
      <br /><sub><b>Boost</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/emu_links.png" alt="Connections & Budgets" width="175" />
      <br /><sub><b>Connections</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/emu_usage.png" alt="Data Usage" width="175" />
      <br /><sub><b>Usage &amp; History</b></sub>
    </td>
  </tr>
</table>

---

## Highlights

- **Simultaneous Multi-Link Routing:** Keeps Wi-Fi and cellular radios alive together (`Network.bindSocket()`), supporting `Aggregate`, `Backup`, and `Off` roles per connection.
- **On-Device Downloader & Player:** Throughput-weighted HTTP range splitting, BitTorrent streaming with `moov` atom prioritization, and Jetpack Media3 playback with multi-audio/quality tracks.
- **Encrypted Multipath Tunnel:** X25519 key agreement, HKDF-SHA256, ChaCha20-Poly1305 AEAD, 4096-packet replay window, and automatic UDP → TCP fallback.
- **Smart Mode & Data Budgets:** Compares bonded throughput against the best single link, sets cellular to **Backup only** by default, and enforces daily mobile data caps.

---

## Measured Device Speed (`vivo I2508`)

| Test | Wi-Fi Only | Mobile 5G Only | NetFuse Combined |
|---|---|---|---|
| **80 MB HTTP Download** | `23.67 s` (`27.0 Mbps`) | `11.76 s` (`54.4 Mbps`) | **`8.32 s` (`76.9 Mbps`)** · Peak **`213.8 Mbps`** |
| **Bound TLS Speed Probe** | `35.5↓ / 50.1↑ Mbps` | `386.8↓ / 39.1↑ Mbps` | **`422.4↓ / 89.1↑ Mbps`** |

---

## Quick Start

### Android App
```powershell
cd app
flutter pub get
flutter test
cd android
.\gradlew.bat assembleDeviceDebug
adb install -r ..\build\app\outputs\flutter-apk\app-device-debug.apk
```

### Bonding Server (Optional, Docker)
```powershell
docker compose -f infra/docker-compose.yml up -d --build
```
Set your server URL (`http://<server-ip>:8080`) in **Settings → Server region**.

---

## Architecture & Docs

Flutter (`app/lib/`) manages UI, Riverpod state, and Drift storage over typed Pigeon bridges (`app/pigeons/`) to the Kotlin core (`BondVpnService`, `BoostService`, `NetworkOrchestrator`) and Go modules (`torrent-engine/`, `server/`).

- [Architecture Plan](docs/ARCHITECTURE_PLAN.md) · [Wire Protocol](proto/PROTOCOL.md) · [Threat Model](docs/THREAT_MODEL.md) · [Server Guide](docs/server.md)
