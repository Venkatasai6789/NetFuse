# NetFuse Design Contract

> Single traceability source of truth mapping reference studies, logo analysis, components (`NF-01`–`NF-60`), screens (`S-00`–`S-72`), and content model fields (`NAV` §1.3).
> Token values live exclusively in `PALETTE` (`README (1).md` §§4–12) and `app/lib/core/theme/`. Never duplicate raw hex outside `core/theme/`.

---

## 1. Reference Study (Visual Inspection of 1200×900 PNGs)

### 1.1 `REF-L1` (`7e7a5127b7a223336873367a6af76709.png`, 1200×900) & `REF-L2` (`303e3f39192cca17413bebd344f2dc3e.png`, 1200×900) — Frost Light Language
- **Phone 1 (Dashboard) on 393×852 dp frame:**
  - Top wash transitions vertically from soft lavender (`#DDE6FD`) → airy periwinkle (`#F1F4FF`) → crisp `#FFFFFF`.
  - Header bar (~56 dp below status inset): left-aligned title `Dashboard` (18 sp Medium) + subtle date subtitle (12 sp), right-aligned pair of 40 dp circular white elevation buttons (bell with tiny blue badge dot, profile/settings).
  - Hero zone (~44% of screen height): 290 dp concentric `NfDotDial` — outer 48 progress dots stepping violet (`#8E92E7`) to white, middle 120-tick fine pale-blue radial hatch ring, dashed inner ring, clean white center disc holding a 28 dp blue circular emblem, 40 sp Medium tabular metric, secondary label, and tinted pill badge (`#E8EDFF`).
  - Centered pill CTA (`Inspect Health Status ›`, 44–48 dp high) in Fuse Blue `#2765FF` with a subtle top specular highlight.
  - 2-column stat cards (`Request success`, `Overall Uptime`), 12 dp gap, radius 16–20 dp, pure white `#FFFFFF` with airy blue-tinted shadow, 32 dp tinted icon square + label, 26 sp tabular value, monospace delta line (`↗ 0.02% vs yesterday`).
  - Bottom list card (`Active Incidents` + `View All` ghost link), 56 dp rows with 32 dp rounded icon tile, 14 sp title, 12 sp subtitle, trailing chevron.
  - Floating dark pill tab bar (`#101010`), 68 dp height, 24 dp horizontal margins, 16 dp bottom float, 4 items, active tab shows glowing top blue notch + soft downward light cone + filled blue icon + blue label.
- **Phone 2 (Resource Usage):**
  - Title bar with circular back + settings buttons.
  - 220° `NfSegArc` (12 chunky beveled rounded blue blocks + pale empty blocks + fine inner dotted arc) framing usage %, 36–40 sp figure, and allocation subtitle.
  - `Resource Performance` dual-series chart card: live left-aligned readout (`842 Mbps`), blue inbound + amber outbound curves, vertical hatched shading up to a blue arrow-capped scrub line, square legend swatches + timeframe label.
  - Utilization table card with dot + colored status label (`High Usage`, `Critical`, `Normal`) and trailing kebab.
- **Phone 3 (Primary Node Overview):**
  - White hero card with product/device illustration (`NfDeviceCard`, 160 dp) above blue-label key-value table (`NfKeyValueList`, hairline dividers).
  - `Network Traffic` card with big speed readout + green arrow, right-aligned mini KPIs with up/down arrows, smooth violet area chart (`NfAreaChart`) fading cleanly to transparent.
- **Contradictions checked:** `DS` §1.1 & `PALETTE` §2.1 accurately describe `REF-L1`/`REF-L2`. Note `REF-L1` pill CTA is ~44 dp visually; per `DS` §6 Accessibility, NetFuse enforces 48 dp minimum touch target (`NfButton` size M = 48 dp).

### 1.2 `REF-D1` (`435c97e1adfad1ca05e6affed7a407d6.png`, 1200×900) & `REF-D2` (`a6468f9e5c01d0c671e87938944fa989.png`, 1200×900) — Obsidian Dark Language
- **Phone 1 (Sleep Overview):**
  - Neutral near-black canvas (`#0E0E0F`). Circular `#353535`/`#38383A` back and kebab buttons with subtle top glass edge.
  - Horizontal dot-matrix number ticker (`85 86 87 88 89`) in 6×10 circular dot glyphs (`Doto`), center active at 100% white, ±1 at 70% `#676768`, ±2 at 45% faded.
  - Bottom-weighted violet atmospheric glow inside a full-bleed `r.xl` (32 dp) card, carrying a summary sentence with inline uppercase outlined monospace chips (`VERY GOOD`, `RHR & HRV`).
  - Stacked sheet card (`Sleep Stages`, `r.xl` / `r.xxl`) overlaps the bottom of the glow card with a 1 px bright top glass highlight, moon/sun start & end circular markers, stepped multi-band area chart, and dotted gridlines.
  - 2×2 glass stat tile grid (`r.lg` 24 dp, `surface2` `#1B1B1C` with crisp 1 px top-to-side glass highlight, superscript units `8ʰ 32ᵐ`, top-right kebab, bottom-left secondary label).
- **Phone 2 (Heart):**
  - Red/coral bottom-weighted glow card framing a 24-tick radial ring (`NfTickRing` radial) around dot-matrix `17`, subtitle, and outlined `NORMAL` pill.
  - Stacked `Heart Rate` card with dropdown pill (`Today ⌄`), stepped coral line chart with vertical fade, vertical red scrub marker + value pill (`98 BPM`), dotted baseline, and 2 glass stat tiles (`143 bpm`, `89 bpm`).
- **Phone 3 (Body Age):**
  - Mint-green bottom-weighted glow card with large dot-matrix `23`, caption, and pill (`7 Years Younger`).
  - Stacked `Fitness Level` card with 60-tick fine ring (12 glowing mint active ticks + muted inactive ticks), side horizontal ticker (`11%`, `12%`, `13%`), and 2×2 glass tiles (`86`, `91`, `78`, `88`).
- **Contradictions checked:**
  1. `REF-D1`/`REF-D2` contain the typo `"Raspiratory Rate"` and `"Breaths per Minutes"` — strictly banned in NetFuse (`CONFLICTS` C7).
  2. `REF-D1` dim labels (`#575757`) fail WCAG 4.5:1 on `#111111`; `PALETTE` §4.2 lifts `text.tertiary` to `#8A8A90` (5.4:1 on `surface1`, 5.0:1 on `surface2`).
  3. Notice in `REF-D1` the cards sit flush/stacked with a sharp dark crease and overlapping rounded radii; `DS` §3.1 specifies 24 dp sheet overlap under `NfGlowCard`.

---

## 2. Logo Study (`logo.png`, 1254×1254)
- **Geometry:** Two horizontal parallel rounded capsule bars on the left (stacked vertically with an even gap) smoothly curve upward at ~45° and fuse into a single thicker rounded capsule bar extending toward the top-right. Visual metaphor: *two separate internet links merging into one thicker, faster pipe*.
- **Pixel sample:**
  - Mark color: `#6E8EFD` (sRGB average across 2,275 foreground pixels)
  - Background gradient: `#252528` (top) → `#141416` (bottom)
- **Token reconciliation (`CONFLICTS` C4):**
  - Obsidian `primary` is `#7B93FF` (ΔE negligible; stays luminous on `#0E0E0F` at 6.9:1).
  - Frost `primary` is `#2765FF` (4.8:1 on `#FFFFFF`).
  - **Android Adaptive Icon:** Original `#6E8EFD` foreground vector on `#0E0E0F` background layer.
  - **Splash (`OB-00`) & Welcome (`OB-01`) animation:** Custom `NfLogoMark` vector painter animates the two lower-left paths drawing in and merging seamlessly into the fused upper-right stroke over 900 ms (capped at 1.2 s total splash, static when reduce-motion is enabled).
  - **In-app wordmark:** Vector mark tinted with `context.nf.primary` paired with `NetFuse` in Geist Medium 18–20 sp (`-0.2` tracking).

---

## 3. Token Pointers
- Colours & contrasts: `PALETTE` §§4–6, 8–10 → `app/lib/core/theme/nf_colors.dart`
- Glow stops & state mapping: `PALETTE` §7 → `app/lib/core/theme/glow.dart`
- Typography (`Geist`, `GeistMono`, `Doto`): `DS` §3.4 → `app/lib/core/theme/nf_typography.dart`
- Spacing & radii (`4 dp` grid): `DS` §§3.1–3.2 → `app/lib/core/theme/nf_spacing.dart`
- Motion & haptics: `DS` §§3.6–3.7 → `app/lib/core/theme/nf_motion.dart`

---

## 4. Component Contract (`NF-01` to `NF-60`)

Every single `NF-xx` ID in `DS` §4:

| ID | Widget | Purpose | Reference Image & Region | States | Build Prompt |
|---|---|---|---|---|---|
| `NF-01` | `NfIconButton` | 40 dp circular button (48 dp target) for back, kebab, bell, settings | `REF-L1` dashboard, `REF-D1` all headers | default, pressed, focused, disabled, withBadge | Prompt 4 |
| `NF-02` | `NfButton` | 5 variants (Primary, Tonal, Ghost, Destructive, Pill Action), sizes L/M/S | `REF-L1` dashboard CTA (`Inspect Health Status >`) | default, pressed, loading (width-locked), disabled, focused | Prompt 4 |
| `NF-03` | `NfPill` | Status pill & tappable inline monospace chip | `REF-L1` VERY GOOD, `REF-D1` NORMAL/Healthy/inline chips | bonded, degraded, failed, info, connecting, neutral, inline | Prompt 4 |
| `NF-04` | `NfDotNumeral`, `NfDotTicker` | Dot-matrix hero numeral (`Doto`) & rolling neighbor ticker | `REF-D1` Sleep (`85 86 87 88 89`), Heart (`17`), Body Age (`23`) | static, rolling, scrubPicker, fallbackMono, clamped1.3x | Prompt 5 |
| `NF-05` | `NfTabBar` | Floating pill 4-tab bar with top glow notch + ≥600 dp rail | `REF-L1` bottom floating pill bar | active (4 tabs), badge dot, rail mode, reducedMotion | Prompt 4 |
| `NF-06` | `NfAppBar` | Home bar & Title bar with scroll-collapse fade | `REF-L1` Dashboard/Resource, `REF-D1` Sleep/Heart | home, title, collapsed | Prompt 4 |
| `NF-10` | `NfGlowCard` | 6-layer bottom-weighted glow hero card + Frost washes + 24 dp overlap | `REF-D1` Sleep/Heart/Body Age glow headers | bonded, degraded, singlePath, connecting, reconnecting, failed, security (static), idle | Prompt 5 |
| `NF-11` | `NfTickRing` | Radial (24), fine arc (60), and dual tick ring gauges | `REF-D1` Heart (24 ticks), Body Age (60 mint ticks) | radial, arc, dual, idle, sweeping, activeGlow | Prompt 5 |
| `NF-12` | `NfSegArc` | 12-block 220° segmented arc gauge with dotted inner track | `REF-L1` Resource Usage arc | normal, warn80 (amber), full100 (budget reached) | Prompt 5 |
| `NF-13` | `NfDotDial` | 3-layer concentric dotted dial (48 dots + 120 hatch + dashed ring) | `REF-L1` & `REF-L2` Dashboard ring | idle, connecting, bonded, degraded, failed | Prompt 5 |
| `NF-20` | `NfStatTile` | 2-column glass tile with superscript units, kebab, optional delta/spark | `REF-D1`/`REF-D2` Sleep & Heart glass tiles | default, pressed, delta, spark, loading, stale (>3 s) | Prompt 6 |
| `NF-21` | `NfStatCard` | Tinted-icon stat card with monospace delta | `REF-L1`/`REF-L2` Request success & Overall Uptime | default, pressed, loading | Prompt 6 |
| `NF-22` | `NfLinkCard` | Core NetFuse link card (132 dp collapsed / 220 dp expanded, swipe Disable) | `REF-D2` glass surface + `REF-L1` status rows | ready, probing, blocked, lost, budgetReached, unsupported, backupOnly, disabled | Prompt 6 |
| `NF-23` | `NfKeyValueList` | Accent-label key-value table with colon column & hairline dividers | `REF-L1` Node Overview spec table | default, compact | Prompt 6 |
| `NF-24` | `NfListRow` | 56 dp row with icon tile, title/caption, trailing dot+word status or chevron | `REF-L1` Active Incidents & Utilization table | default, pressed, statusDot, chevron, kebab | Prompt 6 |
| `NF-25` | `NfDeviceCard` | 160 dp transport illustration card (Wi-Fi, Cellular, Ethernet, BT, Relay) | `REF-L1` Node Overview RAM hero card | wifi, cellular, ethernet, bluetooth, relay | Prompt 6 |
| `NF-30` | `NfStepChart` | Stepped area chart with start/now markers & dotted baselines | `REF-D1`/`REF-D2` Sleep Stages & Heart Rate | stateHistory, packetLoss, scrubbed | Prompt 6 |
| `NF-31` | `NfAreaChart` | Smooth gradient area chart without outer border | `REF-L1`/`REF-L2` Network Traffic | live, 24h | Prompt 6 |
| `NF-32` | `NfDualChart` | Dual-series (inbound/outbound) chart with hatched scrub & arrow line | `REF-L1`/`REF-L2` Resource Performance | idle, scrubbing (with tooltip & live readout) | Prompt 6 |
| `NF-33` | `NfUsageBars` | 7-day / 30-day per-link stacked bar chart | NetFuse native (`DS` NF-33) | 7d, 30d, selectedDay, filteredByLink | Prompt 6 |
| `NF-34` | `NfSpark` | 60-second inline sparkline with 6 dp end dot | NetFuse native (`DS` NF-34) | live, stale | Prompt 6 |
| `NF-35` | `NfRangePill` | 32 dp timeframe dropdown pill (`Live`, `1 h`, `Today`, `7 days`, `30 days`) | `REF-D1` Heart `Today ⌄` pill | closed, open | Prompt 6 |
| `NF-40` | `NfSwitch` | Custom 52×32 dp switch (24→28 dp thumb, no stock Material switch) | `DS` NF-40 | on, off, pressed, disabled, focused | Prompt 4 |
| `NF-41` | `NfSegmented` | 3-segment pill control (Aggregate / Backup / Off) with sliding thumb | `DS` NF-41 | aggregate, backupOnly, disabled, pending | Prompt 4 |
| `NF-42` | `NfSlider` | Data budget slider with 100 MB detents, haptics, Doto readout, "No limit" | `DS` NF-42 | dragging, detent, noLimit, disabled | Prompt 4 |
| `NF-43` | `NfRadioCard` | 64 dp selection card with live RTT & load bar | `DS` NF-43 | unselected, selected, disabled | Prompt 4 |
| `NF-44` | `NfChecklistItem` | 24 dp status circle row for onboarding & diagnostics | `DS` NF-44 | pending, inProgress, done (mint), attention (amber) | Prompt 4 |
| `NF-45` | `NfTextField` | 56 dp `surface3` input with `border.strong` & inline error | `DS` NF-45 | empty, focused, filled, error, disabled | Prompt 4 |
| `NF-50` | `NfBanner` | Dismissible slide-down inline banner (Info, Warning, Actionable) | `DS` NF-50 | info, warning, actionable | Prompt 7 |
| `NF-51` | `NfBottomSheet` | `r.xxl` grabber sheet with 96 dp illustration, actions, 60% scrim | `DS` NF-51 | dismissible, gated | Prompt 7 |
| `NF-52` | `NfFullScreenError` | Blocking / Security full-screen error with coral glow, steps, Details code | `REF-D1` Heart coral glow + `DS` NF-52 | blocking, security (static intensified), recovery | Prompt 7 |
| `NF-53` | `NfToast` | Floating toast above tab bar with 5 s Undo action | `DS` NF-53 | plain, withUndo | Prompt 7 |
| `NF-54` | `NfDialog` | `r.xl` confirmation dialog (max 2 actions) | `DS` NF-54 | standard, destructive | Prompt 7 |
| `NF-55` | `NfSkeleton` | Violet-shimmer layout-matched skeleton placeholder | `DS` NF-55 | animated, static (reduceMotion) | Prompt 7 |
| `NF-56` | `NfEmptyState` | 120 dp mono-line illustration + 1-line title + primary action | `DS` NF-56 | default | Prompt 7 |
| `NF-57` | `NfSupportCodeChip` | `chip.mono` error code chip with clipboard copy toast | `DS` NF-57 | default, copied | Prompt 7 |
| `NF-58` | `NfNotificationModel` | Foreground & alert notification copy/action model (5 variants) | `DS` NF-58, `FLOW` F11 | foreground, linkLost, anotherVpn, budgetReached, serviceKilled | Prompt 7 / 15 |
| `NF-60` | `NfConnectOrb` | 96 dp central orb transitioning into Disconnect pill once active | `REF-D1` Heart ring center + `DS` NF-60 | idle, connecting, bonded, degraded, singlePath, failed | Prompt 5 |

---

## 5. Screen Traceability Matrix (`S-00` to `S-72`) & Content Model (`NAV` §1.3)

All `NAV` §1.3 content objects & fields mapped below:
- **Tunnel:** `phase`, `strategy`, `strategyReason`, `bondedDownMbps`, `bondedUpMbps`, `activeError`
- **Link:** `id`, `transport`, `role`, `state`, `downMbps`, `upMbps`, `rttMs`, `lossPercent`, `bytesUsedToday`
- **Error:** `code`, `context`, `timestampMs`
- **Server:** `region`, `rtt`, `load`, `status`
- **Session:** `startTime`, `dataPerLink`, `duration`
- **Usage history:** `perLinkPerDay`
- **Settings:** `failMode`, `theme`, `language`, `telemetry`, `linkPolicies`, `budgets`
- **Diagnostics:** `selfTestResults`, `mtu`, `dnsStatus`, `ipv6Status`

| ID | Screen | Route | Flows | Components | Bridge / Content Model Fields | Backend Endpoint | Prompt |
|---|---|---|---|---|---|---|---|
| `S-00` | Splash | `/splash` | OB-00 | `NfGlowCard`, `NfLogoMark` | `BootState` (`desiredConnected`, `serviceAlive`, `crashMarker`) | None | Prompt 8 |
| `S-01` | Onboarding Welcome | `/onboarding/welcome` | OB-01 | `NfGlowCard`, `NfDotNumeral`, `NfLogoMark`, `NfButton` | `onboardingStep` | None | Prompt 8 |
| `S-02` | Onboarding How It Works | `/onboarding/how-it-works` | OB-02 | `NfGlowCard`, `NfButton` | `onboardingStep` | None | Prompt 8 |
| `S-03` | Onboarding Privacy | `/onboarding/privacy` | OB-03 | `NfGlowCard`, `NfSwitch`, `NfListRow`, `NfButton` | `Settings.telemetry` | None | Prompt 8 |
| `S-04` | Onboarding Notifications | `/onboarding/notifications` | OB-04 | `NfGlowCard`, `NfNotificationModel`, `NfButton` | `BootState.androidSdkInt` | None | Prompt 8 |
| `S-05` | Onboarding VPN Permission | `/onboarding/vpn` | OB-05, `VPN-001` | `NfGlowCard`, `NfBottomSheet`, `NfButton` | `isVpnPermissionGranted`, `requestVpnPermission` | None | Prompt 8 |
| `S-06` | Onboarding Keep Running | `/onboarding/keep-running` | OB-06 | `NfGlowCard`, `NfChecklistItem`, `NfButton` | `BootState.deviceBrand`, `batteryOptimizationExempt` | None | Prompt 9 |
| `S-07` | Onboarding Find Connections | `/onboarding/connections` | OB-07, `NET-002`, `NET-003` | `NfGlowCard`, `NfChecklistItem`, `NfBanner`, `NfButton` | `Link` (`id`, `transport`, `state`), `simultaneousWifiCellular` | None | Prompt 9 |
| `S-08` | Onboarding Protect Data | `/onboarding/protect-data` | OB-08 | `NfGlowCard`, `NfSegmented`, `NfSlider`, `NfSegArc`, `NfSwitch`, `NfButton` | `Settings.linkPolicies`, `Settings.budgets`, `setLinkRole`, `setLinkBudgetMb` | None | Prompt 9 |
| `S-09` | Onboarding Choose Server | `/onboarding/server` | OB-09, `SRV-001` | `NfGlowCard`, `NfRadioCard`, `NfBanner`, `NfButton` | `Server` (`region`, `rtt`, `load`, `status`) | `GET /v1/servers`, `POST /v1/devices` | Prompt 9 |
| `S-10` | **Home** | `/home` | F1, F2, F4, F5, OB-12 | `NfAppBar`, `NfGlowCard`, `NfTickRing`, `NfDotDial`, `NfDotNumeral`, `NfConnectOrb`, `NfPill`, `NfBanner`, `NfStatTile`, `NfLinkCard`, `NfButton`, `NfTabBar` | `Tunnel` (`phase`, `strategy`, `strategyReason`, `bondedDownMbps`, `bondedUpMbps`, `activeError`), `Link` (`id`, `transport`, `role`, `state`, `downMbps`, `upMbps`, `rttMs`, `lossPercent`, `bytesUsedToday`), `Server` (`region`, `rtt`), `Session` (`duration`, `dataPerLink`) | `POST /v1/sessions`, `DELETE /v1/sessions/{id}` | Prompt 10 |
| `S-11` | Session Summary | `/home/summary` | F2 | `NfAppBar`, `NfStatCard`, `NfUsageBars`, `NfButton` | `Session` (`startTime`, `dataPerLink`, `duration`) | None | Prompt 10 |
| `S-12` | Why This Mode? | sheet | F4, `PERF-001` | `NfBottomSheet`, `NfDualChart`, `NfDialog`, `NfButton` | `Tunnel.strategy`, `Tunnel.strategyReason`, `forceBonding` | None | Prompt 10 |
| `S-010` | Onboarding Self-Test | `/onboarding/self-test` | OB-10 | `NfGlowCard`, `NfTickRing`, `NfChecklistItem`, `NfButton` | `Diagnostics` (`selfTestResults`, `mtu`, `dnsStatus`, `ipv6Status`) | `GET /healthz` | Prompt 9 |
| `S-011` | Onboarding First Connect | `/onboarding/first-connect` | OB-11 | `NfGlowCard`, `NfTickRing`, `NfConnectOrb`, `NfPill`, `NfButton` | `Tunnel` (`phase`, `bondedDownMbps`), `connect` | `POST /v1/sessions` | Prompt 9 |
| `S-012` | Onboarding Coach Marks | `/home` (overlay) | OB-12 | Spotlight overlay | `onboardingDone` | None | Prompt 9 |
| `S-20` | **Links** | `/links` | F3, F5, F6, F9, `NET-002`, `NET-003`, `USB-001`, `BT-001` | `NfTabHero`, `NfLinkCard`, `NfBanner`, `NfToast`, `NfBottomSheet` | `Link` (`id`, `transport`, `role`, `state`, `downMbps`, `upMbps`, `rttMs`, `lossPercent`, `bytesUsedToday`), `Settings` (`linkPolicies`, `budgets`) | None | Prompt 11 |
| `S-21` | Link Detail (+ History) | `/links/:id`, `/links/:id/history` | F3, F9 | `NfAppBar`, `NfDeviceCard`, `NfKeyValueList`, `NfDualChart`, `NfStepChart`, `NfRangePill`, `NfSegmented`, `NfSlider`, `NfSwitch`, `NfButton` | `Link` (all 9 fields), `Settings` (`linkPolicies`, `budgets`), `testLink`, `renameLink` | None | Prompt 11 |
| `S-22` | Add Connection | sheet | F6, `USB-001`, `BT-001` | `NfBottomSheet`, `NfListRow`, `NfToast` | `Link.transport`, `Link.role` | None | Prompt 11 |
| `S-30` | **Usage** | `/usage` | F9 | `NfTabHero`, `NfDotNumeral`, `NfRangePill`, `NfUsageBars`, `NfStatTile`, `NfSegArc`, `NfEmptyState` | `Usage history` (`perLinkPerDay`), `Link.bytesUsedToday`, `Settings.budgets` | None | Prompt 12 |
| `S-31` | Day Detail | `/usage/:day` | F9 | `NfAppBar`, `NfListRow`, `NfSpark` | `Usage history` (`perLinkPerDay`) | None | Prompt 12 |
| `S-40` | Diagnostics | `/home/diagnostics` | F7 | `NfAppBar`, `NfTickRing`, `NfChecklistItem`, `NfStatCard`, `NfButton` | `Diagnostics` (`selfTestResults`, `mtu`, `dnsStatus`, `ipv6Status`) | `GET /v1/servers`, `GET /healthz` | Prompt 12 |
| `S-41` | Send Diagnostics | `/home/diagnostics/send` | F7 | `NfAppBar`, `NfSupportCodeChip`, `NfButton` | `Diagnostics`, `getRedactedDiagnosticsLog` | `POST /v1/telemetry` (opt-in) | Prompt 12 |
| `S-50` | **Settings** | `/settings` | F10 | `NfTabHero`, `NfListRow`, `NfBanner`, `NfSwitch` | `Settings` (`failMode`, `theme`, `language`, `telemetry`) | `GET /v1/config` | Prompt 13 |
| `S-51` | Server Region | `/settings/region` | F8, `SRV-001` | `NfAppBar`, `NfRadioCard`, `NfDialog`, `NfBanner` | `Server` (`region`, `rtt`, `load`, `status`), `switchServerRegion` | `GET /v1/servers` | Prompt 13 |
| `S-52` | Failure Mode | `/settings/failure-mode` | F10 | `NfAppBar`, `NfRadioCard` | `Settings.failMode`, `setFailMode` | None | Prompt 13 |
| `S-53` | Keep Running | `/settings/keep-running` | F10, OB-06 | `NfAppBar`, `NfChecklistItem`, `NfButton` | `BootState.deviceBrand`, `openBatterySettings` | None | Prompt 13 |
| `S-54` | Appearance & Language | `/settings/appearance` | F10 | `NfAppBar`, `NfPill`, `NfRadioCard` | `Settings.theme`, `Settings.language` | None | Prompt 13 |
| `S-55` | Privacy & Telemetry | `/settings/privacy` | F10 | `NfAppBar`, `NfSwitch`, `NfBottomSheet` | `Settings.telemetry` | `POST /v1/telemetry` | Prompt 13 |
| `S-56` | Device & Account | `/settings/device` | F10 | `NfAppBar`, `NfListRow`, `NfDialog`, `NfButton` | `clearDeviceCredentials` | `POST /v1/devices`, `POST /v1/auth/refresh` | Prompt 13 |
| `S-57` | About | `/settings/about` | F10, P6 | `NfAppBar`, `NfListRow`, `NfKeyValueList` | Version, licences, support code lookup | None | Prompt 13 |
| `S-60` | Error Center | `/home/errors` | F8 | `NfAppBar`, `NfListRow`, `NfEmptyState` | `Error` (`code`, `context`, `timestampMs`) | None | Prompt 13 |
| `S-61` | Error Detail | `/home/errors/:id` | F8 | `NfAppBar`, `NfSupportCodeChip`, `NfButton` | `Error` (`code`, `context`, `timestampMs`) | None | Prompt 13 |
| `S-70` | Blocking Error | overlay | `NET-001`, `SRV-001`, `SRV-004` | `NfFullScreenError` | `Tunnel.activeError`, `Error` (`code`, `context`, `timestampMs`) | None | Prompt 7 / 13 |
| `S-71` | Security Warning | overlay | `SEC-001` | `NfFullScreenError` (static security) | `Tunnel.activeError`, `Error` (`code`, `context`, `timestampMs`) | None | Prompt 7 / 13 |
| `S-72` | Recovery | `/recovery/:kind` | `SYS-001`, `SYS-002`, P7 | `NfFullScreenError`, `NfChecklistItem`, `NfButton` | `BootState` (`crashMarker`, `desiredConnected`, `serviceAlive`, `deviceBrand`) | None | Prompt 13 |
