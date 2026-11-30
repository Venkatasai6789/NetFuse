# NetFuse · Colour Palette & Design Documentation

> **Document 1 of 4.** This README is the colour palette and the entry point for the NetFuse UI/UX documentation set.
> Status: design specification, v1.0 (29 Nov 2026). Platform: Android (Flutter UI). Default theme: **dark (“Obsidian”)**, with a light theme (“Frost”).

| # | Document | What it contains |
|---|---|---|
| 1 | **README.md** (this file) | Pixel-analysed reference palette, researched rules, full colour tokens (dark and light), connection-state glow system, contrast audit, Flutter tokens |
| 2 | [`02-design-system.md`](02-design-system.md) | Reference-screen analysis, foundations (grid, radius, elevation, type, icons, motion), component library with states and specs |
| 3 | [`03-user-flow-and-onboarding.md`](03-user-flow-and-onboarding.md) | Personas, onboarding screen by screen, core and failure flows (every code in your section 12.7), diagrams |
| 4 | [`04-ia-navigation-and-prototype.md`](04-ia-navigation-and-prototype.md) | Information architecture, navigation map and routes, per-component interaction rules, clickable-prototype build plan |

---

## Contents

1. [Design intent](#1-design-intent)
2. [Pixel analysis of the reference screens](#2-pixel-analysis-of-the-reference-screens)
3. [Palette research: rules we adopted](#3-palette-research-rules-we-adopted)
4. [Dark theme tokens (default)](#4-dark-theme-tokens-default)
5. [Light theme tokens](#5-light-theme-tokens)
6. [Accent ramps](#6-accent-ramps)
7. [The glow system (signature element)](#7-the-glow-system-signature-element)
8. [Semantic colour mapping for NetFuse](#8-semantic-colour-mapping-for-netfuse)
9. [Data-visualisation colours](#9-data-visualisation-colours)
10. [Contrast audit](#10-contrast-audit)
11. [Usage rules, do and don’t](#11-usage-rules-do-and-dont)
12. [Flutter implementation](#12-flutter-implementation)
13. [Sources](#13-sources)

---

## 1. Design intent

NetFuse reports on something invisible: the health of several network links. The UI therefore has to feel like **a calm instrument panel**, not a settings app. Three decisions follow from your reference screens:

1. **Dark-first, premium, low-glare.** Near-black neutral surfaces (the dark health screens) with a small number of luminous accents. Most phones are used at night and on commutes; dark also saves power on the OLED panel of a flagship phone.
2. **One glowing hero per screen.** The dark references put a coloured glow at the *bottom* of the header card (violet for sleep, red for respiration, green for body age). NetFuse reuses that exact device as a **live status light**: the glow colour *is* the tunnel state (bonded = mint, degraded = amber, failed = coral, connecting = violet). A user can read the connection state from across the room.
3. **Numbers are the interface.** Large dot-matrix numerals, thin tick rings and stepped charts (all from the references) make throughput, RTT and loss the visual centre. Colour is used sparingly so the numbers stay dominant.

The light theme is taken from the lavender-to-white dashboard references (ring gauge, segmented arc, white stat cards, floating dark tab bar) and keeps the same structure and tokens.

**Colour ratio (60 / 30 / 10).** 60% neutral surfaces, 30% secondary tones (text, borders, inactive ticks), 10% accents (primary action, live data, glow).

---

## 2. Pixel analysis of the reference screens

Colours below were **sampled from the supplied PNGs** (1200×900 each), by averaging small pixel areas or taking the most saturated pixel in a region. Phone mock-ups add some compression noise, so values are within about ±3 per channel.

### 2.1 Light references (Image 1 and Image 2: dashboard, resource usage, node overview)

| Role in the reference | Sampled hex | Where |
|---|---|---|
| Screen background, top-left | `#DDE6FD` / `#DDE5FF` | Soft lavender-blue wash |
| Screen background, top-right | `#F1F4FF` | |
| Screen background, lower area | `#FFFFFF` | Gradient runs lavender to white, top to bottom |
| Card surface | `#FFFFFF` | Stat cards, chart cards, list card |
| Chip / badge background | `#E8EDFF` | “VERY GOOD” pill |
| Primary button | `#2060FF` to `#2765FF` | “Inspect Health Status”, with a subtle top-to-bottom sheen |
| Segmented gauge, filled | `#4983FF` | “Resource Usage” arc |
| Segmented gauge, empty | `#EBF0FF` | |
| Active tab label | `#618DFF` | On the black floating tab bar |
| Floating tab bar | `#101010` | Pill-shaped, sits over content |
| Inbound traffic line | `#3C73FE` | |
| Outbound traffic line | `#EFAC06` to `#F5AF00` | Amber |
| Network-traffic area chart | `#7B63D8` line, `#684CD1` fill | Fades to transparent |
| Dial dots (progress) | `#8E92E7` | Dots fade to white as they pass the value |
| Heading link blue (spec labels) | `#366FFF` | |
| Status “High usage” | `#D08600` | Amber text with dot |
| Status “Critical” | `#CE1212` | Red text with dot |
| Status “Normal” | `#1B8418` | Green text with dot |
| Trend up / down arrows | `#008100` / `#FF2A2A` | |
| Paper backdrop behind phones | `#C6D8EE`, `#B4CFEC` | Presentation only, not UI |

### 2.2 Dark references (Image 3 and Image 4: sleep, heart, body age)

| Role in the reference | Sampled hex | Notes |
|---|---|---|
| Screen background | `#0F0F0F` to `#131313` | Neutral near-black, not pure black |
| Card surface | `#111111` to `#131313` | |
| Stat tile surface | `#181818` | Slightly lighter than the card; faint light top edge |
| Round icon button | `#353535` | Back and kebab buttons |
| Primary numerals | `#FFFFFF` | Dot-matrix and normal |
| Muted ticker numerals (neighbours of the active value) | `#676768` | “85 86 **87** 88 89” |
| Dim label text | `#575757` | Fails 4.5:1 on `#111`, so we **lift it** (see section 10) |
| Violet glow, top to bottom | `#17171B`, `#1C1C26`, `#25253A`, `#43436E`, `#464787`, `#5B5DB7` | Header card |
| Red glow, top to bottom | `#1F1A1A`, `#3A3131`, `#6E5350`, `#825856`, `#7E3430`, `#9C4039` | Header card |
| Green glow, top to bottom | `#131313`, `#161818`, `#616563`, `#677470`, `#46665C`, `#5D8D7D` | Header card |
| Sleep stage “deep” | `#7782FD` | Periwinkle block |
| Sleep stage “light” | `#87CCFF` | Sky blue |
| Sleep stage “awake” | `#A5C4DD` fading to white | |
| Heart-rate line | `#FF4A3C` | Label `#FC6161` |
| Fitness ring, active ticks | `#7EFFD1` | Mint |

### 2.3 What the pixels tell us (structural observations)

- **Neutrals are untinted.** The dark references use true neutral greys, with only 2 to 3 steps of lightness between canvas, card and tile (`#0F0F0F` → `#131313` → `#181818`). Depth comes from **a lighter surface plus a 1 px light top edge**, not from shadows.
- **Glows are bottom-weighted vertical gradients**, almost black at the top of the card and most saturated in the bottom 30%. Colour is **desaturated** (for example `#46665C`, not a neon green), which is why the glow looks expensive instead of loud.
- **Accents are light and desaturated** (`#7782FD`, `#87CCFF`, `#7EFFD1`): high lightness against dark, no vibration.
- **The light theme uses one blue family** (`#2765FF` family) plus lavender and violet for ambience, and keeps red, amber and green strictly for status.
- **Only one saturated element sits near each focal point.** For example one red line on the heart chart, one mint ring on the fitness gauge.

---

## 3. Palette research: rules we adopted

Web research (sources in section 13) converged on the following, and each rule is applied in the tokens below.

| Finding | How NetFuse applies it |
|---|---|
| A dark theme is a “low-light” theme, not a black theme; a tint of grey beats pure black. Material recommends `#121212` as the baseline dark surface. | Canvas `#0E0E0F`, cards `#141415` (never `#000000`). Matches the reference neutrals. |
| Elevation in dark mode is shown with **lighter surfaces / translucent light overlays**, because shadows are barely visible on near-black. | Five surface steps; raised elements get lighter, plus a 1 px top highlight. No drop shadows on dark. |
| Saturated colours vibrate against dark surfaces; use lighter, desaturated tones (the 200 to 50 end of a ramp). | Every dark-theme accent has lightness above 60%; the glow colours are muted. |
| Limit the number of accent colours; keep most of the screen dark. | One primary accent plus four semantic accents, used for data and state only. |
| Body text needs **4.5:1**; large text **3:1**; icons, chart series and control borders need **3:1** against adjacent colours (WCAG 2.2 SC 1.4.3 and 1.4.11). | Contrast audit in section 10, computed with the WCAG formula. |
| Colour must not be the only way to convey information (WCAG SC 1.4.1). | Every status has an icon and a word as well as a colour; link types have glyphs and dash patterns. |
| APCA (the perceptual model in the WCAG 3 drafts) is becoming the audit standard for dark mode. | We ship WCAG 2.x numbers today and keep APCA as a Phase 5 re-check. |

---

## 4. Dark theme tokens (default)

Theme name: **Obsidian**.

### 4.1 Surfaces and strokes

| Token | Hex / value | Use | Reference match |
|---|---|---|---|
| `bg.canvas` | `#0E0E0F` | Screen background | `#0F0F0F` |
| `bg.surface1` | `#141415` | Cards, hero container | `#131313` |
| `bg.surface2` | `#1B1B1C` | Stat tiles, list rows | `#181818` |
| `bg.surface3` | `#242425` | Pressed tile, input fill, tab bar | n/a |
| `bg.surface4` | `#2E2E30` | Menus, bottom sheets, dialogs | n/a |
| `bg.surface5` | `#38383A` | Round icon buttons (back, kebab) | `#353535` |
| `border.subtle` | `rgba(255,255,255,0.06)` | Dividers inside cards | |
| `border.default` | `rgba(255,255,255,0.10)` | Card outline | |
| `border.highlight` | `rgba(255,255,255,0.16)` fading to 0 over the top 40% | Glass top edge on tiles and cards | visible in refs |
| `border.strong` | `#6B6B70` | Inputs, outlined buttons, switches (meets 3:1) | n/a |
| `scrim` | `rgba(0,0,0,0.60)` | Behind sheets and dialogs | |

### 4.2 Text and icons

| Token | Hex | Use |
|---|---|---|
| `text.primary` | `#F5F5F6` | Titles, body |
| `text.numeral` | `#FFFFFF` | Hero numerals (dot-matrix and large figures) |
| `text.secondary` | `#A6A6AB` | Labels, captions |
| `text.tertiary` | `#8A8A90` | Units, timestamps, hints (replaces the reference’s `#575757`) |
| `text.disabled` | `#55555A` | Disabled controls (exempt from contrast rules) |
| `text.inverse` | `#0A0A0A` | On light or bright fills |
| `text.tickerMuted` | `#676768` | Non-selected neighbours in a number ticker (decorative; the active number is `#FFFFFF`) |

### 4.3 Brand and accents

| Token | Hex | Meaning |
|---|---|---|
| `primary` | `#7B93FF` | Main actions, selection, “inbound” series. “Fuse Blue” lightened for dark |
| `primary.pressed` | `#6680F5` | |
| `primary.container` | `rgba(123,147,255,0.16)` | Selected chip, tonal button |
| `on.primary` | `#0A0A0A` | Text on primary (7.0:1) |
| `violet` | `#7782FD` | Connecting, Smart-mode, info glow (sampled “deep sleep”) |
| `mint` | `#7EFFD1` | Healthy, **bonded**, success (sampled fitness ring) |
| `sky` | `#87CCFF` | Information, Wi-Fi (sampled “light sleep”) |
| `amber` | `#FFBE3D` | Warning, degraded, “outbound” series |
| `coral` | `#FF6B5E` | Danger text and icons (stroke or chart colour `#FF4A3C`, sampled heart line) |
| `danger.fill` | `#C8372D` | Filled destructive buttons with white text (5.2:1) |

### 4.4 Link-type colours (see section 9)

| Token | Hex | Glyph |
|---|---|---|
| `link.wifi` | `#87CCFF` | Wi-Fi fan |
| `link.cellular` | `#9D8CFF` | Signal bars |
| `link.ethernet` | `#7EFFD1` | Plug / port |
| `link.bluetooth` | `#FF9EC4` | Bluetooth rune |

---

## 5. Light theme tokens

Theme name: **Frost** (derived from the lavender dashboard references).

| Token | Hex / value | Use | Reference match |
|---|---|---|---|
| `bg.canvasGradient` | `#DDE6FD` → `#F1F4FF` → `#FFFFFF` (top-left to bottom, 3 stops at 0 / 35 / 70%) | Screen background | sampled |
| `bg.canvas` (flat fallback) | `#F1F4FF` | | |
| `bg.surface1` | `#FFFFFF` | Cards | `#FFFFFF` |
| `bg.surface2` | `#F6F8FF` | Nested tiles | derived |
| `bg.tint` | `#E8EDFF` | Chips, selected rows | `#E8EDFF` |
| `bg.track` | `#EBF0FF` | Empty gauge segments, chart grid | `#EBF0FF` |
| `bg.tabBar` | `#101010` | Floating tab bar (stays dark in both themes) | `#101010` |
| `border.default` | `#E3E8F5` | Card outline, dividers | derived |
| `border.strong` | `#7A86A6` | Inputs and outlined buttons (3.6:1) | derived |
| `text.primary` | `#0C0F11` | | `#0C0F11` |
| `text.secondary` | `#4A5568` | | |
| `text.tertiary` | `#5E6572` | | |
| `primary` | `#2765FF` | Buttons (white text 4.8:1), icons | sampled |
| `primary.pressed` | `#1F55D6` | Pressed, and small blue text on tinted backgrounds | derived |
| `violet` | `#5B4BD0` text; `#7B63D8` chart; `#8E92E7` ambient dots | | sampled |
| `success` | text `#157515`, fill `#1FA35C` | The reference green `#1B8418` is 4.8:1 on white but only 4.4:1 on the canvas, so we deepen it | adjusted |
| `warning` | text `#9A6200`, fill `#F5AF00` | The reference amber text `#D08600` is only 3.0:1 on white, so text is deepened | adjusted |
| `danger` | `#CE1212` | | `#CE1212` |
| `info` | text `#0B6FB8`, fill `#87CCFF` | | derived |
| `link.wifi / cellular / ethernet / bluetooth` | `#1C7FD0` / `#6A55E0` / `#0E8F6B` / `#B0306B` | Darker, so each meets 3:1 on white | derived |
| Light state washes (replace glows) | bonded `#D6F5EA`, degraded `#FFF0CF`, failed `#FFDDD9`, connecting `#E2E4FF`, idle `#E9ECF4` | Header wash at 100% height gradient to canvas | derived |

---

## 6. Accent ramps

Ten-step tonal ramps for charts, illustrations and tints. Generated by fixing each accent’s hue and stepping lightness. **The named tokens above win** if a ramp step disagrees with them.

| Step | Primary | Violet | Mint | Coral | Amber |
|---|---|---|---|---|---|
| 50 | `#EBF0FF` | `#EBEDFF` | `#EBFFF8` | `#FFECEB` | `#FFF9EB` |
| 100 | `#D1DEFF` | `#D2D5FE` | `#D1FFEF` | `#FFD4D1` | `#FFF2D1` |
| 200 | `#A8C1FF` | `#AAB0FE` | `#A8FFE0` | `#FFAFA8` | `#FFE6A8` |
| 300 | `#7AA0FF` | `#7C87FD` | `#7AFFD0` | `#FF847A` | `#FFD97A` |
| 400 | `#477CFF` | `#4A59FC` | `#47FFBE` | `#FF5547` | `#FFCB47` |
| 500 | `#1458FF` | `#182AFC` | `#14FFAB` | `#FF2514` | `#FFBC14` |
| 600 | `#0042E6` | `#0316E2` | `#00E694` | `#E61000` | `#E6A400` |
| 700 | `#0035B8` | `#0311B5` | `#00B876` | `#B80D00` | `#B88300` |
| 800 | `#002685` | `#020C83` | `#008555` | `#850A00` | `#855F00` |
| 900 | `#041B52` | `#050C51` | `#045237` | `#520A04` | `#523C04` |


Neutral ramp (dark theme surfaces): `#0E0E0F` · `#141415` · `#1B1B1C` · `#242425` · `#2E2E30` · `#38383A` · `#55555A` · `#6B6B70` · `#8A8A90` · `#A6A6AB` · `#F5F5F6`.

---

## 7. The glow system (signature element)

The glow is the one place where the UI is allowed to be dramatic. It sits at the **bottom of the hero header card** (as in the dark references) and **encodes the tunnel state**.

### 7.1 Anatomy (back to front)

1. **Card base:** `bg.surface1`, corner radius 32 dp.
2. **Vertical gradient:** `fade` at 0%, `fade` at 30%, `mid` at 70%, `core` at 100% (stops per state below).
3. **Radial bloom:** ellipse centred on the bottom edge, width 120% and height 60% of the card, colour `core` at 55% opacity, Gaussian blur σ ≈ 40 dp.
4. **Film grain:** 3% opacity monochrome noise tile (stops banding on OLED).
5. **Glass edge:** 1 px inner stroke `border.highlight` along the top, fading out by 40% of the height.
6. **Overlap:** the next card (radius 32, same edge highlight) overlaps the glow card by 24 dp. This stacked-sheet look is visible in all three dark reference screens.

### 7.2 Glow colours per tunnel state

Stops marked **sampled** come straight from the reference pixels. Stops marked **derived** are NetFuse additions built to the same lightness and saturation envelope.

| Tunnel state (`TunnelPhase`) | Glow | `fade` | `mid` | `core` | Source | Motion |
|---|---|---|---|---|---|---|
| `bonded` | **Mint** | `#161818` | `#46665C` | `#5D8D7D` | sampled | Slow 6 s breathing, ±8% opacity |
| `degraded` | **Amber** | `#1F1B14` | `#5E4519` | `#A8792A` | derived | 3 s pulse |
| `singlePath` | **Sky** | `#14181D` | `#2A4C6B` | `#3F7FB5` | derived | Static |
| `preparing`, `discoveringLinks`, `handshaking` | **Violet** | `#1C1C26` | `#43436E` | `#5B5DB7` | sampled | Shimmer sweeps left to right, 2.4 s |
| `reconnecting` | **Amber** | `#1F1B14` | `#5E4519` | `#A8792A` | derived | 1.6 s pulse (faster than degraded) |
| `failed` | **Coral** | `#1F1A1A` | `#6E5350` | `#9C4039` | sampled | Static |
| `failed` with `SEC-001` (security) | **Coral, intensified** | `#1F1A1A` | `#7E3430` | `#B8453B` | derived | **Static, never animated** |
| `idle`, `disconnecting` | **Neutral** | `#161617` | `#2E2E30` | `#4A4A4F` | derived | Static; fades out over 400 ms on disconnect |

**Reduce motion:** when the OS “remove animations” setting is on, all glow motion becomes static and the state change cross-fades in 150 ms.

### 7.3 Glow rules

- **One glow per screen**, and only on the hero card. Inner cards never glow.
- Text on the glow is `text.numeral` `#FFFFFF`. White on every glow core is at least 3.7:1 and on every `mid` stop above 6:1; keep text out of the bottom 25% where the glow is brightest, or add a 40% black scrim behind small text.
- The glow never relies on colour alone: the hero always also shows a **state word** (“BONDED”, “DEGRADED”, “OFFLINE”) in a pill, as in the reference “NORMAL” and “VERY GOOD” pills.
- In light theme the glow becomes a **wash** (section 5) so that glare stays low in daylight.

---

## 8. Semantic colour mapping for NetFuse

### 8.1 Error severity (from your section 12.2)

| Severity | Surface | Accent token | Icon | Example codes |
|---|---|---|---|---|
| Info | Chip on card | `sky` | circle-i | “Compatibility mode” (USB-001 help, PERF-001) |
| Warning | Inline banner | `amber` | triangle | NET-002, link lost while connected |
| Actionable | Bottom sheet | `primary` | shield or key | VPN-001, VPN-002 |
| Blocking | Full screen with coral glow | `coral` | cloud-off | NET-001, SRV-001 exhausted, SRV-004 |
| Security | Full screen, intensified coral, static | `coral` + `danger.fill` button | shield-alert | SEC-001 |
| Background | System notification | Notification accent `primary` | app icon | Tunnel dropped while app closed |

### 8.2 Link roles and link state

| Item | Colour | Pairing (non-colour cue) |
|---|---|---|
| Role **Aggregate** | `primary` | Filled bars icon |
| Role **Backup only** | `amber` | Dashed outline, “Backup” label |
| Role **Disabled** | `text.disabled` | Strike-through icon, 40% opacity |
| State **ready** | `mint` | Dot + “Ready” |
| State **probing** | `violet` | Spinner ring + “Checking” |
| State **blocked** (captive portal, no internet) | `amber` | Lock icon + “Sign in required” |
| State **lost** | `text.tertiary` | Grey card, “Disconnected” |
| **Budget reached** | `amber` | Ring full + “Budget reached” |

### 8.3 Status text colours (list tables, as in the “Utilization / Status” table reference)

| Label | Dark | Light |
|---|---|---|
| Normal / Healthy | `#7EFFD1` | `#157515` |
| High usage / Degraded | `#FFBE3D` | `#9A6200` |
| Critical / Failed | `#FF6B5E` | `#CE1212` |
| Info / Compatibility | `#87CCFF` | `#0B6FB8` |

Each is always a **dot + word** pair, as in the reference.

---

## 9. Data-visualisation colours

| Series | Dark | Light | Encoding backup |
|---|---|---|---|
| Inbound / download | `#7B93FF` | `#3C73FE` | Solid line, up-arrow in legend |
| Outbound / upload | `#FFBE3D` | `#B87300` (stroke), `#F5AF00` (fill) | Solid line, down-arrow in legend |
| Bonded total | `#FFFFFF` 2 px | `#0C0F11` | Thicker line |
| Wi-Fi / Cellular / Ethernet / Bluetooth | see 4.4 | see section 5 | Glyph at line end, plus dash patterns: solid, dash, dot, dash-dot |
| RTT | `#87CCFF` | `#0B6FB8` | Stepped line |
| Loss % | `#FF4A3C` | `#CE1212` | Stepped line with dotted baseline |
| Area under line | series colour at 24% → 0% (top to bottom) | series colour at 18% → 0% | |
| Grid | `rgba(255,255,255,0.06)` | `#EBF0FF` | 1 px |
| Scrubber line and tooltip | series colour, tooltip `bg.surface4` | tooltip `#101010` | Vertical line with end caps, as in the “842 Mbps” reference |

**Chart styles lifted from the references:** stepped (staircase) lines for discrete states such as the sleep-stage and heart charts (use for link state history and loss); smooth area for traffic; two-series line for in/out; segmented arc for budget usage; tick ring for live speed.

---

## 10. Contrast audit

Computed with the WCAG 2.x relative-luminance formula. Ratios are for the foreground against each background.

### 10.1 Dark theme (text, accents)

| Token | Hex | canvas | surface-1 | surface-2 | surface-3 | surface-4 |
|---|---|---|---|---|---|---|
| `text.primary` | `#F5F5F6` | 17.7 | 16.9 | 15.8 | 14.2 | 12.4 |
| `text.secondary` | `#A6A6AB` | 8.0 | 7.6 | 7.1 | 6.4 | 5.6 |
| `text.tertiary` | `#8A8A90` | 5.6 | 5.4 | 5.0 | 4.5 | 3.9 |
| `text.disabled` | `#55555A` | 2.6 | 2.5 | 2.3 | 2.1 | 1.8 |
| `primary` | `#7B93FF` | 6.9 | 6.5 | 6.1 | 5.5 | 4.8 |
| `violet` | `#7782FD` | 5.9 | 5.6 | 5.2 | 4.7 | 4.1 |
| `mint (success/bonded)` | `#7EFFD1` | 15.7 | 15.0 | 14.0 | 12.6 | 11.0 |
| `sky (info)` | `#87CCFF` | 11.1 | 10.6 | 9.9 | 8.9 | 7.8 |
| `amber (warning)` | `#FFBE3D` | 11.7 | 11.1 | 10.4 | 9.4 | 8.2 |
| `coral (danger)` | `#FF6B5E` | 6.9 | 6.6 | 6.2 | 5.6 | 4.9 |
| `link.wifi` | `#87CCFF` | 11.1 | 10.6 | 9.9 | 8.9 | 7.8 |
| `link.cellular` | `#9D8CFF` | 7.0 | 6.7 | 6.3 | 5.6 | 4.9 |
| `link.ethernet` | `#7EFFD1` | 15.7 | 15.0 | 14.0 | 12.6 | 11.0 |
| `link.bluetooth` | `#FF9EC4` | 10.1 | 9.6 | 9.0 | 8.1 | 7.1 |


`text.tertiary` stays at or above 4.5:1 on canvas through `surface-3`. Do not place it on `surface-4`. The reference’s `#575757` dim label scores about 2.6 : 1 on `#111111`, so it is **not used**.

### 10.2 Light theme

| Token | Hex | card | canvas | tint |
|---|---|---|---|---|
| `text.primary` | `#0C0F11` | 19.2 | 17.5 | 16.5 |
| `text.secondary` | `#4A5568` | 7.5 | 6.9 | 6.4 |
| `text.tertiary` | `#5E6572` | 5.9 | 5.3 | 5.0 |
| `primary (text/icon)` | `#2765FF` | 4.8 | 4.4 | 4.1 |
| `primary.pressed / small links` | `#1F55D6` | 6.3 | 5.7 | 5.4 |
| `violet` | `#5B4BD0` | 6.2 | 5.7 | 5.4 |
| `success.text` | `#157515` | 5.9 | 5.3 | 5.0 |
| `warning.text` | `#9A6200` | 5.1 | 4.6 | 4.4 |
| `danger` | `#CE1212` | 5.6 | 5.1 | 4.8 |
| `info.text` | `#0B6FB8` | 5.3 | 4.8 | 4.5 |
| `outbound stroke` | `#B87300` | 3.8 | 3.5 | 3.3 |
| `inbound stroke` | `#3C73FE` | 4.1 | 3.8 | 3.5 |


### 10.3 Key foreground and background pairs

| Pair | Foreground | Background | Ratio | Grade |
|---|---|---|---|---|
| on.primary text on primary (dark) | `#0A0A0A` | `#7B93FF` | 7.0 | AAA |
| on.primary white on primary (light) | `#FFFFFF` | `#2765FF` | 4.8 | AA |
| white on primary.pressed (light) | `#FFFFFF` | `#1F55D6` | 6.3 | AA |
| black on mint chip | `#0A0A0A` | `#7EFFD1` | 16.1 | AAA |
| black on amber chip | `#0A0A0A` | `#FFBE3D` | 12.0 | AAA |
| black on coral chip | `#0A0A0A` | `#FF6B5E` | 7.1 | AAA |
| white on danger button fill | `#FFFFFF` | `#C8372D` | 5.2 | AA |
| white on bonded glow core | `#FFFFFF` | `#46665C` | 6.3 | AA |
| white on violet glow core | `#FFFFFF` | `#5B5DB7` | 5.7 | AA |
| white on danger glow core | `#FFFFFF` | `#9C4039` | 6.6 | AA |


### 10.4 Non-text elements (3:1 required)

| Element | Colour | On | Ratio | 3:1 non-text |
|---|---|---|---|---|
| border.strong (inputs, outlines) | `#6B6B70` | `#141415` | 3.5 | PASS |
| inbound series (dark) | `#7B93FF` | `#141415` | 6.5 | PASS |
| outbound series (dark) | `#FFBE3D` | `#141415` | 11.1 | PASS |
| link.wifi | `#87CCFF` | `#141415` | 10.6 | PASS |
| link.cellular | `#9D8CFF` | `#141415` | 6.7 | PASS |
| link.ethernet | `#7EFFD1` | `#141415` | 15.0 | PASS |
| link.bluetooth | `#FF9EC4` | `#141415` | 9.6 | PASS |
| meaningful tick (dark, if it carries data) | `#6B6B70` | `#141415` | 3.5 | PASS |
| inbound stroke (light) | `#3C73FE` | `#FFFFFF` | 4.1 | PASS |
| outbound stroke (light) | `#B87300` | `#FFFFFF` | 3.8 | PASS |
| light control border | `#7A86A6` | `#FFFFFF` | 3.6 | PASS |


Inactive ticks on the tick rings (`#4A4A4F`) are **decorative**: the value is always also given as a number. If a tick ever carries data on its own, use `#6B6B70`.

---

## 11. Usage rules, do and don’t

**Do**
- Keep large dark areas; let the glow and the numerals be the only bright things.
- Pair every colour state with an icon and a word.
- Use `mint` only for “healthy”, `amber` only for “watch this”, `coral` only for “broken or dangerous”. Never decorate with them.
- Use `primary` for the one main action per screen.
- Raise surfaces by getting **lighter**, not by adding shadows (dark theme).

**Don’t**
- Don’t use pure `#000000` for surfaces (the tab bar and status bar are the only near-black exceptions).
- Don’t put coloured text on a glow’s bright zone.
- Don’t use red and green as the only difference between two states (use shape and label too).
- Don’t animate the security glow.
- Don’t introduce a sixth accent. If a new feature needs one, extend the ramps instead.
- Don’t copy the reference typo “Raspiratory Rate”; copy is reviewed like UI (your section 12.8).

---

## 12. Flutter implementation

Place in `app/lib/core/theme/` (matches your repository layout).

```dart
// core/theme/nf_colors.dart
import 'package:flutter/material.dart';

@immutable
class NfColors extends ThemeExtension<NfColors> {
  const NfColors({
    required this.canvas, required this.surface1, required this.surface2,
    required this.surface3, required this.surface4, required this.surface5,
    required this.borderSubtle, required this.borderDefault,
    required this.borderHighlight, required this.borderStrong,
    required this.textPrimary, required this.textNumeral,
    required this.textSecondary, required this.textTertiary,
    required this.primary, required this.onPrimary, required this.violet,
    required this.mint, required this.sky, required this.amber,
    required this.coral, required this.dangerFill,
    required this.linkWifi, required this.linkCellular,
    required this.linkEthernet, required this.linkBluetooth,
    required this.inbound, required this.outbound,
  });

  final Color canvas, surface1, surface2, surface3, surface4, surface5;
  final Color borderSubtle, borderDefault, borderHighlight, borderStrong;
  final Color textPrimary, textNumeral, textSecondary, textTertiary;
  final Color primary, onPrimary, violet, mint, sky, amber, coral, dangerFill;
  final Color linkWifi, linkCellular, linkEthernet, linkBluetooth;
  final Color inbound, outbound;

  static const obsidian = NfColors(
    canvas: Color(0xFF0E0E0F), surface1: Color(0xFF141415),
    surface2: Color(0xFF1B1B1C), surface3: Color(0xFF242425),
    surface4: Color(0xFF2E2E30), surface5: Color(0xFF38383A),
    borderSubtle: Color(0x0FFFFFFF), borderDefault: Color(0x1AFFFFFF),
    borderHighlight: Color(0x29FFFFFF), borderStrong: Color(0xFF6B6B70),
    textPrimary: Color(0xFFF5F5F6), textNumeral: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFA6A6AB), textTertiary: Color(0xFF8A8A90),
    primary: Color(0xFF7B93FF), onPrimary: Color(0xFF0A0A0A),
    violet: Color(0xFF7782FD), mint: Color(0xFF7EFFD1), sky: Color(0xFF87CCFF),
    amber: Color(0xFFFFBE3D), coral: Color(0xFFFF6B5E), dangerFill: Color(0xFFC8372D),
    linkWifi: Color(0xFF87CCFF), linkCellular: Color(0xFF9D8CFF),
    linkEthernet: Color(0xFF7EFFD1), linkBluetooth: Color(0xFFFF9EC4),
    inbound: Color(0xFF7B93FF), outbound: Color(0xFFFFBE3D),
  );

  static const frost = NfColors(
    canvas: Color(0xFFF1F4FF), surface1: Color(0xFFFFFFFF),
    surface2: Color(0xFFF6F8FF), surface3: Color(0xFFE8EDFF),
    surface4: Color(0xFFFFFFFF), surface5: Color(0xFFEBF0FF),
    borderSubtle: Color(0xFFEBF0FF), borderDefault: Color(0xFFE3E8F5),
    borderHighlight: Color(0x00FFFFFF), borderStrong: Color(0xFF7A86A6),
    textPrimary: Color(0xFF0C0F11), textNumeral: Color(0xFF0C0F11),
    textSecondary: Color(0xFF4A5568), textTertiary: Color(0xFF5E6572),
    primary: Color(0xFF2765FF), onPrimary: Color(0xFFFFFFFF),
    violet: Color(0xFF5B4BD0), mint: Color(0xFF157515), sky: Color(0xFF0B6FB8),
    amber: Color(0xFF9A6200), coral: Color(0xFFCE1212), dangerFill: Color(0xFFCE1212),
    linkWifi: Color(0xFF1C7FD0), linkCellular: Color(0xFF6A55E0),
    linkEthernet: Color(0xFF0E8F6B), linkBluetooth: Color(0xFFB0306B),
    inbound: Color(0xFF3C73FE), outbound: Color(0xFFB87300),
  );

  @override
  NfColors copyWith() => this; // tokens are constants; theme switch swaps the whole object
  @override
  NfColors lerp(ThemeExtension<NfColors>? other, double t) => t < 0.5 ? this : (other as NfColors);
}

extension NfColorsX on BuildContext {
  NfColors get nf => Theme.of(this).extension<NfColors>()!;
}
```

```dart
// core/theme/glow.dart  (state to glow mapping; Kotlin sends TunnelPhase, Flutter owns colour)
enum GlowKind { bonded, degraded, singlePath, connecting, reconnecting, failed, security, idle }

class GlowSpec {
  const GlowSpec(this.fade, this.mid, this.core, {this.pulse = Duration.zero, this.animated = true});
  final Color fade, mid, core;
  final Duration pulse;      // Duration.zero means static
  final bool animated;       // false forces static (security, reduce motion)
}

const glowSpecs = <GlowKind, GlowSpec>{
  GlowKind.bonded:       GlowSpec(Color(0xFF161818), Color(0xFF46665C), Color(0xFF5D8D7D), pulse: Duration(seconds: 6)),
  GlowKind.degraded:     GlowSpec(Color(0xFF1F1B14), Color(0xFF5E4519), Color(0xFFA8792A), pulse: Duration(seconds: 3)),
  GlowKind.singlePath:   GlowSpec(Color(0xFF14181D), Color(0xFF2A4C6B), Color(0xFF3F7FB5)),
  GlowKind.connecting:   GlowSpec(Color(0xFF1C1C26), Color(0xFF43436E), Color(0xFF5B5DB7), pulse: Duration(milliseconds: 2400)),
  GlowKind.reconnecting: GlowSpec(Color(0xFF1F1B14), Color(0xFF5E4519), Color(0xFFA8792A), pulse: Duration(milliseconds: 1600)),
  GlowKind.failed:       GlowSpec(Color(0xFF1F1A1A), Color(0xFF6E5350), Color(0xFF9C4039)),
  GlowKind.security:     GlowSpec(Color(0xFF1F1A1A), Color(0xFF7E3430), Color(0xFFB8453B), animated: false),
  GlowKind.idle:         GlowSpec(Color(0xFF161617), Color(0xFF2E2E30), Color(0xFF4A4A4F)),
};

GlowKind glowFor(TunnelPhase p, {bool securityError = false}) => switch (p) {
  TunnelPhase.bonded => GlowKind.bonded,
  TunnelPhase.degraded => GlowKind.degraded,
  TunnelPhase.singlePath => GlowKind.singlePath,
  TunnelPhase.preparing || TunnelPhase.discoveringLinks || TunnelPhase.handshaking => GlowKind.connecting,
  TunnelPhase.reconnecting => GlowKind.reconnecting,
  TunnelPhase.failed => securityError ? GlowKind.security : GlowKind.failed,
  TunnelPhase.idle || TunnelPhase.disconnecting => GlowKind.idle,
};
```

`TunnelPhase` is the enum from your Pigeon contract (section 7.2), so the compiler forces a glow for any new phase.

---

## 13. Sources

Palette research (accessed 29 Nov 2026):

- Toptal, *Dark UI design tips*: dark UI as a “low-light” theme, tinted greys, limited accents. https://www.toptal.com/designers/ui/dark-mode-ui-design-tips
- UX Planet, *8 Tips for Dark Theme Design*: `#121212` baseline, desaturated accents, “on” colours. https://uxplanet.org/8-tips-for-dark-theme-design-8dfc2f8f7ab6
- AEMO Design System, *Dark mode*: elevation via lighter translucent overlays instead of shadows. https://gel.aemo.com.au/docs/components/dark-mode
- Android Open Source, *Automotive OS colour*: grey ramps by elevation level. https://docs.partner.android.com/drivingux/automotive-os/design-system/color
- Apple Human Interface Guidelines, *Dark Mode*. https://developer.apple.com/design/human-interface-guidelines/dark-mode.md
- W3C, *Understanding SC 1.4.11 Non-text Contrast*: 3:1 for UI components and graphics. https://www.w3.org/WAI/WCAG21/Understanding/non-text-contrast
- W3C, *Understanding SC 1.4.3 Contrast (Minimum)*: 4.5:1 text, 3:1 large text. https://www.w3.org/WAI/WCAG21/Understanding/contrast-minimum
- GitLab Pajamas, *Visual accessibility*: colour must not be the only cue (SC 1.4.1). https://design.gitlab.com/accessibility/visual
- Inkbot Design, *Dark mode UI/UX best practices* (APCA). https://inkbotdesign.com/dark-mode/
- Google Fonts, *Doto* (dot-matrix variable font, 6×10 glyph matrix). https://fonts.google.com/specimen/Doto/about

Reference imagery: the four PNG screens you supplied (pixel-sampled for section 2).
