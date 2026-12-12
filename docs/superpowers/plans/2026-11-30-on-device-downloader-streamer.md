# On-Device Multi-Link Downloader & Video Streamer Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a zero-VPS On-Device Multi-Link HTTP/Torrent Downloader and Media3 Video Streamer alongside NetFuse’s existing VPS/VPN Mode, with a mutually exclusive mode switcher on `HomeScreen` and a dedicated `Boost` tab in `NfTabBar`.

**Architecture:** Flutter (`app/lib/`) owns the `HomeScreen` mode switch, the 5th `Boost` tab UI, Drift-persisted Queue/Library state, and Media3 overlay controls (`Nf*` tokens), communicating exclusively via typed Pigeon APIs (`BoostHostPort` / `RealBoostHostApi` / `FakeBoostHostApi`). Kotlin (`app/android/`) owns `BoostService` (`dataSync` foreground service + `ModeCoordinator` enforcing mutual exclusivity with `BondVpnService`), per-`Network` `OkHttpClient` pools with dynamic chunk work-stealing/hedging (`FileChannel.write` + `Os.posix_fallocate` + `MediaStore` export), Media3 `ExoPlayer` (`AndroidView` `PlayerView` or `Texture` + `MediaSessionService` + PiP) with an MP-DASH deadline-aware `MultiLinkDataSource`, and a Go `anacrolix/torrent` `.aar` (`gomobile`) whose peer/UDP dialer binds sockets via Kotlin’s `Network.bindSocket()` using `ParcelFileDescriptor.fromFd()`. All existing `BondVpnService`, `TunnelEngine`, `LinksScreen`, `UsageScreen`, `SettingsScreen`, and `server/` behavior remains untouched.

**Tech Stack:** Flutter 3.50 / Dart 3.14 / Riverpod / Drift (`schemaVersion = 2`) / GoRouter / Pigeon · Kotlin / Coroutines / OkHttp 4 / Jetpack Media3 (`ExoPlayer`, `MediaSession`, `org.jellyfin.media3:media3-ffmpeg-decoder`) · Go 1.24 + `anacrolix/torrent` + `gomobile` (NDK `28.2.13676358`).

**Spec:** [2026-11-30-on-device-downloader-streamer-design.md](../specs/2026-11-30-on-device-downloader-streamer-design.md)

## Global Constraints
- Flutter never touches sockets, chunk filesystems, or VPN/service lifecycles; Kotlin sends typed error codes + redacted context only (registered in `TunnelError.kt`, `app_failure.dart`, `error_presentation.dart`, `app_*.arb`).
- On-Device Boost Mode and VPS/VPN Mode (`BondVpnService`) are strictly mutually exclusive; `ModeCoordinator` guards both `BoostService` start and `BondVpnService` start (`NetFuseBridge.connect()` and `BootReceiver`), and `stopForBoostMode()` persists `desiredConnected = false` synchronously before `stopSelf()`.
- Cellular defaults to `Backup only` and daily budgets are enforced via a single authoritative byte-accounting path (no `LiveTrafficMonitor` + `DailyUsageStore` double-counting); mid-transfer budget exhaustion drops Cellular gracefully and continues on Wi-Fi.
- Never alter existing `BondVpnService`, `TunnelEngine`, `LinksScreen`, `UsageScreen`, `SettingsScreen`, or `server/` functionality.
- All UI uses `core/theme` tokens (`PALETTE` > `DS` > `FLOW` > `NAV` > `ARCH`), passes `no_raw_colors_test.dart` and `purge_list_test.dart` (use `NfTextField`, `NfIconData`, `Nf*` controls), preserves 360 dp overflow safety at `2.0×` text scale, and keeps `152 dp + bottom inset` scroll clearance above `NfTabBar`.

## Review Focus
1. **IP-locked signed CDN URLs (`401`/`403` on secondary link):** Secondary link returns `401` or `403` while primary link succeeds -> exclude that link for the active job and complete on remaining links without failing.
2. **Server without `Accept-Ranges: bytes`, missing `Content-Length`, or stall collapse:** Fall back cleanly to single-stream download on the fastest permitted link; cancel workers whose sliding-window throughput collapses and re-queue `currentOffset..stopAt` to healthy links.
3. **Cellular daily budget hit mid-transfer (no double-counting):** Single authoritative byte-accounting updates `ManagedPath.bytesUsedToday` + `DailyUsageStore`; hitting budget aborts only Cellular sockets, re-queues their ranges to Wi-Fi, and keeps the job running.
4. **Unoptimized MP4 torrent (`moov` atom at file tail) & `127.0.0.1` loopback stream:** Prioritize first pieces + last ~3 MB tail pieces on stream start before shifting `PiecePriorityNow` + `PiecePriorityReadahead` to byte `0`; `MultiLinkMediaDataSource` bypasses `NetworkHttpPool` for `127.0.0.1` loopback URLs.
5. **360 dp `NfTabBar` 5-tab layout & `NfSegmented` at `2.0×` text scale + `VPS / VPN` conflict:** 5 tabs (`Home`, `Boost`, `Links`, `Usage`, `Settings`) and `HomeScreen` mode pill render with zero overflow/clipping at 360×640 and 2.0× text scale; tapping Download/Stream while `BondVpnService` is active prompts a 1-tap VPN disconnect confirmation sheet; `/boost` is whitelisted in `normalizeDeepLink`.

---

### Task 1: Pigeon Bridge, Typed Errors, Manifest Permissions & Mode Exclusivity (`ModeCoordinator` + `BoostService`)

**Files:**
- Modify: `app/android/app/src/main/AndroidManifest.xml` (register `BoostService` with `foregroundServiceType="dataSync"`, `FOREGROUND_SERVICE_DATA_SYNC`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `android:supportsPictureInPicture="true"`, `ACTION_SEND`/`ACTION_VIEW` intent filters for `text/plain`, `magnet`, `application/x-bittorrent`)
- Modify: `app/android/app/src/main/kotlin/com/netfuse/netfuse/vpn/BondVpnService.kt` (add `stopForBoostMode()` persisting `desiredConnected = false` synchronously before `stopSelf()`)
- Modify: `app/android/app/src/main/kotlin/com/netfuse/netfuse/vpn/BootReceiver.kt` & `NetFuseBridge.kt` (consult `ModeCoordinator` before starting VPN)
- Modify: `app/android/app/src/main/kotlin/com/netfuse/netfuse/errors/TunnelError.kt` & `app/lib/core/error/app_failure.dart` & `app/lib/features/errors/error_presentation.dart` (add `BST-001`..`BST-006` typed Boost error codes)
- Create: `app/pigeons/boost_api.dart` (includes both `BoostHostApi`, `BoostPlayerHostApi`, `BoostFlutterApi`, `AppMode`, `HttpDownloadRequest`, `TorrentRequest`, `BoostJobSnapshot`, `TorrentFileEntry`)
- Create: `app/android/app/src/main/kotlin/com/netfuse/netfuse/boost/BoostService.kt` (overrides `onTimeout(int, int)` for Android 15+ `dataSync` limit)
- Create: `app/android/app/src/main/kotlin/com/netfuse/netfuse/boost/ModeCoordinator.kt`
- Create: `app/android/app/src/main/kotlin/com/netfuse/netfuse/bridge/BoostBridge.kt`
- Create: `app/lib/data/bridge/boost_host_port.dart`, `real_boost_host_api.dart`, `fake_boost_host_api.dart`
- Modify: `app/lib/data/bridge/bridge_providers.dart` (provide `boostHostPortProvider`)
- Test: `app/android/app/src/test/kotlin/com/netfuse/netfuse/boost/ModeCoordinatorTest.kt`

**Interfaces:**
- Consumes: `SharedNetworkRuntime`, `DesiredStateStore`, `BondVpnService`
- Produces: `BoostHostApi` (`getAppMode`, `setAppMode`, `listJobs`, `enqueueHttp`, `enqueueTorrent`, `pauseJob`, `resumeJob`, `cancelJob`, `selectTorrentFiles`, `setSeedOnWifi`, `setKeepOffline`), `BoostPlayerHostApi` (`play`, `pause`, `seekTo`, `setQuality`, `setAudioTrack`, `enterPip`, `stop`), `BoostFlutterApi` (`onJobUpdated`, `onModeChanged`, `onTorrentMetadataReady`, `onShareIntentReceived`), `BoostHostPort`

- [ ] **Step 1: Write failing unit tests in `ModeCoordinatorTest.kt`**
  Test `switchMode(ON_DEVICE)` persists `desiredConnected = false` synchronously before stopping VPN (preventing `/recovery/killed`), `switchMode(VPS_VPN)` pauses active Boost jobs before VPN start, and `onTimeout` pauses Boost jobs cleanly.
- [ ] **Step 2: Run `./gradlew.bat testDeviceDebugUnitTest --tests "*ModeCoordinatorTest"`**
  Expected: FAIL (`ModeCoordinator` not defined).
- [ ] **Step 3: Define `app/pigeons/boost_api.dart`, run `dart run pigeon --input pigeons/boost_api.dart`, and add `BST-001`..`BST-006` error codes**
  Include `allowCellular`, `headers`, `fileName`, `streamMode`, `seedOnWifi`, `keepOffline`, and `TorrentFileEntry` metadata.
- [ ] **Step 4: Update `AndroidManifest.xml`, `BondVpnService.kt`, `BootReceiver.kt`, `NetFuseBridge.kt`, and implement `ModeCoordinator`, `BoostService`, `BoostBridge`, and `BoostHostPort`/`FakeBoostHostApi`/`RealBoostHostApi`**
- [ ] **Step 5: Run Kotlin & Flutter unit tests -> PASS, then commit.**

---

### Task 2: Per-Network `OkHttpClient` Pool & Multi-Link HTTP Downloader (`MultiLinkHttpDownloader`)

**Files:**
- Modify: `app/android/app/build.gradle.kts` (add `com.squareup.okhttp3:okhttp:4.12.0`)
- Modify: `app/android/app/src/main/kotlin/com/netfuse/netfuse/net/LiveTrafficMonitor.kt` (authoritative Boost-mode per-link byte accounting without double-counting `DailyUsageStore` vs `ManagedPath.bytesUsedToday`)
- Create: `app/android/app/src/main/kotlin/com/netfuse/netfuse/boost/NetworkHttpPool.kt`
- Create: `app/android/app/src/main/kotlin/com/netfuse/netfuse/boost/ChunkScheduler.kt`
- Create: `app/android/app/src/main/kotlin/com/netfuse/netfuse/boost/MultiLinkHttpDownloader.kt`
- Test: `app/android/app/src/test/kotlin/com/netfuse/netfuse/boost/ChunkSchedulerTest.kt`

**Interfaces:**
- Consumes: `LinkRegistry` (`ManagedPath`), `DailyUsageStore`, `LiveTrafficMonitor`
- Produces: `NetworkHttpPool.clientFor(network)`, `ChunkScheduler` (`planInitialChunks`, `stealFromStraggler`, `createHedgeTask`, `detectStalledWorkers`, `excludeLink`), `MultiLinkHttpDownloader.start/pause/resume/cancel`

- [ ] **Step 1: Write failing tests in `ChunkSchedulerTest.kt`**
  Cover: (a) sub-linear worker count `clamp(round(sqrt(sizeMB)), 2, maxWorkers)` with `4 MB` floor & `4 KB` alignment; (b) work-stealing splits slow worker's remaining bytes in half and lowers `stopAt`; (c) work-hedging caps at 1 hedge per straggler chunk; (d) `excludeLink` on `401`/`403` or Cellular budget exhaustion re-queues `currentOffset..stopAt` to healthy links; (e) stall-collapse detection cancels stalled worker and re-queues remaining bytes; (f) non-range server falls back to single stream; (g) `resume` validates `ETag`/`If-Range` against staged file length.
- [ ] **Step 2: Run `./gradlew.bat testDeviceDebugUnitTest --tests "*ChunkSchedulerTest"`**
  Expected: FAIL.
- [ ] **Step 3: Implement `NetworkHttpPool.kt` and update `LiveTrafficMonitor.kt` single-source byte accounting**
  One persistent `OkHttpClient` per `Network` using `network.socketFactory`, `Dns { network.getAllByName(it).toList() }`, and `ConnectionPool(8, 5, TimeUnit.MINUTES)`. Ensure Boost-mode transfer bytes update `ManagedPath.bytesUsedToday` and `DailyUsageStore` once without `TrafficStats` double-counting.
- [ ] **Step 4: Implement `ChunkScheduler.kt` & `MultiLinkHttpDownloader.kt`**
  Stage in `context.filesDir/boost_staging/`, pre-allocate via `Os.posix_fallocate` (fallback `RandomAccessFile.setLength`), write concurrently with positional `FileChannel.write(buf, pos)`, and export finished files to public `Downloads/` via `MediaStore`.
- [ ] **Step 5: Run `./gradlew.bat testDeviceDebugUnitTest --tests "*ChunkSchedulerTest"` -> PASS, then commit.**

---

### Task 3: Go `anacrolix/torrent` Android `.aar` (`gomobile`) with `Network.bindSocket()` & Sequential Streaming

**Files:**
- Create: `torrent-engine/go.mod`
- Create: `torrent-engine/engine.go`
- Create: `torrent-engine/stream_server.go`
- Create: `torrent-engine/engine_test.go`
- Create: `app/android/app/src/main/kotlin/com/netfuse/netfuse/boost/TorrentBridgeManager.kt`
- Modify: `app/android/app/build.gradle.kts` (include `torrentengine.aar`)
- Modify: `app/android/app/proguard-rules.pro` (add `-keep` rules for `torrentengine.**`, `go.**`, and `SocketBinder`)

**Interfaces:**
- Consumes: Kotlin `SocketBinder` callback (`bindFd(fd: Int): Int` using `ParcelFileDescriptor.fromFd(fd)` so duped FD closes safely without closing Go's socket FD), `ContentResolver` byte copy for `content://` `.torrent` URIs
- Produces: `StartEngine(dataDir, binder, listener)`, `AddMagnetOrBytes(magnetUri, torrentBytes, streamOnly)`, `ListFilesJson(id)`, `SelectFilesJson(id, indicesJson)`, `StreamUrl(id, fileIndex) -> "http://127.0.0.1:<port>/stream/<id>/<fileIndex>"`, `SetSeedOnWifi(id, enabled)`, `SetKeepOffline(id, enabled)`, `Pause/Resume/Remove(id)`

- [ ] **Step 1: Write failing Go unit tests in `torrent-engine/engine_test.go`**
  Test local HTTP range stream server (`206 Partial Content` + `Range` seek at `/stream/<id>/<fileIndex>`), `moov` atom head+tail piece prioritization calculation, and JSON serialization of file lists/progress events.
- [ ] **Step 2: Run `go test ./...` inside `torrent-engine/`**
  Expected: FAIL.
- [ ] **Step 3: Implement `engine.go` & `stream_server.go`**
  Export only `gomobile`-compatible primitive/string/`[]byte` signatures; bind both TCP `Dialer` and UDP/uTP/DHT `ListenPacket` FDs via `binder.BindFd(fd)` across permitted `Network`s; implement `Reader.SetReadaheadFunc`, `Reader.SetResponsive()`, and head+tail `moov` piece prioritization; default `SeedOnComplete = false`.
- [ ] **Step 4: Build `.aar` via `gomobile bind -target=android -androidapi 29 -o ../app/android/app/libs/torrentengine.aar .` & implement `TorrentBridgeManager.kt`**
  Implement `SocketBinder` with `ParcelFileDescriptor.fromFd(fd)`, Go->Kotlin event listener forwarding metadata-ready/progress/per-link rates/errors to `BoostService`, and LRU cache eviction for `streamOnly` torrents unless `keepOffline = true`.
- [ ] **Step 5: Run `go test ./...` & `./gradlew.bat assembleDeviceDebug`, then commit.**

---

### Task 4: Media3 (`ExoPlayer`) Multi-Link Video Streamer, `MediaSessionService` & PiP Bridge

**Files:**
- Modify: `app/android/app/build.gradle.kts` (add `androidx.media3:media3-exoplayer:1.5.1`, `media3-exoplayer-hls`, `media3-exoplayer-dash`, `media3-session`, `media3-datasource-okhttp`, and `org.jellyfin.media3:media3-ffmpeg-decoder` + Maven repo)
- Modify: `app/android/app/src/main/AndroidManifest.xml` (register `BoostMediaSessionService` with `foregroundServiceType="mediaPlayback"`)
- Create: `app/android/app/src/main/kotlin/com/netfuse/netfuse/boost/MultiLinkMediaDataSource.kt`
- Create: `app/android/app/src/main/kotlin/com/netfuse/netfuse/boost/BoostMediaSessionService.kt`
- Create: `app/android/app/src/main/kotlin/com/netfuse/netfuse/boost/BoostPlayerController.kt`
- Modify: `app/android/app/src/main/kotlin/com/netfuse/netfuse/MainActivity.kt` (wire `BoostHostApi`, `BoostPlayerHostApi`, `PlatformViewFactory` `netfuse/boost_player`, `onNewIntent`/`onCreate` share intake, and `onPictureInPictureModeChanged`)
- Test: `app/android/app/src/test/kotlin/com/netfuse/netfuse/boost/MultiLinkMediaDataSourceTest.kt`

**Interfaces:**
- Consumes: `NetworkHttpPool`, `TorrentBridgeManager.streamUrl()`, `LinkRegistry`
- Produces: Flutter `PlatformView` (`netfuse/boost_player`), `BoostPlayerHostApi` implementation

- [ ] **Step 1: Write failing unit tests in `MultiLinkMediaDataSourceTest.kt`**
  Test MP-DASH deadline scheduler: routes lookahead segments to Wi-Fi when buffer >= threshold, dispatches urgent/hedged segments to Cellular (when opted in) when buffer < deadline, falls back to Wi-Fi if Cellular hits daily budget, and **bypasses `NetworkHttpPool`** for `127.0.0.1` loopback torrent streams.
- [ ] **Step 2: Run `./gradlew.bat testDeviceDebugUnitTest --tests "*MultiLinkMediaDataSourceTest"`**
  Expected: FAIL.
- [ ] **Step 3: Implement `MultiLinkMediaDataSource.kt`, `BoostMediaSessionService.kt`, `BoostPlayerController.kt`, and `MainActivity.kt` wiring**
  Configure `DefaultLoadControl` (`prioritizeTimeOverSizeThresholds(true)`, `bufferForPlaybackMs = 1_000`, `bufferForPlaybackAfterRebufferMs = 3_000`, `minBufferMs = 50_000`, `maxBufferMs = 50_000`, `backBufferDurationMs = 15_000`) + Jellyfin FFmpeg audio renderer + PiP.
- [ ] **Step 4: Run Kotlin tests & verify `./gradlew.bat assembleDeviceDebug` passes, then commit.**

---

### Task 5: Drift Persistence (`netfuse_db.dart`), `NfTabBar` 5-Tab Polish, `HomeScreen` Mode Switcher & `BoostScreen` UX

**Files:**
- Modify: `app/lib/data/db/netfuse_db.dart` & regenerate `netfuse_db.g.dart` (`schemaVersion => 2`, add `BoostJobs` table + migration)
- Modify: `app/lib/core/l10n/app_en.arb`, `app_hi.arb`, `app_te.arb` (add `tabBoost`, mode labels, Boost UI copy)
- Modify: `app/lib/core/widgets/nf_icons.dart` (add `boost`, `boostFilled`, `download`, `play`, `pause`, `fullscreen`, `pip`, `folder`)
- Modify: `app/lib/core/widgets/nf_primitives.dart` (`NfTabBar` `tabBarSideMargin: 12`, active pill inset `4`, `FittedBox(fit: BoxFit.scaleDown)` on `_TabSlot` labels, scrollable `NfNavRail`)
- Modify: `app/lib/core/widgets/nf_controls.dart` (`NfSegmented` `textScaler` clamping + `FittedBox` for 360 dp at `2.0×`)
- Modify: `app/lib/core/router/boot_state.dart` (whitelist `/boost` in `normalizeDeepLink`)
- Modify: `app/lib/core/router/app_router.dart` (insert 5th `Boost` branch & `ScrollController` at index 1, plus `/boost/player` route)
- Modify: `app/lib/features/dashboard/home_screen.dart` (add `NfSegmented` `On-Device Boost` | `VPS / VPN` pill + On-Device hero state while keeping VPN hero untouched)
- Create: `app/lib/features/boost/boost_controller.dart`
- Create: `app/lib/features/boost/boost_screen.dart`
- Create: `app/lib/features/boost/boost_player_screen.dart`
- Create: `app/lib/features/boost/widgets/boost_transfer_card.dart`
- Modify: `app/test/screens_and_goldens_test.dart` (update tab indices for 5-tab `NfTabBar`)
- Test: `app/test/unit/boost_ui_test.dart`

**Interfaces:**
- Consumes: `BoostHostPort`, `BoostPlayerHostApi`, `NetFuseDb`, `TunnelController`
- Produces: `BoostController`, `BoostScreen`, `BoostPlayerScreen`, updated `HomeScreen` mode pill & 5-tab `AppShell`

- [ ] **Step 1: Write failing tests in `app/test/unit/boost_ui_test.dart`**
  Verify at `360×640` (1.0× and 2.0× text scale, Dark & Light): (a) 5-tab `NfTabBar` renders with zero overflow/clipping; (b) `HomeScreen` mode pill switches between `On-Device Boost` and `VPS / VPN` and shows 1-tap confirmation sheet when active; (c) `BoostScreen` supports `NfTextField` URL paste, collapsible headers, `.torrent` picker, Cellular `Backup only` 1-tap prompt, and multi-file torrent picker sheet; (d) `BoostTransferCard` renders per-link speed share bar, `"Seed on Wi-Fi"` / `"Keep offline"` toggles, and Library remains playable while `VPS / VPN` is active; (e) `BoostPlayerScreen` renders inline/fullscreen/PiP & track controls; (f) `NetFuseDb` `schemaVersion = 2` migration persists & queries `BoostJobs`.
- [ ] **Step 2: Run `flutter test test/unit/boost_ui_test.dart`**
  Expected: FAIL.
- [ ] **Step 3: Update `netfuse_db.dart` (`build_runner`), l10n `.arb` files, `nf_icons.dart`, `nf_primitives.dart`, `nf_controls.dart`, `boot_state.dart`, and `app_router.dart`**
- [ ] **Step 4: Implement `home_screen.dart` mode pill + On-Device hero state, `boost_controller.dart`, `boost_screen.dart`, `boost_transfer_card.dart`, and `boost_player_screen.dart`**
  Strictly use `core/theme` tokens, `Nf*` widgets (no raw `TextField`/colors/durations so `no_raw_colors_test.dart` and `purge_list_test.dart` pass), and `152 dp + bottom inset` scroll clearance.
- [ ] **Step 5: Run `flutter analyze` and `flutter test` (all lint, golden, unit, and new Boost tests) -> PASS, then commit.**
