# NetFuse Information Architecture, Navigation and Prototype Specification

> **Document 4 of 4.** Visuals: [`README.md`](README.md) · Components (`NF-xx`): [`02-design-system.md`](02-design-system.md) · Flows and copy: [`03-user-flow-and-onboarding.md`](03-user-flow-and-onboarding.md)
> Version 1.0 · 29 Nov 2026

## Contents

1. [Information architecture](#1-information-architecture)
2. [Navigation architecture](#2-navigation-architecture)
3. [Screen inventory](#3-screen-inventory)
4. [Wireframes of the key screens](#4-wireframes-of-the-key-screens)
5. [Component interaction specification](#5-component-interaction-specification)
6. [State matrix: what each screen shows per tunnel phase](#6-state-matrix)
7. [Transitions and motion choreography](#7-transitions-and-motion-choreography)
8. [Adaptive layout](#8-adaptive-layout)
9. [Prototype build plan](#9-prototype-build-plan)
10. [Traceability and handoff](#10-traceability-and-handoff)

---

## 1. Information architecture

### 1.1 Principles

1. **Few top-level places.** Four tabs, matching the four-tab bar in your references.
2. **State first.** The first thing on every top-level screen is the current state of the connection.
3. **Depth by need.** Home answers “am I connected and how fast?”; Links answers “what is each connection doing and what may it cost?”; Usage answers “how much have I used?”; Settings answers “how should it behave?”.
4. **Errors are a layer, not a place.** Errors appear over any screen by severity, with a history in the Error center.
5. **The service owns state.** Every screen renders the same `TunnelSnapshot`; screens differ only in how much of it they show.

### 1.2 Sitemap

```mermaid
flowchart TD
  ROOT["NetFuse"] --> ONB["Onboarding (first run)"]
  ROOT --> SHELL["App shell with floating tab bar"]
  ROOT --> OVL["Overlay layer (state-driven)"]

  SHELL --> HOME["Home"]
  SHELL --> LINKS["Links"]
  SHELL --> USAGE["Usage"]
  SHELL --> SET["Settings"]

  HOME --> SUM["Session summary"]
  HOME --> WHY["Why this mode? (sheet)"]
  HOME --> DIAG["Diagnostics"]
  DIAG --> SEND["Send diagnostics preview"]
  HOME --> EC["Error center (bell)"]
  EC --> ECD["Error detail"]

  LINKS --> LD["Link detail"]
  LINKS --> ADD["Add connection (sheet)"]
  LD --> LH["Link history"]

  USAGE --> DAY["Day detail"]

  SET --> REG["Server region"]
  SET --> FAIL["Failure mode"]
  SET --> KEEP["Keep NetFuse running"]
  SET --> APP["Appearance and language"]
  SET --> PRIV["Privacy and telemetry"]
  SET --> DEV["Device and account"]
  SET --> ABOUT["About"]
  SET --> DIAG

  OVL --> CHIP["Chip on card (Info)"]
  OVL --> BAN["Banner (Warning)"]
  OVL --> SHEET["Bottom sheet (Actionable)"]
  OVL --> FULL["Full-screen error (Blocking)"]
  OVL --> SEC["Security screen"]
  OVL --> REC["Recovery screen (SYS-001, SYS-002)"]
```

### 1.3 Content model: data to screens

All fields come from the bridge contract in your section 7.2.

| Object | Fields (from your Pigeon contract) | Shown on | Update rate while visible |
|---|---|---|---|
| **Tunnel** | `phase`, `strategy`, `strategyReason`, `bondedDownMbps`, `bondedUpMbps`, `activeError` | Home hero, pill, banners, notification | ~500 ms (UI shows 2 Hz) |
| **Link** | `id`, `transport`, `role`, `state`, `downMbps`, `upMbps`, `rttMs`, `lossPercent`, `bytesUsedToday` | Home link strip, Links, Link detail, Usage | ~500 ms |
| **Error** | `code`, `context`, `timestampMs` | Banners, sheets, full screens, Error center | Immediate |
| **Server** | region, RTT, load, status (HTTPS `GET /v1/servers`) | Region picker, Home footer chip | On open, then every 60 s |
| **Session** | start time, data per link, duration | Session summary, Usage | On end |
| **Usage history** | per link per day (Drift) | Usage, budget rings | On open |
| **Settings** | fail mode, theme, language, telemetry, link policies, budgets | Settings, Link detail | On change |
| **Diagnostics** | self-test results, MTU, DNS and IPv6 status | Diagnostics | On run |

### 1.4 Labelling system

Short, plain, consistent nouns.

| Use | Avoid |
|---|---|
| Link / Connection (one chosen: **Connection** in UI copy, **Link** in tabs and developer docs) | Path, Interface, Transport |
| Bonded | Aggregated, multipath |
| Backup only | Standby, Failover-only |
| Budget | Quota (reserved for the server plan, SRV-004) |
| Region | Node, Endpoint |
| Best link only | Single-path mode |

---

## 2. Navigation architecture

### 2.1 Pattern

- **Primary navigation:** floating tab bar (`NF-05`), four tabs: **Home · Links · Usage · Settings**.
- **Secondary:** round icon buttons in the app bar (back, kebab, bell).
- **Tertiary:** in-card links (“View all”, “Why?”) and chips.
- **Overlays:** sheets, dialogs and full-screen error states, driven by **app state** (the error presenter), not pushed by feature code.
- **Tab state is preserved** (each tab keeps its own stack and scroll position).
- **Re-tapping the active tab** scrolls to top; a second tap pops to the tab root.

| Tab | Icon (line / filled) | Root screen | Badge |
|---|---|---|---|
| Home | house / house-filled | Home | none |
| Links | layers or network / filled | Links | dot when a link needs attention (blocked, budget reached) |
| Usage | bars / filled | Usage | none |
| Settings | gear / filled | Settings | dot when a required permission is missing |

The bell in the Home app bar opens the **Error center**; its dot shows unread items. Diagnostics is reached from Home (“Inspect link health ›”, the NetFuse version of the “Inspect Health Status” button in your reference) and from Settings.

### 2.2 Route table (go_router)

| Route | Screen | Params | Shell tab | Guard |
|---|---|---|---|---|
| `/splash` | Splash | | none | none |
| `/onboarding/:step` | Onboarding OB-01…OB-12 | `step` | none | Redirect here until onboarding is complete |
| `/home` | Home | | Home | Onboarding complete |
| `/home/summary` | Session summary | `sessionId?` | Home | |
| `/home/diagnostics` | Diagnostics | | Home | |
| `/home/diagnostics/send` | Send diagnostics preview | | Home | |
| `/home/errors` | Error center | | Home | |
| `/home/errors/:id` | Error detail | `id` | Home | |
| `/links` | Links | | Links | |
| `/links/:id` | Link detail | `id` | Links | Link must exist, else back to `/links` with a toast |
| `/links/:id/history` | Link history | `id` | Links | |
| `/usage` | Usage | | Usage | |
| `/usage/:day` | Day detail | ISO date | Usage | |
| `/settings` | Settings | | Settings | |
| `/settings/region` | Server region | | Settings | |
| `/settings/failure-mode` | Failure mode | | Settings | |
| `/settings/keep-running` | Keep NetFuse running | | Settings | |
| `/settings/appearance` | Appearance and language | | Settings | |
| `/settings/privacy` | Privacy and telemetry | | Settings | |
| `/settings/device` | Device and account | | Settings | |
| `/settings/about` | About | | Settings | |
| `/recovery/:kind` | Recovery (`killed`, `crash`) | `kind` | none | Shown by redirect |

**Not routes (overlays):** bottom sheets, dialogs, banners, toasts, Blocking and Security screens.

### 2.3 Redirect and deep-link rules

| Situation | Behaviour |
|---|---|
| Fresh install | `/splash` → `/onboarding/welcome` |
| Onboarding incomplete | Always redirected to the saved step |
| Crash marker present | `/recovery/crash` once, then continue |
| Desired state connected but service absent | `/recovery/killed` |
| Notification tap: foreground | `/home` |
| Notification tap: link lost | `/links` |
| Notification tap: budget reached | `/links/:id` |
| Notification tap: another VPN | `/home` with the banner raised |
| System “Always-on VPN” settings return | `/home` |
| Unknown deep link | `/home` |

Custom scheme `netfuse://` mirrors the paths above (for example `netfuse://links/wifi-1`).

### 2.4 Router sketch

```dart
// app/lib/core/router/router.dart (sketch)
final routerProvider = Provider<GoRouter>((ref) {
  final boot = ref.watch(bootStateProvider);   // onboardingStep, crashMarker, desiredConnected, serviceAlive

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: ref.watch(routerRefreshProvider),
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (boot.loading) return loc == '/splash' ? null : '/splash';
      if (!boot.onboardingDone && !loc.startsWith('/onboarding')) return '/onboarding/${boot.onboardingStep}';
      if (boot.crashMarker && loc != '/recovery/crash') return '/recovery/crash';
      if (boot.onboardingDone && boot.desiredConnected && !boot.serviceAlive && loc != '/recovery/killed') {
        return '/recovery/killed';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(path: '/onboarding/:step', builder: (_, s) => OnboardingScreen(step: s.pathParameters['step']!)),
      GoRoute(path: '/recovery/:kind', builder: (_, s) => RecoveryScreen(kind: s.pathParameters['kind']!)),
      StatefulShellRoute.indexedStack(
        builder: (_, __, shell) => AppShell(navigationShell: shell),   // hosts NfTabBar and the overlay layer
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (_, __) => const HomeScreen(), routes: [
              GoRoute(path: 'summary', builder: (_, __) => const SessionSummaryScreen()),
              GoRoute(path: 'diagnostics', builder: (_, __) => const DiagnosticsScreen(), routes: [
                GoRoute(path: 'send', builder: (_, __) => const SendDiagnosticsScreen()),
              ]),
              GoRoute(path: 'errors', builder: (_, __) => const ErrorCenterScreen(), routes: [
                GoRoute(path: ':id', builder: (_, s) => ErrorDetailScreen(id: s.pathParameters['id']!)),
              ]),
            ]),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/links', builder: (_, __) => const LinksScreen(), routes: [
              GoRoute(path: ':id', builder: (_, s) => LinkDetailScreen(id: s.pathParameters['id']!)),
            ]),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/usage', builder: (_, __) => const UsageScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
          ]),
        ],
      ),
    ],
  );
});
```

`AppShell` stacks: **content** (current branch) → **tab bar** → **overlay layer** (`ErrorPresenterHost`, which listens to `activeError` and shows chip, banner, sheet, full-screen or security surface). Because overlays are state-driven, an error is shown correctly even if the user is deep in Settings.

### 2.5 Back behaviour

| Context | Back (system gesture or button) |
|---|---|
| Sub-screen | Pop one level (predictive-back animation on Android 14+) |
| Tab root (not Home) | Go to Home |
| Home | Exit the app (service keeps running; the foreground notification stays) |
| Bottom sheet or dialog | Dismiss (not for Blocking or Security screens) |
| Blocking or Security screen | Disabled; use the on-screen actions (Close and Disconnect are always offered) |
| Onboarding | Previous step; the first step exits the app |
| During connect | Back cancels the attempt (`disconnect()`), after a short “Cancel connecting?” snackbar with Undo 3 s |

---

## 3. Screen inventory

Ids are referenced by the traceability table (section 10). “States” lists the ones that must be designed.

| ID | Screen | Route | Purpose | Key components | States to design |
|---|---|---|---|---|---|
| S-00 | Splash | `/splash` | Boot check | Wordmark, neutral glow | Normal, quick path |
| S-01…12 | Onboarding | `/onboarding/*` | See doc 3, section 4 | NF-02, 10, 11, 41, 42, 43, 44 | Per screen, plus denial paths |
| **S-10** | **Home** | `/home` | Connection state, speed, links at a glance | NF-10 glow card, NF-11 tick ring, NF-60 orb, NF-03 pill, NF-20 tiles, NF-22 link cards (compact), NF-50 banner | 10 tunnel phases × 2 themes; no links; loading |
| S-11 | Session summary | `/home/summary` | After disconnect: what happened | NF-21 cards, NF-33 bars | Empty (no sessions) |
| S-12 | Why this mode? | sheet | Smart-mode explanation | Two-series mini chart, numbers | Bonded better / single better |
| **S-20** | **Links** | `/links` | All connections and their controls | NF-22 link cards, add card, NF-50 | 0, 1, 2, 4 links; blocked; budget reached; unsupported |
| S-21 | Link detail | `/links/:id` | One connection in depth | NF-25 device card, NF-23 key-value, NF-30/32 charts, NF-41/42 controls | Ready, lost, blocked, backup |
| S-22 | Add connection | sheet | Guide to adding USB, Bluetooth, relay | NF-24 rows, guides | USB detected, none |
| **S-30** | **Usage** | `/usage` | Data used per link and day | NF-33 bars, NF-12 budget arcs, NF-20 tiles, NF-35 range pill | Empty, loading, over budget |
| S-31 | Day detail | `/usage/:day` | One day’s breakdown | NF-24 rows, NF-34 sparkline | |
| S-40 | Diagnostics | `/home/diagnostics` | Self-test and reports | NF-11 ring (progress), NF-44 checklist | Idle, running, pass, partial, fail |
| S-41 | Send diagnostics | `/home/diagnostics/send` | Preview redacted bundle, share | Text preview, NF-57 support code | |
| **S-50** | **Settings** | `/settings` | Behaviour and preferences | NF-24 rows, NF-40 switches | Permission missing banner |
| S-51 | Server region | `/settings/region` | Choose region | NF-43 radio cards | Loading, failed, cached |
| S-52 | Failure mode | `/settings/failure-mode` | Keep online vs strict | Two radio cards with consequences | |
| S-53 | Keep running | `/settings/keep-running` | OEM guidance | Steps, brand tabs | Brand detected / generic |
| S-54 | Appearance and language | `/settings/appearance` | Theme, language | Preview chips | |
| S-55 | Privacy and telemetry | `/settings/privacy` | Data handling | NF-40 | |
| S-56 | Device and account | `/settings/device` | Device registration, removal | NF-24, destructive dialog | |
| S-57 | About | `/settings/about` | Version, licences | | |
| S-60 | Error center | `/home/errors` | History of recent problems | NF-24 rows with severity dot | Empty (“No problems”), 1 to many |
| S-61 | Error detail | `/home/errors/:id` | Explanation, code, actions | NF-57, buttons | |
| S-70 | Blocking error | overlay | NET-001, SRV-001 exhausted, SRV-004 | NF-52 | One per code |
| S-71 | Security warning | overlay | SEC-001 | NF-52 security | |
| S-72 | Recovery | `/recovery/:kind` | SYS-001, SYS-002 | NF-52, OEM steps | Killed, crash |

---

## 4. Wireframes of the key screens

Not pixel-exact; they show hierarchy and the glow/sheet layering. Widths represent a 393 dp phone.

### 4.1 Home: bonded

```
┌──────────────────────────────────────────┐
│ NetFuse                      (🔔•)  (⚙)  │  app bar over glow
│ Sun, 29 Nov                              │
│                                          │
│            ╱ ╱ ╱ ╲ ╲ ╲                   │  tick ring (NF-11), mint ticks lit
│          ╱     1 8 6     ╲               │  Doto numeral (NF-04)
│          ╲     Mbps down ╱               │
│            ╲ ╲ ╲ ╱ ╱ ╱                   │
│        [ ● BONDED · 2 LINKS ]            │  pill (NF-03)
│ ░░░░░░░░░░ mint glow ░░░░░░░░░░░░░░░░░░ │  glow (bottom-weighted)
├─ sheet overlaps glow by 24 dp ───────────┤
│ Why: Both links healthy        [Why? ›]  │
│ ┌───────────────┐ ┌───────────────┐      │
│ │ 186 ᴹᵇᵖˢ  ⋮  │ │ 42 ᴹᵇᵖˢ   ⋮  │      │  tiles (NF-20)
│ │ Download      │ │ Upload        │      │
│ └───────────────┘ └───────────────┘      │
│ ┌───────────────┐ ┌───────────────┐      │
│ │ 18 ᵐˢ      ⋮  │ │ 0.4 ᵖᶜᵗ    ⋮  │      │
│ │ Latency       │ │ Packet loss   │      │
│ └───────────────┘ └───────────────┘      │
│ Connections                    View all  │
│ ┌ (wifi) Home Wi-Fi   READY   120↓ 18↑ ┐│  compact link cards
│ ┌ (cell) Jio 5G       BACKUP  66↓ 24↑  ┐│
│   [ Disconnect ]   [ Inspect link health ›]│
│        ╭─ Home  Links  Usage  Settings ─╮│  floating tab bar
└──────────────────────────────────────────┘
```

### 4.2 Home: idle

```
┌──────────────────────────────────────────┐
│ NetFuse                      (🔔)  (⚙)   │
│            ╱ ╱ ╱ ╲ ╲ ╲   (dim ticks)     │
│          ╱    (  ⏻  )     ╲              │  Connect orb (NF-60)
│          ╲   Connect      ╱               │
│        [ ○ OFFLINE ]                     │
│ ░░░░░░░░░ neutral glow ░░░░░░░░░░░░░░░░░ │
├──────────────────────────────────────────┤
│ Ready: Home Wi-Fi + Jio 5G detected      │
│ Last session: 42 min · 1.2 GB · 142 Mbps │
│        ╭─ Home  Links  Usage  Settings ─╮│
└──────────────────────────────────────────┘
```

### 4.3 Links

```
┌──────────────────────────────────────────┐
│ Connections                       (+)    │  title bar
│ ░░░ glow (state colour, shorter) ░░░░░░  │
├──────────────────────────────────────────┤
│ ┌──────────────────────────────────────┐ │
│ │(wifi) Home Wi-Fi 5 GHz  [● READY]  ⋮ │ │
│ │ 120 ↓  18 ↑  14 ms  0.2 %            │ │
│ │ ▓▓▓▓▓▓░░░░ 412 MB today              │ │
│ │ [ Aggregate | Backup | Off ]         │ │
│ └──────────────────────────────────────┘ │
│ ┌──────────────────────────────────────┐ │
│ │(cell) Jio 5G           [● BACKUP]  ⋮ │ │
│ │ 66 ↓  24 ↑  31 ms  0.8 %             │ │
│ │ ▓▓▓▓▓▓▓▓░░ 820 MB of 1 GB            │ │
│ │ [ Aggregate | Backup | Off ]         │ │
│ └──────────────────────────────────────┘ │
│ ┌ - - - - - - - - - - - - - - - - - - ┐  │
│ ╎        + Add a connection           ╎  │  dashed add card
│ └ - - - - - - - - - - - - - - - - - - ┘  │
└──────────────────────────────────────────┘
```

### 4.4 Link detail

```
┌──────────────────────────────────────────┐
│ ‹   Home Wi-Fi 5 GHz              ⋮      │
│ ┌──────────────────────────────────────┐ │
│ │  (device illustration, 160 dp)       │ │  NF-25
│ └──────────────────────────────────────┘ │
│ Connection : Wi-Fi 5 GHz, WPA2           │  NF-23 key-value
│ Signal     : Strong                      │
│ Gateway    : Reachable                   │
│ Status     : [● READY]                   │
│ ┌ Speed (last hour) ───────── Live ⌄ ──┐ │  NF-32 dual chart
│ │ 120 Mbps   ╱╲╱╲___╱╲                 │ │
│ └──────────────────────────────────────┘ │
│ ┌ State history ───────────────────────┐ │  NF-30 stepped chart
│ │ ▁▁▁▇▇▇▇▇▇▁▇▇▇▇▇                      │ │
│ └──────────────────────────────────────┘ │
│ Role: [ Aggregate | Backup | Off ]       │
│ Budget: ───●───────  500 MB / day        │
│ [ Use only if Wi-Fi slower than ___ Mbps ]│
│ [ Test this connection ]                 │
└──────────────────────────────────────────┘
```

### 4.5 Usage

```
┌──────────────────────────────────────────┐
│ Usage                      [ 7 days ⌄ ]  │
│ ░░░ glow (violet, short) ░░░░░░░░░░░░░░  │
│         2 . 4 GB    today (Doto)         │
├──────────────────────────────────────────┤
│ ┌ Last 7 days ─────────────────────────┐ │
│ │ ▇ ▆ ▅ ▇ ▃ ▆ ▇   stacked by link      │ │
│ │ M T W T F S S                        │ │
│ └──────────────────────────────────────┘ │
│ ┌ Wi-Fi ───────┐ ┌ Mobile ──────────┐    │
│ │ 1.9 GB       │ │ 0.5 GB of 1 GB   │    │
│ └──────────────┘ └───────(arc)──────┘    │
└──────────────────────────────────────────┘
```

---

## 5. Component interaction specification

### 5.1 Global gestures

| Gesture | Behaviour |
|---|---|
| Tap | Primary activation; 90 ms press feedback |
| Long-press (400 ms) | Quick menu on link cards and tiles; scrub on charts |
| Swipe left on link card | Reveal **Disable** (Undo toast) |
| Swipe horizontally between tabs | **Not used** (conflicts with chart scrubbing and system back) |
| Pull to refresh | Usage and Diagnostics only. Home and Links are live (no pull) |
| Scroll | Home hero **collapses** (see 5.3) |
| System back | See section 2.5 |

### 5.2 Per-component behaviour (trigger → response)

| Component | Trigger | Immediate response | Result and timing |
|---|---|---|---|
| **Connect orb** (NF-60) | Tap | Orb scales to 0.96, light haptic | Calls `connect()`; ring ticks light in sequence; glow to violet in 400 ms |
| | Tap while connecting | Opens a “Cancel” text action, not a second connect | `disconnect()` on confirm |
| **Disconnect pill** | Tap | Light haptic | Glow fades to neutral (400 ms); summary card appears |
| **Tick ring** (NF-11) | Tap | Toggles centre between Download and Upload (numeral rolls) | State remembered per session |
| | Long-press | Shows peak and average in a tooltip | Releases on lift |
| **State pill** (NF-03) | Tap | Opens “Why this mode?” sheet (S-12) | 240 ms slide-up |
| **Tile** (NF-20) | Tap | Opens the matching chart in a sheet (24 h) | Container transform from the tile |
| | Kebab | Menu: “Show chart”, “Copy value” | |
| **Link card** (NF-22) | Tap | Expands in place (240 ms) | Shows budget and policies; second tap collapses |
| | Tap chevron or name | Opens Link detail (container transform) | |
| | Long-press | Menu: Test connection, Rename, Open settings | |
| | Swipe left | Reveals Disable | Toast with Undo |
| **Segmented control** (NF-41) | Tap segment | Thumb slides 150 ms, light haptic | `setLinkRole()`; if the service rejects, thumb returns and a toast explains |
| **Slider** (NF-42) | Drag | Doto readout updates; haptic tick at detents | Commit on release (`setLinkBudgetMb`); arc preview animates |
| **Switch** (NF-40) | Tap | Thumb slides 150 ms | Applies immediately; setting-specific toast when helpful |
| **Dropdown pill** (NF-35) | Tap | Menu opens below | Selecting changes chart range, 240 ms morph |
| **Dual chart scrubber** (NF-32) | Press and drag | Vertical line with arrow caps, tooltip, live readout top-left | Haptic tick each grid line; release keeps the point for 2 s then resets |
| **Usage bar** (NF-33) | Tap bar | Highlights bar, shows day total | “View day” opens S-31 |
| **Banner** (NF-50) | Tap action | Runs the primary action | Banner collapses when the state clears |
| | Swipe or × | Dismisses | Reappears if the state recurs (max once per 10 min) |
| **Bottom sheet** (NF-51) | Drag down or scrim tap | Dismisses | Not available for Actionable sheets that gate a feature |
| **Toast** (NF-53) | Tap Undo | Reverts the change | Toast closes |
| **Tab bar** (NF-05) | Tap tab | Notch slides 240 ms; content cross-fades with a 12 dp slide | Re-tap scrolls to top |
| **Checklist item** (NF-44) | Auto | States advance as the service reports | Mint tick plays 240 ms |
| **Support code chip** (NF-57) | Tap | Copies to clipboard; toast “Copied” | |
| **Notification** (NF-58) | Tap Disconnect | Service stops without opening the app | Notification updates to “Disconnected” |

### 5.3 Collapsing hero (Home)

| Scroll offset | Hero state |
|---|---|
| 0 to 8 dp | Full hero (ring + numeral + pill) |
| 8 to 160 dp | Ring scales to 40% and moves into a compact bar; glow height compresses to 120 dp |
| > 160 dp | Compact bar (56 dp): small state dot, “186 Mbps”, pill, Disconnect icon; glow fades to a 2 dp coloured line under the bar |
| Back to top | Reverses with the same curve |

The compact bar keeps the state visible while the user reads the link cards (principle: state first).

### 5.4 Live data behaviour

- Numbers update at 2 Hz with a roll animation only when the value changes by at least 1 unit (prevents jitter).
- Charts append a point per second; windowed to the chosen range; down-sampled to ≤ 240 points.
- If a snapshot is older than 3 s, tiles show the **stale** state; older than 10 s, Home shows “Reconnecting to NetFuse service…” and tries to re-attach.
- The UI stops listening when the app is backgrounded (your section 7.2); on return, it requests `currentSnapshot()` and renders before the stream resumes.

### 5.5 Feedback timing rules

| Event | Visual within | Haptic | A11y announcement |
|---|---|---|---|
| Tap | 90 ms | Light impact for Connect, Disconnect, role change | Control state |
| Service reply | 500 ms | None | Polite: “Mobile data set to backup” |
| Bonded | 400 ms | Success | Polite: “Bonded, two connections” |
| Link lost | 400 ms | Warning | Polite: “Mobile data lost, still online on Wi-Fi” |
| Blocking error | 240 ms | Error | **Assertive:** title and primary action |
| Security | 240 ms | Error (long) | **Assertive** |

---

## 6. State matrix

What the Home screen (S-10) shows for each `TunnelPhase` from your Pigeon enum.

| Phase | Glow (README 7.2) | Pill | Ring and numeral | Primary control | Links area | Overlay or banner |
|---|---|---|---|---|---|---|
| `idle` | Neutral | OFFLINE | Dim ticks, orb in centre | **Connect** | “Ready” summary card | None (info banner if only one link is detected: NET-002) |
| `preparing` | Violet shimmer | CONNECTING | Ticks light sequentially | Cancel (text) | Skeleton cards | If the VPN permission is missing: VPN-001 sheet |
| `discoveringLinks` | Violet shimmer | FINDING LINKS | “2 found” caption | Cancel | Cards slide in as found | NET-001 full screen if none after timeout |
| `handshaking` | Violet shimmer | SECURING | Ring pulses | Cancel | Cards in `probing` | SRV-001 banner if slow (> 8 s shows step) |
| `bonded` | Mint (breathing) | BONDED · N LINKS | Live Mbps | Disconnect | Live cards | PERF-001 info if Smart mode switched |
| `degraded` | Amber (3 s pulse) | DEGRADED · 1 OF 2 | Lower Mbps | Disconnect | Faulty card greyed or amber | Warning banner (link lost / blocked) |
| `singlePath` | Sky | ONE LINK | Live Mbps | Disconnect | One live card plus tip chip | NET-002 tip “Add another connection” |
| `reconnecting` | Amber (1.6 s pulse) | RECONNECTING | Ring paused, numeral dashes | Cancel | Cards `probing` | SRV-001 banner; Blocking screen if exhausted |
| `failed` | Coral (static) | FAILED | Empty ring, orb returns | **Retry** | Last-known cards greyed | Blocking or Security screen by code |
| `disconnecting` | Neutral (fade out) | DISCONNECTING | Ticks drain | None | Cards collapse | Session summary on idle |

The same matrix drives the **glow header on Links, Usage and Settings** (shorter hero, same colour) so the user sees the state everywhere.

---

## 7. Transitions and motion choreography

| Transition | Pattern | Duration and curve | Details |
|---|---|---|---|
| Tab to tab | Fade through with 12 dp vertical offset | 240 ms standard | The glow colour persists across tabs |
| Push (list → detail) | **Container transform** from the tapped card | 400 ms emphasis | Glow card slides under the new hero |
| Pop | Reverse container transform, or predictive back | 300 ms | |
| Bottom sheet | Slide up from bottom, scrim fades to 60% | 400 ms emphasis | Drag handle |
| Full-screen error | Cross-fade plus 16 dp rise; glow cross-fades to coral | 400 ms | Other content dimmed to 20% |
| Connect | Orb dissolves into ticks; numeral rolls | 600 ms ring | See F1 in doc 3 |
| Link card enter | Slide from right + fade | 400 ms, staggered 60 ms | |
| Link card exit | Fade to grey (300 ms), collapse height (240 ms) | | |
| Theme change | Cross-fade | 300 ms | No layout jump |
| Reduce motion | All of the above become 150 ms cross-fades | | |

**Choreography rule:** at most **two** simultaneous animated regions at once (for example glow plus ring); everything else waits 60 ms (prevents jank on mid-range phones).

---

## 8. Adaptive layout

| Width | Layout |
|---|---|
| 360 dp | Same as 393; tile height 84 dp; hero ring 200 dp; font clamp unchanged |
| 393 to 599 dp | Reference layout |
| 600 to 839 dp (foldable inner, small tablet) | Content max width 560 dp centred; ring 260 dp; tab bar becomes a **navigation rail** at the left, 80 dp |
| ≥ 840 dp (tablet) | Two panes: Home (left, 380 dp) + Links or Usage (right); tile grid 3 columns |
| Landscape phone | Hero moves left (ring 200 dp), content right, tab bar becomes a rail |
| Text scale 2.0 | Tiles switch to a single column; chips wrap; tab labels hidden except the active one |

---

## 9. Prototype build plan

Two prototypes are recommended: a **Figma click-through** for design review and user testing, and a **Flutter prototype with a fake service** that doubles as your UI development harness.

### 9.1 Figma file structure

| Page | Contents |
|---|---|
| 00 Cover | Name, version, status, links to the four documents |
| 01 Foundations | Colour styles and variables (Obsidian, Frost), type styles (Geist, Geist Mono, Doto), radius, spacing, effects (glow, glass edge, grain), icons |
| 02 Components | One frame per `NF-xx` with **variants** (properties below) |
| 03 Screens | Dark and light for every S-ID in section 3 |
| 04 Flows | Onboarding, connect, failover, error gallery (one frame per code), recovery |
| 05 Prototype | Wired frames per scenario (9.4) |
| 06 Handoff | Redlines, tokens table, asset export list, dev notes |

**Variables:** colour variables with two modes (Obsidian / Frost); number variables for spacing and radius; string variables for the live values (speed, latency); boolean variables (`isConnected`, `showBanner`); an enum-style variable `phase` with the 10 `TunnelPhase` values.

### 9.2 Component variants (naming)

| Component | Variant properties |
|---|---|
| `NfGlowCard` | `kind` = bonded / degraded / singlePath / connecting / reconnecting / failed / security / idle; `theme` = dark / light; `height` = hero / metric / short |
| `NfPill` | `tone` = bonded / degraded / failed / info / connecting / neutral; `size` = s / m; `dot` = on / off |
| `NfLinkCard` | `transport` = wifi / cellular / ethernet / bluetooth; `state` = ready / probing / blocked / lost / budgetReached / unsupported; `role` = aggregate / backup / disabled; `expanded` = true / false |
| `NfStatTile` | `variant` = plain / delta / spark; `state` = default / pressed / loading / stale |
| `NfTabBar` | `active` = home / links / usage / settings; `badge` (boolean per tab) |
| `NfButton` | `kind`, `size`, `state` (default / pressed / loading / disabled), `icon` |
| `NfTickRing` | `variant` = radial / arc / dual; `value` (0 to 100, number variable) |
| `NfBanner` | `severity` = info / warning / actionable |

Use **Auto layout** everywhere, constraints for responsive resize, and **component properties** for text and slots so that screens are assembled, not drawn.

### 9.3 Prototype interaction wiring (Figma)

| Interaction | Trigger | Action | Animation |
|---|---|---|---|
| Tab bar | On tap | Change to variant `active=X` and Navigate to the tab frame | Smart animate, 240 ms, ease-out |
| Connect orb | On tap | Set variable `phase = preparing`, then **After delay** 1200 ms → `discoveringLinks` → 1200 ms → `handshaking` → 1400 ms → `bonded` | Smart animate (glow fill colour via variable mode), 400 ms |
| Disconnect | On tap | Set `phase = disconnecting`, after 400 ms `idle` | Smart animate |
| Link card | On tap | Change to `expanded=true` | Smart animate, 240 ms |
| Role segmented control | On tap | Change to selected segment variant | Smart animate, 150 ms |
| Slider | On drag | Variable-bound (use a stepped component set with 11 positions for the prototype) | Instant |
| Chart scrubber | While pressing | Open overlay with tooltip variant | Instant |
| Banner action | On tap | Change banner to dismissed | Move out, 240 ms |
| Sheet | On tap | **Open overlay** from bottom | Move in, 400 ms, ease-out |
| Error gallery | On tap on code chip | Navigate to that error frame | Dissolve, 240 ms |
| Back | On tap | Navigate back | Smart animate |

**Glow in Figma:** build it as a frame with a linear gradient (stops from README 7.2), a blurred ellipse (layer blur 80) at the bottom, and a 3% noise fill; expose the colour as a variable so a **single variable change** re-colours the glow across the prototype. Use variable **modes** (`Glow/Bonded`, `Glow/Degraded`, …) to switch.

### 9.4 Prototype scenarios

Each scenario is a start frame, a script and a success check, aligned with the usability tasks in doc 3.

| ID | Scenario | Script (what the tester does) | What the prototype shows | Check |
|---|---|---|---|---|
| P1 | **First run to first connection** | Splash → OB-01 … OB-11 | All permission priming screens, discovery, cost defaults, self-test, first bonded moment | Tester can explain what NetFuse does and what data it uses |
| P2 | **Daily connect and disconnect** | Home idle → Connect → read speed → Disconnect | F1, F2, session summary | Time to connect < 5 s; reads state from the glow |
| P3 | **Wi-Fi drops mid-use** | A “Simulate Wi-Fi loss” hidden button (tap top-left corner 3×) | F5 failover: amber glow, banner, recovery | Tester says “still online on mobile data” |
| P4 | **Smart mode switch** | “Simulate slow bonding” hidden button | PERF-001 banner, “Why?” sheet, Force bonding | Tester understands why |
| P5 | **Budget reached** | Drag slider to 1 GB; hidden “Use data” button | Arc fills amber, card “Budget reached”, notification | Tester finds Raise budget |
| P6 | **Error gallery** | From Settings > About, tap version 5× (debug) | Every code in doc 3, section 6, in dark and light | Copy review and visual QA |
| P7 | **Recovery** | Launch with “killed” flag | SYS-001 recovery with brand steps | Tester opens battery settings mock |

### 9.5 Flutter prototype with a fake service

Your plan says to build the polished UI around real data last. A **scripted fake** of the bridge lets you build and test every screen now, and later you swap in the real Kotlin-backed implementation behind the same interface.

```dart
// app/lib/data/bridge/fake_bond_host_api.dart (sketch)
class FakeBondHostApi implements BondHostApi {
  final _ctrl = StreamController<TunnelSnapshot>.broadcast();
  Timer? _timer;
  TunnelSnapshot _last = _idle;

  @override
  Future<void> connect(String serverId) async {
    await _play([
      (0,    _snap(TunnelPhase.preparing)),
      (1200, _snap(TunnelPhase.discoveringLinks, links: [_wifi(ready: false)])),
      (2400, _snap(TunnelPhase.handshaking,      links: [_wifi(), _cell(state: 'probing')])),
      (3800, _snap(TunnelPhase.bonded,           links: [_wifi(), _cell()], down: 186, up: 42, strategy: 'bonded')),
    ]);
  }

  /// Debug menu scenarios (P3, P4, P5, P6)
  Future<void> simulateWifiLoss() => _play([
    (0,    _snap(TunnelPhase.degraded, links: [_wifi(state: 'lost'), _cell()], down: 64, up: 20)),
    (6000, _snap(TunnelPhase.bonded,   links: [_wifi(), _cell()], down: 180, up: 40)),
  ]);

  Stream<TunnelSnapshot> get snapshots => _ctrl.stream;
  // _play schedules each (delayMs, snapshot) and pushes through _ctrl; emits small random jitter every 500 ms
}
```

- Wire it with a Riverpod override: `bondHostApiProvider.overrideWithValue(FakeBondHostApi())` for the `prototype` flavour.
- Add a **debug drawer** (shake or 5 taps on the version) with buttons for each scenario P2 to P7, a theme toggle, a text-scale slider and a “reduce motion” toggle.
- Use the same fake in **golden and widget tests** so every state in section 6 has a snapshot.

### 9.6 Test and review checklist for the prototype

| Area | Check |
|---|---|
| Heuristics | Visibility of status (glow + pill), match with real world (plain words), user control (Undo, Cancel), error prevention (budget defaults), recognition over recall (labels everywhere) |
| Visual QA | Matches tokens; glow banding absent on OLED; numerals tabular; no layout shift when values change length |
| Accessibility | TalkBack walk-through of P1, P2, P3; text scale 2.0; contrast audit; colour-blind simulation (protanopia, deuteranopia) on all state pills and link colours |
| Performance | 60 fps on a mid-range device during scrub and connect; cold start to first frame under 1.2 s |
| Content | Every error screen answers what / why / what now (your section 12.1) |
| Usability | 5-user test with the doc 3 task list |

---

## 10. Traceability and handoff

### 10.1 Requirements to screens

| Your requirement | Screens and components |
|---|---|
| **F1** Discover links | OB-07; S-20 Links; NF-22 |
| **F2** Keep cellular and Wi-Fi alive | No UI; surfaced as link states (NF-22 `probing`, `lost`) and in OB-07 capability message |
| **F3** Capture traffic via VPN | OB-05; S-10 state; NF-58 notification |
| **F4** Per-link controls | S-20, S-21; NF-41, NF-42, NF-40; onboarding OB-08 |
| **F5** Live dashboard | S-10; NF-11, NF-20, NF-22; S-21 charts NF-30, NF-32 |
| **F6** Automatic degradation | S-10 state matrix (section 6); PERF-001 flow F4 |
| **F7** Account, registration, server selection | OB-09; S-51; S-56 |
| **F8** Friendly errors and recovery | S-60, S-61, S-70, S-71, S-72; doc 3 section 6 |
| **F9** Diagnostics export | S-40, S-41; F7 flow |
| **F10** Foreground notification with Disconnect | NF-58; F11 flow |
| **G3** Cost control | OB-08; NF-12 arcs; S-30 Usage; budget flows F3, F9 |
| **G4** Friendly failure | Error catalogue (doc 3, section 6) |
| **G5** Transparency | S-10 tiles, S-21 metrics, S-12 “Why this mode?” |

### 10.2 Handoff package

| Deliverable | Format | Owner |
|---|---|---|
| Tokens (colour, type, spacing, radius, motion) | Tokens Studio JSON → generated `nf_colors.dart`, `nf_spacing.dart`, `nf_motion.dart` | Design → Dev |
| Components with variants | Figma library + `core/widgets` mapping (`NF-xx` ↔ widget) | Design |
| Icons and link glyphs | SVG (24 dp grid, 1.75 stroke), exported by name | Design |
| Illustrations (error screens) | SVG, mono-line, one accent | Design |
| Copy | `intl` ARB files, English first; Hindi and Telugu keys reserved | Design + Dev |
| Motion spec | Section 7 tables | Design |
| Redlines | Figma Dev Mode, only for new patterns | Design |
| Golden tests | One per component state and screen state | Dev |

### 10.3 Definition of Done for each screen

- Designed in dark and light for every state in section 3.
- Wired in the prototype (P1 to P7 where relevant).
- TalkBack labels and focus order written.
- Copy approved against the “what / why / what now” rule.
- Golden test and widget test written (using the fake service).
- No raw error text; code appears only in Details.
