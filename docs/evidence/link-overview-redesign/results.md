# Individual Connection Overview (`LinkDetailScreen`) UI/UX Redesign Verification

## Scope
Redesigned the individual connection overview screen (`LinkDetailScreen` in `app/lib/features/links/links_screen.dart`) and its supporting shared UI primitives (`NfDualChart` and `NfStepChart` in `nf_charts.dart`, `NfSlider` and `NfSegmented` in `nf_controls.dart`, and `NfLinkCard` and `NfKeyValueList` in `nf_cards.dart`) strictly using `core/theme` tokens, without altering backend data fetching, Kotlin services, or Go server files.

## Verification Gate Results
| Check | Scope | Result | Evidence |
|---|---|---|---|
| `flutter analyze` | Entire `app/` package | PASS (0 issues) | Verified after final edit |
| `dart format --output=none --set-exit-if-changed` | All 6 modified Dart files | PASS (0 diff) | Verified on `nf_charts.dart`, `nf_controls.dart`, `nf_cards.dart`, `links_screen.dart`, `realtime_telemetry_and_usage_test.dart`, `screens_and_goldens_test.dart` |
| `flutter test` (incl. `no_raw_colors_test`, `purge_list_test`) | Full Flutter lint, unit, widget & screenshot suite | PASS (61/61 tests, 0 exceptions) | Includes 393x852 & 360x640, Dark & Light, 1.0x & 2.0x text scale, 12-state timeline overflow guard |
| Visual Inspection | Top / Mid / Bottom Dark & Light + Idle Backup | PASS | `link-detail-top-dark.png`, `link-detail-mid-dark.png`, `link-detail-bottom-dark.png`, `link-detail-top-light.png`, `link-detail-mid-light.png`, `link-detail-bottom-light.png`, `link-detail-idle-dark.png` |
| Physical Device APK Build / Live Capture | `vivo I2508` on-device visual install | `UNVERIFIED` | Not rebuilt/pushed in this task to avoid interfering with concurrent background sessions (`454b2e53...`, `d1791105...`) |
| Kotlin `gradlew lint` / Go tests | Out of scope (no Kotlin/Go edits) | Not run | Untouched |

## Key Visual & UX Fixes Observed
1. **Hero & Stacked Sheet Alignment (`LinkDetailScreen`)**: Replaced the isolated bordered summary box with a full-bleed state-driven `NfGlowCard` + 24 dp `NfStackedSheet`, displaying the transport badge, `NfDotNumeral` throughput readout, compact `↑ up · RTT · loss` telemetry line, state `NfPill`, and header quick-test button.
2. **2×2 Glass Bento Telemetry Grid**: Added `Download`, `Upload`, `Latency · loss`, and `Used today` `NfStatTile` cards with live sparklines and `IntrinsicHeight` equal-row alignment (collapsing to 1 column at text scale `>= 1.8`).
3. **Interactive Dual-Series Chart (`NfDualChart`)**: Added dynamic engineering Y-axis ceilings (`1`–`250+ Mbps` / `Kbps`), subtle floating scale tags (`100 Mbps`, `50.0 Mbps`) clear of curve endpoints, smooth cubic Bézier curves with soft gradient wash, live endpoint beacons, interactive scrub crosshairs with hatched shading, and a calm `"Idle · Waiting for traffic"` pill when idle.
4. **Connection Mode & Daily Data Budget (`NfSegmented`, `NfSlider`, `NfLinkCard`)**: Unified `Connection mode`, `Daily data budget` (with aligned status badge, usage progress bar when capped, recessed 6 dp track with quarter-stop detents, tactile drag halo, and 40 dp-tall preset chips), and `Avoid while roaming` into one cohesive control panel; hid empty progress tracks when `No limit` is active.
5. **Stability Timeline & Specs (`NfStepChart`, `NfKeyValueList`)**: Added an integrated left Y-axis tier rail (`Bonded`, `Active`, `Ready`, `Offline`) with active-tier highlighting, deduplicated overflow-safe time labels, and a 4:6 aligned `Connection details` specification card with tabular monospace values and semantic status dot.
