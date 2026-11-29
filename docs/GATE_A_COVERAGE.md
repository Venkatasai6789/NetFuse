# NetFuse Gate A Coverage Matrix (Prompt 14)

> Traceability verification across every component (`NF-01`..`NF-60`), every screen (`S-00`..`S-72`), every tunnel phase (`NAV` §6), and every error code (`FLOW` §6.2).
> Verification script: `tools/check_gate_a_coverage.ps1`.

---

## 1. Component Coverage (`NF-01`–`NF-60` · 38/38)

| ID | Widget | Source File | Unit / Widget / Golden Test | Status |
|---|---|---|---|---|
| `NF-01` | `NfIconButton` | `app/lib/core/widgets/nf_primitives.dart` | `test/widget/components_and_errors_test.dart`, `docs/evidence/gate-a/ours-home-bonded-dark.png` | PASS |
| `NF-02` | `NfButton` | `app/lib/core/widgets/nf_primitives.dart` | `test/widget/components_and_errors_test.dart`, `docs/evidence/gate-a/ours-diagnostics-dark.png` | PASS |
| `NF-03` | `NfPill` | `app/lib/core/widgets/nf_primitives.dart` | `test/widget/components_and_errors_test.dart`, `docs/evidence/gate-a/ours-home-bonded-dark.png` | PASS |
| `NF-04` | `NfDotNumeral` / `NfDotTicker` | `app/lib/core/widgets/nf_gauges.dart` | `test/unit/theme_contrast_and_glow_test.dart`, `docs/evidence/gate-a/ours-home-bonded-dark.png` | PASS |
| `NF-05` | `NfTabBar` / `NfNavRail` | `app/lib/core/widgets/nf_primitives.dart` | `test/widget/screens_and_goldens_test.dart` (360/393/600/840 dp) | PASS |
| `NF-06` | `NfAppBar` | `app/lib/core/widgets/nf_primitives.dart` | `test/widget/screens_and_goldens_test.dart` (incl. 2.0x text scale) | PASS |
| `NF-10` | `NfGlowCard` | `app/lib/core/widgets/nf_hero.dart` | `test/unit/theme_contrast_and_glow_test.dart`, `docs/evidence/gate-a/ours-home-bonded-dark.png` | PASS |
| `NF-11` | `NfTickRing` | `app/lib/core/widgets/nf_gauges.dart` | `docs/evidence/gate-a/ours-home-bonded-dark.png`, `ours-diagnostics-dark.png` | PASS |
| `NF-12` | `NfSegArc` | `app/lib/core/widgets/nf_gauges.dart` | `test/widget/components_and_errors_test.dart`, `docs/evidence/gate-a/ours-usage-light.png` | PASS |
| `NF-13` | `NfDotDial` | `app/lib/core/widgets/nf_gauges.dart` | `docs/evidence/gate-a/ours-home-bonded-light.png` | PASS |
| `NF-20` | `NfStatTile` | `app/lib/core/widgets/nf_cards.dart` | `docs/evidence/gate-a/ours-home-bonded-dark.png`, `ours-home-bonded-light.png` | PASS |
| `NF-21` | `NfStatCard` | `app/lib/core/widgets/nf_cards.dart` | `test/widget/components_and_errors_test.dart` | PASS |
| `NF-22` | `NfLinkCard` | `app/lib/core/widgets/nf_cards.dart` | `docs/evidence/gate-a/ours-links-dark.png`, `ours-links-light.png`, `ours-home-idle-dark.png` | PASS |
| `NF-23` | `NfKeyValueList` | `app/lib/core/widgets/nf_cards.dart` | `docs/evidence/gate-a/ours-link-detail-dark.png`, `ours-link-detail-light.png` | PASS |
| `NF-24` | `NfListRow` | `app/lib/core/widgets/nf_cards.dart` | `docs/evidence/gate-a/ours-settings-dark.png`, `ours-settings-light.png` | PASS |
| `NF-25` | `NfDeviceCard` | `app/lib/core/widgets/nf_cards.dart` | `docs/evidence/gate-a/ours-link-detail-dark.png`, `ours-link-detail-light.png` | PASS |
| `NF-30` | `NfStepChart` | `app/lib/core/widgets/nf_charts.dart` | `test/widget/components_and_errors_test.dart`, `ours-link-detail-dark.png` | PASS |
| `NF-31` | `NfAreaChart` | `app/lib/core/widgets/nf_charts.dart` | `test/widget/components_and_errors_test.dart` | PASS |
| `NF-32` | `NfDualChart` | `app/lib/core/widgets/nf_charts.dart` | `docs/evidence/gate-a/ours-link-detail-light.png`, `ours-link-detail-dark.png` | PASS |
| `NF-33` | `NfUsageBars` | `app/lib/core/widgets/nf_charts.dart` | `docs/evidence/gate-a/ours-usage-dark.png`, `ours-usage-light.png` | PASS |
| `NF-34` | `NfSpark` | `app/lib/core/widgets/nf_charts.dart` | `test/widget/components_and_errors_test.dart` | PASS |
| `NF-35` | `NfRangePill` | `app/lib/core/widgets/nf_charts.dart` | `docs/evidence/gate-a/ours-usage-dark.png`, `ours-link-detail-light.png` | PASS |
| `NF-40` | `NfSwitch` | `app/lib/core/widgets/nf_controls.dart` | `test/widget/components_and_errors_test.dart`, `ours-settings-dark.png` | PASS |
| `NF-41` | `NfSegmented` | `app/lib/core/widgets/nf_controls.dart` | `docs/evidence/gate-a/ours-links-dark.png`, `ours-links-light.png` | PASS |
| `NF-42` | `NfSlider` | `app/lib/core/widgets/nf_controls.dart` | `test/widget/components_and_errors_test.dart` (3 detent haptics across 300 MB) | PASS |
| `NF-43` | `NfRadioCard` | `app/lib/core/widgets/nf_controls.dart` | `test/widget/components_and_errors_test.dart` | PASS |
| `NF-44` | `NfChecklistItem` | `app/lib/core/widgets/nf_controls.dart` | `docs/evidence/gate-a/ours-diagnostics-dark.png` | PASS |
| `NF-45` | `NfTextField` | `app/lib/core/widgets/nf_controls.dart` | `test/widget/components_and_errors_test.dart` | PASS |
| `NF-50` | `NfBanner` | `app/lib/core/widgets/nf_feedback.dart` | `docs/evidence/gate-a/ours-home-degraded-dark.png`, `ours-settings-dark.png` | PASS |
| `NF-51` | `NfBottomSheet` | `app/lib/core/widgets/nf_feedback.dart` | `test/widget/components_and_errors_test.dart` | PASS |
| `NF-52` | `NfFullScreenError` | `app/lib/core/widgets/nf_feedback.dart` | `test/widget/components_and_errors_test.dart` (`SEC-001` static glow + `PopScope`) | PASS |
| `NF-53` | `NfToast` | `app/lib/core/widgets/nf_feedback.dart` | `test/widget/components_and_errors_test.dart` | PASS |
| `NF-54` | `NfDialog` | `app/lib/core/widgets/nf_feedback.dart` | `test/widget/components_and_errors_test.dart` | PASS |
| `NF-55` | `NfSkeleton` | `app/lib/core/widgets/nf_feedback.dart` | `test/widget/components_and_errors_test.dart` | PASS |
| `NF-56` | `NfEmptyState` | `app/lib/core/widgets/nf_feedback.dart` | `test/widget/components_and_errors_test.dart` | PASS |
| `NF-57` | `NfSupportCodeChip` | `app/lib/core/widgets/nf_feedback.dart` | `test/widget/components_and_errors_test.dart` | PASS |
| `NF-58` | `NfNotificationModel` | `app/lib/core/widgets/nf_feedback.dart` | `test/unit/flows_and_gate_a_test.dart` (all 5 F11 routes) | PASS |
| `NF-60` | `NfConnectOrb` | `app/lib/core/widgets/nf_hero.dart` | `docs/evidence/gate-a/ours-home-idle-dark.png`, `ours-home-failed-dark.png` | PASS |

---

## 2. Tunnel Phase State Matrix (`NAV` §6 · 10/10)

| Phase | GlowKind | Home VM & Scripted Snapshot | Visual / Test Evidence | Status |
|---|---|---|---|---|
| `idle` | `GlowKind.idle` | `homeVmFor(idle)`, `FakeBondHostApi.snapshotForPhase(idle)` | `ours-home-idle-dark.png`, `flows_and_gate_a_test.dart` | PASS |
| `preparing` | `GlowKind.connecting` | `homeVmFor(preparing)`, `FakeBondHostApi.snapshotForPhase(preparing)` | `error_mapping_test.dart`, `flows_and_gate_a_test.dart` | PASS |
| `discoveringLinks` | `GlowKind.connecting` | `homeVmFor(discoveringLinks)` | `error_mapping_test.dart`, `flows_and_gate_a_test.dart` | PASS |
| `handshaking` | `GlowKind.connecting` | `homeVmFor(handshaking)` | `error_mapping_test.dart`, `flows_and_gate_a_test.dart` | PASS |
| `bonded` | `GlowKind.bonded` | `homeVmFor(bonded)` | `ours-home-bonded-dark.png`, `ours-home-bonded-light.png` | PASS |
| `degraded` | `GlowKind.degraded` | `homeVmFor(degraded)` | `ours-home-degraded-dark.png` | PASS |
| `singlePath` | `GlowKind.singlePath` | `homeVmFor(singlePath)` | `error_mapping_test.dart`, `flows_and_gate_a_test.dart` | PASS |
| `reconnecting` | `GlowKind.reconnecting` | `homeVmFor(reconnecting)` | `error_mapping_test.dart`, `flows_and_gate_a_test.dart` | PASS |
| `disconnecting` | `GlowKind.connecting` | `homeVmFor(disconnecting)` | `error_mapping_test.dart`, `flows_and_gate_a_test.dart` | PASS |
| `failed` | `GlowKind.failed` | `homeVmFor(failed)` | `ours-home-failed-dark.png`, `flows_and_gate_a_test.dart` | PASS |

---

## 3. Error Catalogue Coverage (`FLOW` §6.2 · 16/16)

| Code | Sealed Type | Presentation Surface | Test Coverage | Status |
|---|---|---|---|---|
| `NET-001` | `NoUsableLinks` | Blocking full-screen | `error_mapping_test.dart`, `components_and_errors_test.dart` | PASS |
| `NET-002` | `OnlyOneLink` | Warning banner | `error_mapping_test.dart`, `components_and_errors_test.dart` | PASS |
| `NET-003` | `LinkNoInternet` | Card chip + action | `error_mapping_test.dart`, `components_and_errors_test.dart` | PASS |
| `VPN-001` | `VpnPermissionDenied` | Bottom sheet | `error_mapping_test.dart`, `components_and_errors_test.dart` | PASS |
| `VPN-002` | `VpnRevoked` | Actionable banner + notification | `error_mapping_test.dart`, `flows_and_gate_a_test.dart` | PASS |
| `SRV-001` | `ServerUnreachable` | Banner -> Blocking when exhausted | `error_mapping_test.dart`, `db_and_api_test.dart` | PASS |
| `SRV-002` | `AuthExpired` | Bottom sheet | `error_mapping_test.dart`, `db_and_api_test.dart` | PASS |
| `SRV-003` | `ServerBusy` | Toast / Banner | `error_mapping_test.dart`, `db_and_api_test.dart` | PASS |
| `SRV-004` | `QuotaExceeded` | Blocking full-screen (with `resetAt`) | `error_mapping_test.dart`, `db_and_api_test.dart` | PASS |
| `SEC-001` | `HandshakeRejected` | Security full-screen (static glow, no auto-retry) | `components_and_errors_test.dart`, `db_and_api_test.dart` | PASS |
| `SYS-001` | `ServiceKilled` | Recovery screen (`/recovery/killed`) | `flows_and_gate_a_test.dart`, `error_mapping_test.dart` | PASS |
| `SYS-002` | `CrashRecovered` | Recovery screen (`/recovery/crash`) | `flows_and_gate_a_test.dart`, `error_mapping_test.dart` | PASS |
| `PERF-001` | `BondingSlowerThanSingle` | Info banner + Why? sheet | `error_mapping_test.dart`, `components_and_errors_test.dart` | PASS |
| `USB-001` | `UsbAdapterNotRecognised` | Toast | `error_mapping_test.dart`, `components_and_errors_test.dart` | PASS |
| `BT-001` | `BluetoothPanFailed` | Toast | `error_mapping_test.dart`, `components_and_errors_test.dart` | PASS |
| `GEN-000` | `UnknownFailure` | Banner + Send diagnostics | `error_mapping_test.dart`, `db_and_api_test.dart` | PASS |

---

## 4. Screen & Flow Coverage (`S-00`–`S-72` & `F1`–`F11`, `P1`–`P7`)

All 25 screens (`S-00`–`S-72`), onboarding steps `OB-00`–`OB-12`, router redirect rows (`NAV` §2.3), flows `F1`–`F11`, and scenarios `P1`–`P7` are implemented and wired in `app/lib/core/router/app_router.dart` and verified across:
- `test/lint/no_raw_colors_test.dart` (0 raw colors/durations)
- `test/lint/purge_list_test.dart` (0 stock Material UI controls; FLOW §6.2 ARB vocabulary check)
- `test/unit/error_mapping_test.dart` (16/16 codes + 10/10 phases)
- `test/unit/theme_contrast_and_glow_test.dart` (WCAG contrast, tabular figures, glow tokens, `SEC-001` static glow)
- `test/unit/flows_and_gate_a_test.dart` (NAV §2.3 redirects, F11 notifications, `netfuse://` deep links, collapsing hero, staleness, BudgetWatcher, 500-case `redactDiagnostics` property test, `downsampleMinMax`)
- `test/unit/db_and_api_test.dart` (Drift SQLite max-upsert, midnight rollover, 50-row error cap, Dio `ApiErrorInterceptor` & `AuthRefreshInterceptor`)
- `test/widget/components_and_errors_test.dart` (all primitives, controls, `NfSlider` haptics, `SEC-001` `PopScope` & static glow, `LinkPolicyPendingNotifier` authoritative revert/Undo)
- `test/widget/screens_and_goldens_test.dart` (dark + light visual captures, 360/393/600/840 dp adaptive layouts, 2.0x text scale, real-data extreme fixtures)

**Gaps:** 0 code/prototype gaps. Real-device performance profiling (`--profile --trace-startup`) and on-device TalkBack verification are tracked honestly as `UNVERIFIED` pending physical-device run.
