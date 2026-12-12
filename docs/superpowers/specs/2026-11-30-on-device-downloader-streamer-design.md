# NetFuse On-Device Multi-Link Downloader & Video Streamer — Design Spec

**Date:** 2026-11-30  
**Status:** Ready for Approval

---

## 1. Intent & Why

NetFuse currently merges Wi-Fi and Cellular IP paths using an Android `VpnService` (`BondVpnService`) + `TunnelEngine` + a remote Go VPS (`bondd`), which is required to bond traffic transparently for **external apps** (e.g., Chrome). However, most everyday users primarily want two things:
1. **Faster large-file downloads** (APKs, ISOs, videos, torrents).
2. **Buffer-free, high-quality online video streaming** (HLS/DASH/MP4 and video torrents).

For traffic originated **inside** NetFuse, no VPS is needed at all. NetFuse’s `NetworkOrchestrator` already holds concurrent Wi-Fi and Cellular `Network` handles, and `SpeedTestEngine` already achieves **422+ Mbps** combined throughput on-device via `Network.bindSocket()`. Adding an in-app multi-link Downloader and Video Streamer gives users zero-VPS, zero-server-cost speed for downloads and streaming, while keeping **VPS/VPN Mode** available whenever they want to bond external apps.

---

## 2. Goals, Non-Goals, and Anti-Goals

### Goals
- **Dual-Mode User Privilege:** Users can switch cleanly between **On-Device Boost Mode** (zero VPS; in-app Downloader & Video Streamer) and **VPS/VPN Mode** (external-app bonding via `bondd`).
- **Fast Multi-Link HTTP/HTTPS Downloads:** Parallel `Range` chunking across all active, permitted links (Wi-Fi + Cellular + USB/BT if present) with dynamic work-stealing and straggler hedging so fast links never stall behind slow ones.
- **Multi-Link BitTorrent + Sequential Torrent-to-Stream:** Download `.torrent` files / `magnet:` links across multiple interfaces and stream video torrents immediately while downloading.
- **Smooth High-Quality Video Streaming:** Built-in Jetpack Media3 (`ExoPlayer`) player supporting HLS (`.m3u8`), DASH (`.mpd`), progressive MP4/MKV, and local torrent streams with multi-link lookahead prefetching and adaptive buffering.
- **Constitution-Compliant Data Safety:** Respect per-link roles (`Aggregate` vs. `Backup only`) and daily data budgets, with a clear 1-tap prompt to temporarily include Cellular when it is set to `Backup only`.

### Non-Goals (v1)
- Built-in web browser / automatic web-page video sniffer (deferred to a future phase).
- Bypassing DRM or streaming inside external third-party apps (Netflix, native YouTube app, etc.) without VPS/VPN Mode.
- Running On-Device Boost downloads/streams simultaneously over the `BondVpnService` tunnel.

### Anti-Goals
- **Never** waste VPS bandwidth or add VPN tunnel overhead to in-app downloads/streams.
- **Never** silently burn metered Cellular data when Cellular is set to `Backup only` or over its daily budget.
- **Never** block the fast link waiting on a slow link’s static chunk tail (straggler stall).
- **Never** promise "2x speed" in UI copy or show raw exception strings on any screen.

---

## 3. Constraints

- **Architecture Guardrails (`ARCH`):**
  - Flutter (`app/lib/`) owns screens, navigation, state, and typed error presentation. It **never** touches sockets, filesystems for chunk assembly, or VPN/service lifecycles directly.
  - Kotlin (`app/android/`) owns `ConnectivityManager` network binding, foreground service lifecycle, `MultiLinkHttpDownloader`, Media3 `ExoPlayer` / `DataSource`, and the Go torrent bridge.
  - Typed error codes + redacted context only across the Pigeon bridge (`BondApi.g.kt` / `bond_api.g.dart` or a dedicated Pigeon service).
- **Mode Exclusivity:** On-Device Boost Mode and VPS/VPN Mode are **strictly mutually exclusive**. Starting an active download/stream in On-Device Mode disconnects `BondVpnService` (if running); connecting VPS/VPN Mode pauses active On-Device transfers (or prompts to pause before switching).
- **Design Fidelity:** All new UI (Home mode selector pill, 5th `Boost` tab in `NfTabBar`, Download/Stream queue, Video Player controls) must use `core/theme` tokens (`PALETTE` > `DS` > `FLOW` > `NAV` > `ARCH`) and existing `Nf*` components.

---

## 4. Approaches Considered

1. **Approach 1: Kotlin HTTP/Media3 + Go `anacrolix/torrent` (`.aar` via `gomobile`) — Selected**
   - *How:* Kotlin handles HTTP chunking (`OkHttp` per-`Network` + `FileChannel`) and Media3 `ExoPlayer` (`MultiLinkDataSource`). Go `anacrolix/torrent` compiled to an Android `.aar` via `gomobile` handles BitTorrent/DHT/magnets and sequential streaming, passing its peer dialer socket FDs to Kotlin’s `Network.bindSocket()`.
   - *Trade-off:* Adds a `gomobile` `.aar` build step and ~12–18 MB APK size, but gives true per-interface socket binding for both HTTP and BitTorrent plus native sequential `Reader` streaming without fighting C++ routing.
2. **Approach 2: Kotlin HTTP/Media3 + `libtorrent4j` with Local SOCKS5 Proxy**
   - *Trade-off:* Avoids `gomobile`, but requires an in-process Kotlin SOCKS5 proxy to bind `libtorrent4j` TCP sockets per-interface, adds an extra local hop, and struggles with UDP/uTP/DHT interface binding.
3. **Approach 3: Pure Kotlin Everything (Custom BitTorrent Engine)**
   - *Trade-off:* Zero native binaries, but re-implementing BEP-3/5/9/29, magnet metadata, and sequential piece deadlines from scratch carries high risk and schedule cost.

---

## 5. Decided Architecture & Technical Design

### 5.1 Navigation & Mode Switching (Flutter)
- **Home Screen Mode Selector:** A 2-way `NfSegmented` mode pill near the top of `HomeScreen`: **On-Device Boost** (zero VPS) vs. **VPS / VPN** (external apps). Switching modes when the other mode is active stops/pauses the active session cleanly (with a 1-tap confirmation sheet if a download/VPN session is live).
- **5th Tab (`Boost`) in `NfTabBar`:** Add a `Boost` tab alongside `Home`, `Links`, `Usage`, and `Settings`.
  - **Browsable Anytime:** Users can still browse their local Library and play already-downloaded files while `VPS / VPN` is active. Starting a new boosted download/stream while `VPS / VPN` is connected triggers a 1-tap confirmation sheet (*"Disconnect VPS/VPN and switch to On-Device Boost?"*).
  - **Input bar / FAB:** Paste URL (`http`/`https`/`.m3u8`/`.mpd`/`magnet:`), optional collapsible headers (`Referer`, `Cookie`, `User-Agent`), pick `.torrent` file, or receive links via Android Share-sheet (`ACTION_SEND` / `ACTION_VIEW`).
  - **Queue & Library:** Active downloads (with per-link live speed split: e.g., Wi-Fi vs. Cellular share bar), completed files, and active/recent streams.
  - **Cellular Prompt & Mid-Transfer Cutoff:** If Cellular is `Backup only` when starting a download/stream, show a per-item 1-tap prompt: *"Use Cellular for this download/stream?"* (respecting daily budgets). If Cellular hits its daily budget mid-transfer, gracefully abort Cellular sockets and continue on Wi-Fi without failing the job.

### 5.2 Multi-Link HTTP/HTTPS Downloader (Kotlin)
- **Per-Network Connection Pools:** Maintain one persistent `OkHttpClient` per active `Network` (bound via `network.socketFactory` and `Dns { network.getAllByName(it).toList() }`, with `ConnectionPool` sized to max workers per interface) to eliminate repeated TCP/TLS handshakes and support HTTP/2 multiplexing where available.
- **Staging Storage & `MediaStore` Export:** Stage active multi-threaded downloads in app-private storage where `Os.posix_fallocate(fd, 0, totalBytes)` and concurrent positional `FileChannel.write(ByteBuffer, position)` (`pwrite` semantics, no shared file-pointer lock) work reliably across all Android OEMs. Upon completion, export/register the file into public `Downloads/` via `MediaStore` (and clean up the staged copy).
- **Dynamic Chunking, Work Stealing, Hedging & IP-Locked CDN Fallback:**
  - Probe `HEAD` (or `Range: bytes=0-0`) for `Content-Length` and `Accept-Ranges: bytes`. (If `Accept-Ranges` is unsupported, fall back gracefully to single-stream download on the fastest permitted link.)
  - If a signed CDN URL is IP-locked (returns `401`/`403` on a secondary interface), automatically exclude that interface for the job and continue on the working link(s) instead of failing.
  - Size initial worker concurrency sub-linearly (e.g., `clamp(round(sqrt(sizeMB)), 2, maxWorkers)` with a `4–5 MB` minimum chunk floor, `4 KB`-aligned).
  - **Work Stealing:** Each worker tracks `currentOffset` and `stopAt` atomically. When a fast link (e.g., 300 Mbps 5G) finishes its chunk while a slower link (e.g., 35 Mbps Wi-Fi) still has a large remaining range, split the slow worker’s remaining range in half (`4 KB`-aligned), lower its `stopAt`, and hand the stolen tail to the fast worker.
  - **Work Hedging:** When a straggler chunk is too small to split, spawn a hedged duplicate request on the idle fast link from `currentOffset` (capped at 1 hedge per chunk, deduplicated via atomic `sharedMaxOffset`).
  - **Stall Collapse:** Cancel workers whose sliding-window throughput collapses and re-queue `currentOffset..stopAt` to healthy links.

### 5.3 Multi-Link Video Streamer (Kotlin + Media3)
- **Player & Rendering:** Jetpack Media3 (`ExoPlayer`) rendered inside Flutter (`Texture` / `PlatformView`) with NetFuse `Nf*` overlay controls (inline, fullscreen rotation, and Picture-in-Picture support), backed by `MediaSessionService` and Media3's FFmpeg audio extension (so MKV/AC-3/DTS torrent audio plays reliably). Supports HLS, DASH, progressive MP4/MKV, and local torrent HTTP streams.
- **`DefaultLoadControl` Tuning:** Configure `prioritizeTimeOverSizeThresholds(true)` for high-bitrate 1080p/4K streams, `bufferForPlaybackMs = 1_000`, `bufferForPlaybackAfterRebufferMs = 3_000`, `minBufferMs = 50_000`, `maxBufferMs = 50_000`, and `backBufferDurationMs = 15_000` (`retainBackBufferFromKeyframe = true`).
- **Deadline-Aware Multi-Link `DataSource` (MP-DASH Pattern):**
  - Custom Media3 `DataSource` / local prefetch proxy that routes lookahead HLS/DASH segments (or progressive MP4 chunks) onto the preferred unmetered link (Wi-Fi) first, and dispatches urgent deadline-critical segments (or work-steals/hedges stalled segments) onto Cellular (when opted in / `Aggregate`) when Wi-Fi cannot meet the playback buffer deadline.

### 5.4 Multi-Link BitTorrent & Torrent-to-Stream (Go `anacrolix/torrent` `.aar`)
- **Per-Interface Socket Binding:** Configure `anacrolix/torrent`’s custom `Dialer` / `Listen` to invoke a Kotlin/JNI callback that binds each outbound TCP/uTP socket FD via `Network.bindSocket()` across permitted `Network`s (weighted by live link throughput).
- **Seeding, Multi-File Picker & Cache Lifecycle:**
  - Stop seeding automatically when a torrent download completes or a stream closes (protecting battery and Cellular data), with an optional per-item *"Seed on Wi-Fi"* toggle.
  - For multi-file torrents, pause after metadata resolves and show a file-picker sheet (pre-selecting the largest video file).
  - Stream-only torrents use an LRU temporary cache that auto-evicts unless the user taps *"Keep offline"*.
- **Sequential Streaming & `moov` Atom Prioritization:**
  - Serve the selected video file over a localhost HTTP range endpoint (`127.0.0.1:<port>/stream/<id>`) to Media3 `ExoPlayer`.
  - Use `Reader.SetReadaheadFunc()` (scaling readahead linearly with contiguous playback) and `Reader.SetResponsive()` so `Read()` returns received data without waiting for full-piece SHA-1 completion.
  - On stream start for MP4/MOV files, briefly prioritize the **first piece(s)** (`ftyp`) and **tail pieces** (last ~2–5 MB for the `moov` atom) before focusing `PiecePriorityNow` + `PiecePriorityReadahead` on the playback cursor.

### 5.5 Background Execution & Telemetry
- Run active On-Device transfers in a dedicated Kotlin foreground service (`BoostService` or shared `NetFuseForegroundService`) with notification progress, pause/resume/cancel actions, and per-link byte accounting fed into `DailyUsageStore.kt` and `LiveTrafficMonitor.kt`.

---

## 6. Left to the Builder

- Exact Pigeon schema definitions (`pigeons/`), Drift/SQLite table schemas (`netfuse_db.dart`) for persisted download/stream history, and `gomobile` Gradle build integration details.
- Exact `Nf*` widget composition for the `Boost` tab, download detail sheet, and fullscreen/inline Media3 video player UI.
- Exact chunk size constants, stall timeout thresholds, and retry/backoff curves (within the bounds above).
