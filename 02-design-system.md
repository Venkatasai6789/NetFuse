# NetFuse Design System

> **Document 2 of 4.** Colour tokens live in [`README.md`](README.md). This document covers the reference analysis, foundations and the component library.
> Version 1.0 · 29 Nov 2026 · Flutter (Material 3 base, custom `NfTheme` on top) · Dark-first.

## Contents

1. [Reference analysis (screen by screen)](#1-reference-analysis-screen-by-screen)
2. [Design principles](#2-design-principles)
3. [Foundations](#3-foundations)
4. [Component library](#4-component-library)
5. [Patterns](#5-patterns)
6. [Accessibility](#6-accessibility)
7. [Flutter implementation notes](#7-flutter-implementation-notes)
8. [Design-system governance](#8-design-system-governance)

---

## 1. Reference analysis (screen by screen)

Measurements are **approximate**: the mock-ups were scaled so a phone screen is 393 dp wide (the common modern Android and iOS frame) and distances rounded to the 4 dp grid. Treat them as design intent, then verify on device.

### 1.1 Image 1: three light screens (Dashboard, Resource Usage, Primary Node Overview)

**Screen A: Dashboard**

| Zone | What is there | Specification |
|---|---|---|
| Status bar | Time, Dynamic-Island-style cut-out, signal/Wi-Fi/battery | System-owned |
| Header row | Left: “Dashboard” (Medium 18) with date caption (secondary, 12). Right: two **40 dp white circular buttons** (bell with a small blue notification dot, user) | 16 dp side padding |
| Hero | Concentric ring gauge, about 290 dp across: **(1)** outer ring of ~48 dots whose colour goes violet `#8E92E7` to white along the progress; **(2)** a radial hatch band of ~120 thin ticks in pale blue; **(3)** a dashed inner circle; **(4)** white inner disc with a small blue shield-heart badge, the value “98.21%” (Medium ~40 sp), label “System Health” (secondary) and a **pill** “VERY GOOD” (blue on `#E8EDFF`) | Hero is vertically centred in the first 45% of the screen |
| Primary action | Pill button “Inspect Health Status ›” with leading pulse icon, `#2765FF`, subtle top sheen, 44 dp high | Centred under the ring |
| Stat row | Two equal white cards (radius ≈ 20): icon + label top-left, big value “98.98%” (Medium 26), trend line “↗ 0.02% vs yesterday” (blue delta + **monospace** caption) | 12 dp gap |
| List card | “Active Incidents” + “View All” link; rows with icon, title (Medium 14), caption “Payment Service · eu-west-1 · Just Now”, chevron | Row height ≈ 56 |
| Tab bar | Floating black pill, 4 tabs (Home, Resource, RAM, Settings), icon above label; **active tab: filled icon, blue label, glowing top notch** | See component NF-05 |

**Screen B: Resource Usage**

- Title bar: back circle (left), centred title, settings circle (right).
- **Segmented arc gauge** (≈ 220° sweep, 12 chunky rounded blocks in blue with a light 3D bevel; unfilled blocks pale). Inside: “Usage: **65.6%**” (blue value), “68.4 GB” (Medium 36), “of 104 GB allocated”. A thin dotted arc runs inside the blocks as a secondary track.
- **Card “Resource Performance”**: kebab menu, chart with a **hover/scrub line** and a left-aligned live readout “842 Mbps”; two series (blue inbound, amber outbound); legend with square swatches and “Last 24 hours” on the right.
- **Table card**: columns Service / Utilization / Status; status is **dot + word** coloured amber / red / green; kebab per row.

**Screen C: Primary Node Overview**

- White **product card** with a hero image (RAM module, soft shadow), then a **key-value spec list**: blue label, colon, value; hairline dividers.
- **Network Traffic card**: label, big value “518.00 Mbps” with green up-arrow, right-aligned mini KPIs (“Response Time 3.28 ms ↑21%”, “Server Uptime 10:02:00 ↓8%”), smooth violet area chart with x labels (-24h … Now).

### 1.2 Image 2: dashboard close-up and component sheet

Confirms the details: the ring is built from **three visual layers** (dots, hatch band, dashed circle), the stat cards have an icon in a **blue-tinted rounded square**, delta text is **monospace** and the area chart fades to transparent with no axis lines. The “Resource Performance” chart has a vertical **hatched fill up to the scrub point** (vertical hairlines) and a **blue arrow-capped line** marking the selected time.

### 1.3 Image 3: three dark screens (Sleep Overview, Heart, Body Age)

**Screen D: Sleep Overview**

| Zone | Specification |
|---|---|
| Title bar | Back circle (`#353535`), title “Sleep Overview”, kebab circle |
| **Number ticker** | Dot-matrix digits in a row: “85 86 **87** 88 89”. The active value is white and ≈ 64 dp tall; neighbours shrink and fade to `#676768` (about 70% and 45% size) |
| Caption | “Sleep Score” (secondary) |
| **Glow header card** | Full-bleed, 32 dp radius; **violet glow at the bottom**; copy: “Your sleep was [VERY GOOD], but your recovery markers [RHR & HRV] need attention.” with **inline monospace chips** (outlined pill, uppercase) |
| Card 2 (overlaps the glow card) | “Sleep Stages”, kebab, **stepped area chart** (four levels: awake white-blue gradient, light `#87CCFF`, deep `#7782FD`), moon and sun markers in small circles at the start and end, dotted guide lines, x labels 10PM … 4AM |
| **Tile grid 2×2** | Glass tiles ≈ 176×100 dp: value (“8 h 32 m” with **superscript units**), kebab, label at bottom-left |

**Screen E: Heart**

- Glow card with **red glow**: “Respiratory Rate” + kebab; **tick ring**: 24 radial ticks (each ≈ 14 dp long, spaced 15°) around a 230 dp circle; centre: dot-matrix “17”, caption “Breaths per Minutes”, pill “NORMAL”.
- Card “Heart Rate”: dropdown pill “Today ⌄” (top-right), **red stepped chart** with area fill fading downward, a tooltip tag “98 BPM” on a vertical red line, x labels 10 AM … 6 PM.
- Tiles: “143 bpm Highest Heart Rate”, “89 bpm AVG. Heart Rate”.

**Screen F: Body Age**

- Glow card with **green glow**: dot-matrix “23”, “Body Age”, pill “7 Years Younger”.
- Card “Fitness Level”: **fine tick ring** (≈ 60 ticks) with 12 **mint** active ticks and the rest grey; centre “12%” (Medium 32), “Body Fat”, pill “Healthy”; **side ticker** “11%” and “13%” fading out left and right (a horizontal number picker feel).
- Tiles: Muscle Score 86, Cardio Fitness 91, and two more.

### 1.4 Image 4: dark close-ups

Shows the **“glass” treatment**: tiles have a darker centre, a lighter edge and a **faint top highlight**, with ≈ 24 dp radius; the Sleep Stages card is a standalone 40 dp-radius panel. Dot-matrix numerals have a **6×10 dot grid** per glyph, drawn as round dots in white.

### 1.5 The reusable design language (what we extract)

1. **Hero = ring or ticker + one number + one pill.** Every hero reduces a system to *one number and one word*.
2. **Glow header card + stacked sheet.** A coloured glow, then the next card overlaps it.
3. **Dot-matrix numerals** for the single most important number on a screen.
4. **Thin tick rings and segmented arcs** for gauges; never a plain filled donut.
5. **Stepped lines** for discrete state over time; **smooth area** for continuous flow.
6. **Glass tiles in a 2-column grid**: value, superscript unit, kebab menu, label.
7. **Dot + word status**, **monospace chips** inline in sentences.
8. **Round icon buttons** for secondary navigation, **floating pill tab bar** for primary.

---

## 2. Design principles

| # | Principle | Meaning for NetFuse |
|---|---|---|
| P1 | **One number, one word** | Each hero shows one figure (bonded Mbps) and one state word. Details sit one tap lower. |
| P2 | **Calm by default, loud only when needed** | Healthy states are quiet (slow mint breathing). Only warnings pulse; only failures turn coral. |
| P3 | **Honest, never alarming** | Plain-language copy (your section 12): what happened, why it matters, what to do. Codes are small and secondary. |
| P4 | **Glanceable from a distance** | The glow colour carries the state; the numeral is readable at arm’s length (hero numerals ≥ 64 dp). |
| P5 | **Control without risk** | Data budgets and link roles are one tap away, with sensible cost-safe defaults (cellular starts as *backup only*). |
| P6 | **Works when the UI is dead** | The tunnel runs in a Kotlin service; the UI re-attaches and renders the reported state. Skeletons, never blank screens. |
| P7 | **Colour is never alone** | Every status pairs a colour with an icon and a word. |
| P8 | **Fast on mid-range phones** | No live blur on lists, cached gradients, glow as a pre-rendered layer, 60 fps target. |

---

## 3. Foundations

### 3.1 Layout and grid

| Item | Value |
|---|---|
| Design frame | **393 × 852 dp** (primary), minimum supported **360 × 640 dp** |
| Base unit | **4 dp**; rhythm of 8 dp |
| Screen padding (content) | 16 dp |
| Hero card | Edge-to-edge (full-bleed), as in the dark references |
| Card inner padding | 20 dp (hero), 16 dp (standard) |
| Gap between cards | Overlap of 24 dp under the glow; otherwise 12 dp |
| Tile grid | 2 columns, 8 dp gap, tile height 100 dp (compact 84) |
| Safe areas | Respect status bar, gesture nav bar and display cut-outs; tab bar floats 16 dp above the inset |
| Large screens (≥ 600 dp) | Centre content at max 560 dp; tile grid becomes 3 columns at ≥ 840 dp; tab bar becomes a navigation rail |

**Spacing scale:** 2 · 4 · 8 · 12 · 16 · 20 · 24 · 32 · 40 · 48 · 64.

### 3.2 Corner radius

| Token | dp | Use |
|---|---|---|
| `r.xs` | 8 | Small chips inside tiles, tooltips |
| `r.sm` | 12 | Inputs, banners |
| `r.md` | 16 | Light-theme cards, list cards |
| `r.lg` | 24 | **Glass tiles** |
| `r.xl` | 32 | **Hero and dark cards** |
| `r.xxl` | 40 | Standalone chart panels, bottom sheets (top corners) |
| `r.pill` | 999 | Pills, buttons, tab bar |
| Circle | 40 dp Ø | Round icon buttons |

### 3.3 Elevation and depth

| Level | Dark theme | Light theme |
|---|---|---|
| L0 Canvas | `bg.canvas` | Lavender gradient |
| L1 Card | `surface1` + 1 px `border.default` | White, soft shadow `0 4 16 rgba(39,101,255,0.06)` |
| L2 Tile | `surface2` + top highlight gradient (`#FFFFFF` 6% to 0 over 40%) | `surface2` |
| L3 Raised or pressed | `surface3` | `surface3` |
| L4 Overlay (menu, sheet, dialog) | `surface4` + `scrim` | White + scrim 40% |

Dark theme **never uses drop shadows**; elevation is a lighter surface (see palette research in the README).

### 3.4 Typography

Fonts (all OFL, available in Google Fonts and the `google_fonts` package; **bundle the files as assets** so the first launch needs no network):

| Role | Family | Why |
|---|---|---|
| UI text | **Geist** (variable, 100 to 900) | Clean grotesque, close to the references |
| Labels, units, chips, deltas | **Geist Mono** | The references use a monospace for “vs yesterday”, “Mbps”, “VERY GOOD” |
| Hero numerals | **Doto** (variable; `wght` sets dot size, `ROND` sets roundness) | Dot-matrix numerals on a 6×10 grid, as in “87”, “17”, “23” |
| Hindi / Telugu fallback | Noto Sans Devanagari / Noto Sans Telugu | Geist does not cover these scripts (your open question 7). **Numerals stay Latin digits** in Doto. |

| Style | Family, size / line | Weight | Tracking | Use |
|---|---|---|---|---|
| `display.hero` | Doto 96 / 96 | 700, ROND 100 | 0 | Bonded Mbps on Home |
| `display.metric` | Doto 64 / 64 | 600 | 0 | Metric heroes (RTT, loss) |
| `number.xl` | Geist 40 / 44 (tabular) | 500 | -0.5 | Tile values, “12%” |
| `number.l` | Geist 26 / 32 (tabular) | 500 | -0.3 | Stat card values |
| `title.l` | Geist 20 / 28 | 500 | -0.2 | Screen titles in hero |
| `title.m` | Geist 16 / 24 | 500 | 0 | App bar, card titles |
| `body.m` | Geist 14 / 20 | 400 | 0 | Body copy |
| `body.s` | Geist 12 / 16 | 400 | 0.1 | Captions, dates |
| `label.mono` | Geist Mono 12 / 16 | 500 | 0.4 | Units, “vs yesterday”, axis labels |
| `chip.mono` | Geist Mono 11 / 14, UPPERCASE | 500 | 0.8 | Status pills, inline chips |
| `unit.sup` | Geist 14, raised 6 dp | 400 | 0 | “h” and “m” in “8ʰ 32ᵐ” |

Rules: use **tabular figures** for all live numbers; the hero numeral never wraps; honour system text scale but **clamp hero and tile values at 1.3×** (labels scale freely to 2.0×); minimum text size 12 sp.

### 3.5 Iconography

- **Style:** 24 dp grid, 1.75 dp rounded stroke, rounded joins (matches the thin icons in the references). Tab bar uses a **filled** variant for the active tab.
- **Sets:** a Lucide or Phosphor line set, plus **custom glyphs** for link types: Wi-Fi, Signal bars (cellular), Plug (Ethernet), Bluetooth, Relay phone.
- **Containers:** 40 dp round buttons (`surface5`), 32 dp rounded-square icon tiles tinted with the accent at 16% (see stat card in Image 2).
- **Illustrations (error screens):** mono-line, 160 dp, one accent colour; no faces, no characters.

### 3.6 Motion

| Token | Duration | Curve | Use |
|---|---|---|---|
| `motion.instant` | 90 ms | linear | Ripples, press feedback |
| `motion.quick` | 150 ms | `cubic(0.2, 0, 0, 1)` | Chip, switch, tooltip |
| `motion.base` | 240 ms | `cubic(0.2, 0, 0, 1)` | Cards, banners, tab content |
| `motion.emphasis` | 400 ms | `cubic(0.05, 0.7, 0.1, 1)` | Screen transitions, sheet, hero change |
| `motion.ring` | 600 ms | `cubic(0.2, 0, 0, 1)` | Tick ring and arc sweep to a new value |
| `motion.ticker` | 320 ms | ease-out | Number ticker roll |
| `motion.ambient` | 1.6 to 6 s | sine | Glow breathing and pulse (state-dependent, README 7.2) |

Signature motions: **(1) Number roll**: when a value changes, the ticker slides to it, neighbours cross-fade (as in “85 86 87 88 89”). **(2) Ring sweep**: active ticks light up in order, 8 ms apart. **(3) Glow hand-over**: when state changes, the old glow cross-fades to the new in 400 ms while the pill text swaps. **(4) Stacked sheet**: the second card slides up 24 dp under the glow when a screen opens.

**Reduce motion:** replace sweeps, rolls and breathing with 150 ms cross-fades; no parallax.

### 3.7 Haptics

| Event | Haptic |
|---|---|
| Connect pressed | Light impact |
| Bonded achieved | Success pattern (double tick) |
| Link lost | Warning (single medium) |
| Failure / security | Error pattern (long) |
| Slider detents (every 100 MB) | Selection tick |
| Disconnect | Light impact |

### 3.8 Sound

None. Haptics and visuals only (this app often runs in quiet places).

---

## 4. Component library

Naming: `NF-xx`. Each component lists purpose, anatomy, specs, states and the reference it comes from. Widget names follow your Flutter layout (`core/` for primitives, `features/` for composites).

### Primitives

#### NF-01 Round icon button · `NfIconButton`
- **Purpose:** back, kebab, settings, bell. **Ref:** header circles in all screens.
- **Specs:** 40 dp Ø visible, **48 dp touch target**, fill `surface5` (dark) or white (light), icon 20 dp `text.primary`, optional 8 dp badge dot (`primary`) top-right.
- **States:** default · pressed (`surface3`, scale 0.96) · focused (2 dp `primary` ring) · disabled (40% opacity).
- **A11y:** semantic label required (“Back”, “More options”, “Error center, 2 new”).

#### NF-02 Buttons · `NfButton`
| Variant | Fill | Text | Use |
|---|---|---|---|
| Primary | `primary` with a 6% white top sheen | `on.primary` | One main action per screen |
| Tonal | `primary.container` | `primary` | Secondary action |
| Ghost | none | `primary` | Tertiary, “View All” |
| Destructive | `danger.fill` | white | Delete device, stop session |
| Pill action | Primary with trailing chevron | | “Inspect Link Health ›” (ref) |

Sizes: **L** 56 dp (full width, onboarding), **M** 48 dp (default), **S** 40 dp (inline). Radius pill. Icon 20 dp. **States:** default · pressed (overlay 12%) · loading (spinner replaces label, width locked) · disabled (40%) · focused ring. Label: Geist 15/20 Medium.

#### NF-03 Status pill / chip · `NfPill`
- **Ref:** “VERY GOOD”, “NORMAL”, “Healthy”, “7 Years Younger”, inline “RHR & HRV”.
- **Specs:** height 24 dp, horizontal padding 10 dp, `chip.mono`, 1 px outline `border.default` plus accent fill at 14%. Optional leading 6 dp dot.
- **Variants:** `bonded` (mint) · `degraded` (amber) · `failed` (coral) · `info` (sky) · `connecting` (violet, animated dot) · `neutral`.
- **Inline mode:** sits in body text baseline-aligned; **tappable** chips open the related detail (for example tapping `WI-FI` opens that link).
- **Rule:** text is `chip.mono` uppercase, max 18 characters.

#### NF-04 Dot-matrix numeral and ticker · `NfDotNumeral`, `NfDotTicker`
- **Ref:** “87”, “17”, “23” and the “85 86 **87** 88 89” strip.
- **Specs (numeral):** Doto, `display.hero` or `display.metric`, white, tabular. Dot size via `wght` 600 to 700; use `ROND` 100.
- **Ticker:** active value centred at 100% scale; ±1 neighbours 70% scale / `text.tickerMuted`; ±2 neighbours 45% scale / 35% opacity. Neighbours are **decorative** and hidden from screen readers.
- **Behaviour:** value changes roll over `motion.ticker`; drag horizontally to scrub **only in settings pickers** (data budget), never on live readouts.
- **Fallback:** if Doto is missing, use Geist Mono 500 at the same size.
- **A11y:** announce the value once per 2 s at most when live-updating (throttled), format “186 megabits per second”.

### Navigation

#### NF-05 Floating tab bar · `NfTabBar`
- **Ref:** black pill with 4 tabs in the light screens.
- **Specs:** height **68 dp**, margin 24 dp from each side, 16 dp above the system inset, radius pill, fill `#101010` (light) or `surface3` + `border.default` (dark). Four items, each: 24 dp icon over `label` 11 sp.
- **Active tab:** filled icon, `primary` label, a 24×3 dp top notch in `primary` with a faint vertical light cone below it (as in the references), 240 ms slide between tabs.
- **Content behind it:** lists scroll under the bar; add 96 dp bottom padding and a 24 dp fade to canvas.
- **Tabs (NetFuse):** Home · Links · Usage · Settings (the screens in section 7.1 of your plan map to these).
- **Hide rules:** hidden **only** on onboarding and on full-screen errors; it stays visible while scrubbing charts.
- **A11y:** `tab` role, selected state announced, 48 dp minimum item height.

#### NF-06 App bar · `NfAppBar`
- Two variants: **Title bar** (back circle · centred title 16 · optional action circle) and **Home bar** (left: greeting or app name + date caption; right: bell button + settings button).
- Height 56 dp; transparent over the glow card; title fades in when the hero scrolls away.

### Hero and gauges

#### NF-10 Glow header card · `NfGlowCard`
- **Ref:** violet, red, green header cards.
- **Specs:** full-bleed, radius `r.xl`, height by content (Home hero ≈ 420 dp, metric hero ≈ 300 dp). Layers and colours: README section 7.
- **Slots:** `title` (top-left, with optional kebab), `center` (ring, numeral or sentence), `pill` (state word), `footer` (optional).
- **States:** one per glow kind (bonded, degraded, singlePath, connecting, reconnecting, failed, security, idle).
- **Performance:** render the glow as a cached `RepaintBoundary` image with an animated opacity; no `BackdropFilter` on this card.
- **Overlap:** the following card is offset −24 dp.

#### NF-11 Tick ring gauge · `NfTickRing`
- **Ref:** respiratory ring (24 ticks) and fitness ring (≈ 60 ticks).
- **Specs:** diameter 232 dp (hero) or 160 dp (inline). Tick length 14 dp (radial variant) or 10 dp (fine variant), width 2.5 dp, round caps. Inactive tick `#4A4A4F` (decorative); active tick = state colour (mint in bonded).
- **Data mapping (Home):** ticks represent **bonded throughput as a share of the session’s recent peak** (not of a theoretical maximum). Centre = Doto numeral in Mbps, caption “Mbps down”, pill = state.
- **Variants:** `radial` (24 ticks, ticks point outward, like Heart), `arc` (60 ticks, 270° sweep with 12 lit, like Fitness), `dual` (outer ring download, inner ring upload).
- **Animation:** sweep in `motion.ring`; the last lit tick glows 8 dp.

#### NF-12 Segmented arc gauge · `NfSegArc`
- **Ref:** “Resource Usage” arc.
- **Specs:** 12 rounded blocks, 220° sweep, diameter 240 dp, block gap 4°. Filled blocks `primary` with a 1 px inner highlight; empty blocks `bg.track` (light) or `surface3` (dark). A dotted inner track.
- **Use:** **per-link data budget** (“1.2 GB of 2 GB today”) and server load. Centre text: percent in `primary`, value in `number.xl`, caption “of 2 GB budget”.
- **States:** normal · 80% (amber blocks from 9 up) · 100% (all amber plus “Budget reached” pill).

#### NF-13 Dotted dial · `NfDotDial`
- **Ref:** dashboard ring (dots, hatch band, dashed circle) in the light theme.
- **Specs:** 290 dp. Layers: 48 progress dots (violet to white), 120-tick pale hatch band, dashed inner ring, 190 dp disc. Used as the **light-theme Home hero** and as the **Link Health score**.
- **Dark equivalent:** use NF-11.

### Cards and data

#### NF-20 Stat tile · `NfStatTile`
- **Ref:** “8 h 32 m / Sleep Time”, “143 bpm”.
- **Specs:** 176×100 dp (compact 84), radius `r.lg`, `surface2` with top highlight, padding 16. Value `number.xl` with **superscript unit**; label `body.s` secondary at bottom-left; kebab 24 dp top-right.
- **Variants:** plain · with delta (`label.mono`, ▲ mint or ▼ coral, **plus the word** “up”/“down” for screen readers) · with sparkline (last 60 s) · tappable (opens detail).
- **States:** default · pressed (`surface3`) · loading (skeleton shimmer) · stale (value `text.tertiary` plus a small clock icon when data is older than 3 s).
- **Content (Home grid):** Bonded ↓, Bonded ↑, Latency, Packet loss; (Usage): Today, This month, per-link totals.

#### NF-21 Stat card with icon · `NfStatCard`
- **Ref:** “Request success”, “Overall Uptime” (light).
- **Specs:** icon in a 32 dp rounded-square tinted `primary.container`, label, value `number.l`, delta caption in `label.mono` (“↗ 0.02% vs yesterday”).
- **Use:** Link detail page, Diagnostics summary (“Session uptime”, “Failover count”).

#### NF-22 Link card · `NfLinkCard` (the key NetFuse component)
- **Anatomy:** transport glyph in a 40 dp circle tinted with the link colour · name (“Jio 5G · Mobile data”, “Home Wi-Fi 5 GHz”) · state pill · kebab → mini-metric row (↓ Mbps · ↑ Mbps · RTT ms · loss %) → data-used bar (thin, link colour) with “412 MB today” → **role segmented control** (Aggregate | Backup | Off).
- **Specs:** radius `r.xl` (full-width inside the 16 dp padding, radius `r.lg`), `surface1`, 1 px `border.default`, a 3 dp link-colour accent along the top-left edge. Height 132 dp collapsed, 220 dp expanded (shows budget slider and “use only if Wi-Fi is slower than X”).
- **States:** `ready` · `probing` (violet ring spinner) · `blocked` (amber lock + “Sign in required” action) · `lost` (greyed, “Disconnected”, collapses after 10 s) · `budgetReached` (amber) · `unsupported` (USB adapter not recognised, with help link) · `backupOnly` (dashed outline) · `disabled`.
- **Gestures:** tap expands; long-press opens quick menu (Test link, Rename, Open settings); swipe left reveals **Disable** (undo toast 5 s).
- **Entrance and exit:** new links slide in from the right with a 400 ms emphasis curve; lost links fade to grey, then collapse.
- **Mapping:** one `LinkSnapshot` (`id, transport, role, state, downMbps, upMbps, rttMs, lossPercent, bytesUsedToday`).

#### NF-23 Key-value list · `NfKeyValueList`
- **Ref:** “Server Type : Rack-mount…”, “Installed RAM : 16 GB…”.
- **Specs:** label (`primary`, 14) · colon column · value (`text.primary`, 14); rows 40 dp; hairline `border.subtle`.
- **Use:** Link details (IP type, MTU, gateway, signal), Server details (region, load, protocol), Device info.

#### NF-24 Data list row · `NfListRow`
- **Ref:** “Service / Utilization / Status” table and “Active Incidents”.
- **Specs:** 56 dp; leading 32 dp icon tile; title 14 Medium; caption 12 secondary; trailing value or chevron or **dot + word** status; swipe or kebab for actions.
- **Use:** Error center entries, server regions list (name, RTT, load), diagnostics results.

#### NF-25 Hero image card · `NfDeviceCard`
- **Ref:** the RAM product card.
- **Use:** Link detail header: a clean illustration of the transport (phone with signal rings, router, USB adapter) on `surface1`, 160 dp tall, with soft inner shadow.

### Charts

All charts: no outer border, 1 px grid at `rgba(255,255,255,0.06)`, axis labels `label.mono` in `text.tertiary`, animate in 600 ms, **text summary available to screen readers** (“Download speed over the last 24 hours, average 142, peak 231 at 21:40”).

| ID | Component | Ref | Spec |
|---|---|---|---|
| NF-30 | **Stepped area chart** `NfStepChart` | Sleep Stages, Heart Rate | Stepped line, 2 px, area fill 24% to 0. Used for **link state history** (Bonded, Degraded, Single, Offline as four levels) and **packet loss**. End markers (moon/sun style) become “connected” and “now” glyphs. |
| NF-31 | **Smooth area chart** `NfAreaChart` | Network Traffic | 2 px smoothed line, gradient fill, no gridlines, x labels (-24h … Now). Used for **bonded throughput**. |
| NF-32 | **Dual-series chart with scrubber** `NfDualChart` | Resource Performance | Inbound `primary`, outbound `amber`; legend with 12 dp square swatches; **scrub**: long-press or drag shows a vertical line with arrow caps, a tooltip, and the live readout (“842 Mbps”) in the top-left updating as you drag. Haptic tick when crossing a grid line. |
| NF-33 | **Per-link stacked bars** `NfUsageBars` | n/a (new) | 7-day stacked bars, one segment per link colour, rounded 6 dp, today highlighted. Tap a bar for the day detail. |
| NF-34 | **Sparkline** `NfSpark` | n/a | 60-second line inside tiles and link cards, no axes, last point as a 6 dp dot. |
| NF-35 | **Range dropdown pill** `NfRangePill` | “Today ⌄” | 32 dp pill, opens a menu: Live · 1 h · Today · 7 days. |

Chart colour assignments are in README section 9.

### Controls

| ID | Component | Spec |
|---|---|---|
| NF-40 | **Switch** | 52×32 dp, track off `surface3` with `border.strong`, on `primary`; thumb 24 dp (28 on press); label to the left, supporting text under. |
| NF-41 | **Segmented control** (link role) | 3 segments, height 40 dp, radius pill, selected segment `primary.container` with `primary` text and a 1 px `primary` outline. Icons plus words (“Aggregate”, “Backup”, “Off”). |
| NF-42 | **Slider with numeric readout** (data budget) | Track 4 dp, thumb 24 dp, **detents every 100 MB**, live Doto readout above, “No limit” at the far end. Haptic tick at each detent. |
| NF-43 | **Radio card** (server region) | Row 64 dp: flag-free region name, ping in `label.mono` (“Chennai · 18 ms”), load bar; selected state outlined `primary`. |
| NF-44 | **Checklist item** (onboarding) | 24 dp circle → check; states pending / in progress (spinner) / done (mint) / needs attention (amber). |
| NF-45 | **Text field** | 56 dp, radius `r.sm`, `surface3` fill, 1 px `border.strong`, floating label, error text below with icon. |

### Feedback and states

| ID | Component | Spec |
|---|---|---|
| NF-50 | **Inline banner** (Warning, Info) | Under the app bar, radius `r.sm`, accent at 14% fill plus 1 px accent outline, icon + 2 lines + action text button + dismiss ×. Slides down 240 ms; collapses when resolved. |
| NF-51 | **Bottom sheet** (Actionable) | Radius top `r.xxl`, grabber, illustration 96 dp, title, message, primary and secondary buttons; scrim 60%. |
| NF-52 | **Full-screen error** (Blocking, Security) | Glow header (coral) + 160 dp illustration, title (title.l), message (body.m), numbered steps, primary and secondary actions, “Details” expander with support code and Copy chip. Security variant: static intensified glow and a single primary action; **no auto-retry**. |
| NF-53 | **Toast / snackbar** | Bottom, above the tab bar, `surface4`, 4 s (5 s with Undo). |
| NF-54 | **Dialog** | Confirmations only (delete device, force bonding); 2 actions max; radius `r.xl`. |
| NF-55 | **Skeleton** | Shapes mirror final layout; shimmer is a violet-tinted sweep (the connecting glow), 1.4 s. Never show a blank card. |
| NF-56 | **Empty state** | Illustration 120 dp, one-line title, one action (“Add another connection to start bonding”). |
| NF-57 | **Support code chip** | `chip.mono` “SRV-001” with a copy icon; confirms “Copied” via toast. |
| NF-58 | **System notification** | Persistent foreground notification (README F10): title “NetFuse · Bonded”, text “Wi-Fi + Mobile · 186 Mbps”, actions **Disconnect**, **Open**. Colour: small icon tinted by state (Android shows monochrome; keep the glyph simple). |

### Connect orb (Home centrepiece)

#### NF-60 Connect control · `NfConnectOrb`
- **What:** a 96 dp circular button at the centre of the tick ring when idle. Tapping it connects. Once connected, the ring becomes the speed gauge and the orb shrinks into a **Disconnect** pill below the hero.
- **States:**

| State | Appearance |
|---|---|
| Idle | Dim ring, orb with power glyph and label “Connect”, neutral glow |
| Preparing / discovering / handshaking | Orb replaced by progress text (“Finding links… 2 found”) inside the violet shimmer; ring ticks light one by one |
| Bonded | Ring shows Mbps, mint glow, pill “BONDED · 2 LINKS” |
| Degraded | Amber glow, pill “DEGRADED · 1 OF 2” |
| Single path | Sky glow, pill “ONE LINK” plus tip chip |
| Failed | Coral glow, orb returns with “Retry” |

- **Slow connect:** after 8 s the caption expands to the current step (your section 12.8).
- **A11y:** one control, label updates with state, hint “Double tap to connect”.

---

## 5. Patterns

| Pattern | Rule |
|---|---|
| **Hero + sheet** | Every top-level screen starts with a glow card (hero) and a card stack that overlaps it by 24 dp. |
| **One-number hero** | One Doto numeral and one pill; secondary values go in tiles. |
| **Skeleton first** | Show the layout immediately from cached state; update as snapshots arrive (every ~500 ms while visible). |
| **Throttled live data** | Numbers animate at 2 Hz, charts at 1 Hz, screen-reader announcements at most every 2 s. |
| **Progressive disclosure** | Home shows state and speed; tap a link for details; tap “Inspect” for diagnostics. |
| **Cost-safe defaults** | Cellular links default to *Backup only* with a budget prompt on first enable (R10 in your risk register). |
| **Explain, then act** | Permission screens explain *why* first, then trigger the system dialog (your section 7.1). |
| **Error surface by severity** | Chip → banner → sheet → full screen → security screen (README 8.1). |
| **Undo over confirm** | Disabling a link, dismissing a banner and clearing history use Undo toasts; confirm dialogs are reserved for destructive account actions. |

---

## 6. Accessibility

| Area | Requirement |
|---|---|
| Contrast | Text 4.5:1, large text and icons 3:1, chart series and control borders 3:1 (audit in README section 10) |
| Targets | 48×48 dp minimum, 8 dp spacing |
| Screen reader | TalkBack labels on every control; hero announces “Bonded, two links, 186 megabits per second down”; link cards read “Wi-Fi, ready, 120 down, 18 up, 14 milliseconds” |
| Live regions | State changes use polite announcements (assertive only for Blocking and Security errors) |
| Colour | Never the only cue; link types have glyphs and dash patterns |
| Motion | “Remove animations” disables all ambient and sweep animations (see 3.6) |
| Text scale | Layouts verified at 1.0, 1.3 and 2.0; hero values clamp at 1.3 |
| Focus order | Hero → pill → tiles → links → tab bar; keyboard and switch access supported |
| Cognitive | One primary action per screen; plain-language errors; no timeouts on reading |
| Testing | Flutter golden tests per state in dark and light at 3 text scales (your section 16), plus a TalkBack pass per release |

---

## 7. Flutter implementation notes

### 7.1 Folder mapping (matches your repository layout)

```
app/lib/core/theme/
  nf_colors.dart        # tokens (README section 12)
  nf_typography.dart    # TextTheme + Doto helpers
  nf_spacing.dart       # spacing and radius constants
  nf_motion.dart        # durations and curves
  glow.dart             # GlowKind, GlowSpec
app/lib/core/widgets/   # NF-01 .. NF-06, NF-10 .. NF-13, NF-20 .. NF-25, NF-30 .. NF-35, NF-40 .. NF-45
app/lib/features/*/presentation/   # composites (Home hero, Link card list, error screens)
app/assets/fonts/       # Geist, Geist Mono, Doto (OFL files + licence text)
```

### 7.2 Typography helpers

```dart
// core/theme/nf_typography.dart
import 'package:flutter/material.dart';

class NfType {
  static const doto = 'Doto';       // declared in pubspec.yaml fonts:
  static const geist = 'Geist';
  static const mono = 'GeistMono';

  static TextStyle heroNumeral(Color c) => TextStyle(
        fontFamily: doto, fontSize: 96, height: 1.0, color: c,
        fontVariations: const [FontVariation('wght', 700), FontVariation('ROND', 100)],
      );
  static TextStyle metricNumeral(Color c) => heroNumeral(c).copyWith(
        fontSize: 64, fontVariations: const [FontVariation('wght', 600), FontVariation('ROND', 100)]);
  static TextStyle chip(Color c) => TextStyle(
        fontFamily: mono, fontSize: 11, height: 14 / 11, letterSpacing: 0.8,
        fontWeight: FontWeight.w500, color: c);
  static const tabular = [FontFeature.tabularFigures()];
}
```

### 7.3 Glow header card (sketch)

```dart
class NfGlowCard extends StatelessWidget {
  const NfGlowCard({super.key, required this.kind, required this.child, this.height = 300});
  final GlowKind kind; final Widget child; final double height;

  @override
  Widget build(BuildContext context) {
    final nf = context.nf;
    final spec = glowSpecs[kind]!;
    final reduce = MediaQuery.of(context).disableAnimations;
    return RepaintBoundary(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: nf.surface1,
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32), top: Radius.circular(32)),
          border: Border.all(color: nf.borderDefault),
          gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [spec.fade, spec.fade, spec.mid, spec.core],
            stops: const [0.0, 0.30, 0.70, 1.0],
          ),
        ),
        child: Stack(children: [
          // radial bloom, grain and top highlight are separate cached layers
          Positioned.fill(child: _Bloom(color: spec.core, animate: spec.animated && !reduce, period: spec.pulse)),
          Positioned.fill(child: child),
        ]),
      ),
    );
  }
}
```

### 7.4 Performance guardrails

- Glow, tick ring and dot-matrix digits are painted once into `Picture` caches and animated through opacity or a single rotation, not by repainting 120 ticks every frame.
- No `BackdropFilter` inside scrolling lists; use pre-tinted fills instead.
- Chart widgets (`fl_chart`, as in your package list) must receive down-sampled data (max 240 points).
- Provider rebuilds are scoped with `select` so a 500 ms snapshot only rebuilds the widgets whose field changed.

### 7.5 Testing

- One golden per component state, dark and light, at 1.0 and 2.0 text scale.
- A **component gallery** route (debug only) listing every `NF-xx` in every state; this doubles as the prototype for design review.

---

## 8. Design-system governance

| Topic | Rule |
|---|---|
| Ownership | One owner (you, or the designer on the project) approves new components |
| Adding a component | Needs: purpose, two uses, states table, accessibility notes, golden tests |
| Tokens | No hard-coded hex or sizes in feature code; lint rule `no_raw_colors` |
| Versioning | Semantic versions in this document header; changelog at the bottom |
| Copy | Strings via `intl`; every error string reviewed against “what happened, why, what now” |
| Definition of Done (UI) | Matches your README appendix E, plus: dark and light goldens, TalkBack label, reduce-motion behaviour |

**Changelog**
- 1.0 (29 Nov 2026): first release; components NF-01 to NF-60.
