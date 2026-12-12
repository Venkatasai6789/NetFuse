# On-Device Multi-Link Downloader & Video Streamer — Verification Evidence

## Automated Verification Gate
- **Go (`torrent-engine/`):** `go vet ./...` and `go test -v ./...` passed (3/3 tests: `TestComputeMoovPriorityPiecesSmallAndLargeFiles`, `TestStreamRangeServerServes206PartialContent`, `TestSerializeFileListJson`); `gomobile bind` compiled `app/android/app/libs/torrentengine.aar` (`arm64` + `arm`).
- **Kotlin (`app/android/`):** `.\gradlew.bat testDeviceDebugUnitTest assembleDeviceDebug` passed (`ModeCoordinatorTest`, `ChunkSchedulerTest`, `MultiLinkMediaDataSourceTest`, plus all existing 26 Kotlin JUnit tests) and produced `app/build/app/outputs/flutter-apk/app-device-debug.apk`.
- **Flutter (`app/`):** `flutter analyze` passed with 0 issues; `flutter test` passed (all 72 tests including `no_raw_colors_test.dart`, `purge_list_test.dart`, `boost_ui_test.dart`, `boost_visual_capture_test.dart`, and all existing widget/golden/unit tests).

## Visual Evidence (`docs/evidence/on-device-boost/`)
- `home_on_device_dark_393.png` & `home_on_device_light_360.png`: `HomeScreen` in On-Device Boost mode showing `NfGlowCard` + `NfTickRing`, `NfSegmented` (`On-Device` | `VPS / VPN`), and 5-tab `NfTabBar` with zero overflow.
- `boost_screen_dark_393.png` & `boost_screen_light_360.png`: `BoostScreen` input composer, headers toggle, `.torrent` picker, filter tabs, and `BoostTransferCard` per-link speed breakdown.
- `boost_player_dark_393.png`: `BoostPlayerScreen` with buffer/link pill, PiP & fullscreen controls, seekbar, and Quality/Audio track buttons.

## Unverified on Hardware (Pending Device Reconnect)
- Live `adb install -r` & physical multi-link download/stream test on `vivo I2508`: `UNVERIFIED` (no ADB device connected over USB or wireless mDNS at verification time).
