# NetFuse Gate A Report — Prototype QA & Reference Fidelity (Prompt 14)

> **Date:** 29 Nov 2026  
> **App Flavour Verified:** `prototype` (Flutter 3.50.1 / Dart 3.14.0)  
> **Status:** Automated Gate A **PASS** (38/38 tests, 0 analyzer issues, 0 purge-list violations, 0 raw color/duration violations). On-device TalkBack, `--profile` frame timing, and human sign-off marked `UNVERIFIED` pending human run on physical phone.

---

## 1. Automated Gate Summary

| Check | Command / Test | Result | Evidence |
|---|---|---|---|
| Static analysis | `flutter analyze` | **PASS** (0 issues) | Clean Dart 3.14 analysis |
| Raw token & duration lint | `test/lint/no_raw_colors_test.dart` | **PASS** (0 violations) | Enforces zero raw `Color(0x...)`, `Colors.*`, `Duration(...)` outside `core/theme/` & `data/` |
| Purge list ("not generated") | `test/lint/purge_list_test.dart` | **PASS** (0 violations) | Zero stock Material controls (`ElevatedButton`, `Card`, `ListTile`, `AppBar`, `NavigationBar`, `Switch`, `Slider`, `TabBar`, `Chip`) |
| Copy & vocabulary audit | `test/lint/purge_list_test.dart` | **PASS** (0 violations) | Zero banned words (`Exception`, `null`, `stack`, `multipath`, `Raspiratory`, `2x speed`, `quota` outside `SRV-004`) |
| Error catalogue (`FLOW` §6.2) | `test/unit/error_mapping_test.dart` | **PASS** (16/16 codes) | Every code maps to sealed `AppFailure`; unknown codes safely map to `GEN-000` |
| Theme, WCAG contrast & tabular figs | `test/unit/theme_contrast_and_glow_test.dart` | **PASS** | All foreground/surface pairs meet WCAG AA; `111` and `888` width identical; `SEC-001` glow static |
| Flows, redirects, deep links, redaction | `test/unit/flows_and_gate_a_test.dart` | **PASS** | All `NAV` §2.3 redirects, 5 F11 notification routes, `BudgetWatcher`, 500-case `redactDiagnostics` property test |
| Drift SQLite & Dio interceptors | `test/unit/db_and_api_test.dart` | **PASS** | `UsageDaily` max-upsert, midnight rollover, 50-row `ErrorLog` cap, `ApiErrorInterceptor`, 401 `AuthRefreshInterceptor` |
| Component interactions & haptics | `test/widget/components_and_errors_test.dart` | **PASS** | `NfSlider` 3 detent haptics across 300 MB, `LinkPolicyPendingNotifier` revert/Undo, `SEC-001` `PopScope` |
| Adaptive (360/393/600/840 dp) & 2.0x text | `test/widget/screens_and_goldens_test.dart` | **PASS** (0 overflows) | Verified at 360×640, 393×852, 600 dp rail, 840 dp two-pane, 2.0x text scale, 32-char/emoji/RTL names, 1200 Mbps, 100% loss |

---

## 2. Reference Fidelity Board (`docs/evidence/gate-a/refboard/`)

Visual side-by-side sheets generated via `tools/ref_compare.ps1` and inspected pixel-by-pixel:

| Screen | Reference Region | Side-by-Side Sheet | Visual Assessment |
|---|---|---|---|
| Home Bonded (Obsidian) | `REF-D1` Body Age | `docs/evidence/gate-a/refboard/sheet-home-bonded-dark.png` | Bottom-weighted mint glow, 60-tick glowing ring, Doto `187` numeral, `BONDED · 2 LINKS` pill, clean 24 dp stacked sheet overlap, 2×2 glass stat tiles with superscript units |
| Home Failed (Obsidian) | `REF-D1` Heart | `docs/evidence/gate-a/refboard/sheet-home-failed-dark.png` | Coral bottom glow, central Retry orb inside radial ring, `FAILED` pill, `LOST` cards with `100.0% loss`, primary `Inspect link health >` CTA |
| Home Bonded (Frost Light) | `REF-L1` Dashboard | `docs/evidence/gate-a/refboard/sheet-home-bonded-light.png` | Lavender-mint luminous wash, 48-dot + 120-tick + dashed ring `NfDotDial`, white center disc, white glass stat tiles with soft lavender elevation, floating dark pill tab bar |
| Usage (Obsidian & Frost) | `REF-D1` Sleep / `REF-L1` Resource | `sheet-usage-dark.png`, `sheet-usage-light.png` | Violet glow hero with Doto `2.9 GB`, stacked sheet overlap, filter chips, per-link stacked bar chart, budget arc |
| Link Detail (Frost Light) | `REF-L1` Node Overview | `docs/evidence/gate-a/refboard/sheet-link-detail-light.png` | Circular back button, white `NfDeviceCard` router glyph, blue-key `NfKeyValueList` with colon alignment, dual-series `NfDualChart` with hatched scrub bar |
| CVD Accessibility (Machado 2009) | Protanopia & Deuteranopia | `cvd-home-bonded-protanopia.png`, `cvd-home-degraded-deuteranopia.png`, `cvd-home-failed-protanopia.png`, `cvd-links-deuteranopia.png` | All connection states (`BONDED`, `DEGRADED`, `FAILED`, `READY`, `LOST`) remain unambiguous from icon, pill label, and dashed border without hue |

### Issues Caught & Fixed During Visual Inspection
1. **Sliver paint order clipping stacked sheet overlap:** Switched tab screens from `CustomScrollView` to `SingleChildScrollView` + `Column` so `NfStackedSheet` paints cleanly over the bottom 24 dp of `NfGlowCard`.
2. **Frost Light mid-crossfade capture:** Keyed `MaterialApp` on theme brightness with `themeAnimationDuration: Duration.zero` in test helper so Frost renders cleanly on frame 1.
3. **`NfAppBar` overflow at `360×640` 2.0x text scale:** Switched rigid `SizedBox(height: 56)` to `ConstrainedBox(minHeight: 56)`.
4. **Mid-slide segmented/tab indicators in static captures:** Honored `MediaQuery.disableAnimations` (`Duration.zero`) inside `NfTabBar` and `NfSegmented`.
5. **Smart-mode subtitle ellipsis on Home:** Raised `maxLines` from `1` to `2` so `"Both connections are healthy and adding speed together."` never truncates mid-word.
6. **Dio 401 `QueuedInterceptor` deadlock (caught by `db_and_api_test.dart`):** Switched retry call inside `AuthRefreshInterceptor.onError` to a dedicated retry `Dio` sharing `httpClientAdapter` so single retry never deadlocks the interceptor queue.

---

## 3. What Deliberately Differs from the References

1. **Domain & terminology:** All biometrics (`Body Age`, `Heart Rate`, `Sleep`) and server admin labels (`RAM`, `Active Incidents`) are replaced with consumer multi-link internet bonding copy (`Connection`, `Download`, `Upload`, `Latency`, `Packet loss`, `Mobile data budget`). Reference typos (`"Raspiratory Rate"`, `"Breaths per Minutes"`) are banned by lint test.
2. **Brand accent & logo:** Periwinkle `#7B93FF` (Obsidian) / Fuse Blue `#2765FF` (Frost) anchored to `logo.png` (`#6E8EFD` two-paths-merging glyph).
3. **8-state atmospheric glow semantics:** Glow hue encodes live tunnel phase (`bonded` mint, `degraded` amber, `singlePath` sky, `connecting` violet, `reconnecting` amber, `failed` coral, `security` intensified static coral, `idle` graphite) rather than fixed per-tab health categories.
4. **Accessible contrast & touch targets:** Tertiary text lifted from `#575757` to `#8A8A90` (≥5.0:1 on dark surfaces); minimum touch target enforced at 48 dp across circular icon buttons, pills, and controls.
5. **Cellular cost safety:** Mobile data defaults to `Backup only` (amber dashed border) and prompts for a data budget on first `Aggregate` selection.

---

## 4. `UNVERIFIED` Items (Honesty Ledger)

- **Physical-device profile performance:** Cold start (`< 1.2 s`) and 60 fps DevTools timeline during connect & chart scrub are `UNVERIFIED` until run on physical device with:
  ```powershell
  flutter run --profile -d <device-id> --flavor prototype --trace-startup
  ```
- **On-device TalkBack screen reader pass:** Automated semantics & 2.0x text scale checks passed, but live TalkBack traversal (`docs/a11y/talkback_script.md`) is `UNVERIFIED`.
- **Independent fresh-conversation Appendix A review & human sign-off:** Pending user review of the `docs/evidence/gate-a/` board.
