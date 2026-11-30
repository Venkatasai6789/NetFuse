# NetFuse User Flows and Onboarding

> **Document 3 of 4.** Visual tokens are in [`README.md`](README.md), components (`NF-xx`) in [`02-design-system.md`](02-design-system.md), navigation and interaction rules in [`04-ia-navigation-and-prototype.md`](04-ia-navigation-and-prototype.md).
> Version 1.0 · 29 Nov 2026

## Contents

1. [Users and scenarios](#1-users-and-scenarios)
2. [Flow principles](#2-flow-principles)
3. [Flow map](#3-flow-map)
4. [Onboarding, screen by screen](#4-onboarding-screen-by-screen)
5. [Core task flows](#5-core-task-flows)
6. [Failure and recovery flows (every code in section 12.7)](#6-failure-and-recovery-flows)
7. [Lifecycle edge cases](#7-lifecycle-edge-cases)
8. [Flow metrics](#8-flow-metrics)
9. [Decisions needed](#9-decisions-needed)

---

## 1. Users and scenarios

Your plan leaves the audience open (open question 2), so the flows are written for three users that cover personal use up to a small public beta.

| Persona | Context | Goal | Biggest worry | Design response |
|---|---|---|---|---|
| **Commuter student** (primary) | Phone on campus Wi-Fi plus a daily-capped mobile plan; frequent drops while moving | Stable video calls and downloads without burning the daily cap | Running out of mobile data | Cost-safe defaults, budget ring, “Backup only” for cellular |
| **Remote worker with two links** | Home broadband plus 5G backup, or two ISPs via a second device | No call drops when one line fails | Not knowing whether failover worked | Visible failover moment, link history chart, notifications |
| **Tinkerer / power user** | Adds USB Ethernet, Bluetooth, a relay phone; reads metrics | Squeeze maximum throughput; verify claims | Black-box behaviour | Per-link metrics, Smart-mode reasons, diagnostics export |

**Context constraints that shape the flows (from your plan):** Android only; only one data SIM can be active at once on a Dual-Standby phone; aggressive OEM background management (vivo, iQOO and others); carriers and Wi-Fi that sometimes block UDP; captive portals; users who may be offline or on one link only.

**Key scenarios**
1. First launch, Wi-Fi plus mobile data available, wants to try it.
2. Daily use: tap Connect, glance at speed, close the app.
3. Wi-Fi drops mid video call; the call must survive.
4. Data cap for the day is reached.
5. The OS kills the service overnight.
6. A user plugs in a USB Ethernet adapter.
7. Something goes wrong and the user must understand it in one screen.

---

## 2. Flow principles

1. **Ask late, explain first.** Each permission has a screen that says why before the system dialog (your section 7.1).
2. **Defaults protect the wallet.** Cellular starts as Backup only; roaming off; a budget suggested.
3. **Value before work.** Onboarding ends with a *real* first connection, not a tour.
4. **Skip, don’t trap.** Everything except the VPN permission can be skipped and resumed from Settings.
5. **Recover silently, tell honestly.** Auto-recovery first; if the user must act, say what, why and how (your section 12.1).
6. **The service is the truth.** UI state always comes from the Kotlin service snapshot, so every flow survives the UI being killed.
7. **Short.** Onboarding target: **under 90 seconds** of user time, excluding system dialogs.

---

## 3. Flow map

### 3.1 App entry

```mermaid
flowchart TD
  A["Launch app"] --> B["Splash: read desired state and crash marker"]
  B --> C{"Crash marker present?"}
  C -- yes --> R["Recovery screen: Recovered from a problem (SYS-002)"]
  R --> D
  C -- no --> D{"Onboarding complete?"}
  D -- no --> E["Onboarding (section 4)"]
  D -- yes --> F{"Desired state = connected AND service absent?"}
  F -- yes --> G["Recovery screen (SYS-001) with brand-specific steps"]
  F -- no --> H["Home tab: attach to service and render snapshot"]
  G --> H
  E --> H
```

### 3.2 Primary journey

```mermaid
flowchart LR
  O["Onboarding"] --> H["Home"]
  H -->|"Connect"| C["Connecting"]
  C --> B["Bonded"]
  B -->|"link lost"| DG["Degraded / One link"]
  DG -->|"recovered"| B
  B -->|"Smart mode"| S["Best single link"]
  B -->|"Disconnect"| H
  H --> L["Links"]
  H --> U["Usage"]
  H --> DI["Diagnostics"]
  H --> ST["Settings"]
  B -->|"error"| ER["Error surface by severity"]
  ER --> H
```

---

## 4. Onboarding, screen by screen

**Overview**

```mermaid
flowchart TD
  OB0["OB-00 Splash"] --> OB1["OB-01 Welcome"]
  OB1 --> OB2["OB-02 How it works (3 cards)"]
  OB2 --> OB3["OB-03 Privacy and what the server sees"]
  OB3 --> OB4["OB-04 Notifications"]
  OB4 --> OB5["OB-05 VPN permission"]
  OB5 -->|"denied"| V1["VPN-001 sheet: try again or explore with sample data"]
  V1 --> OB5
  OB5 -->|"granted"| OB6["OB-06 Keep NetFuse running (optional)"]
  OB6 --> OB7["OB-07 Find your connections"]
  OB7 -->|"only one link"| N2["NET-002 info: add another connection"]
  N2 --> OB8
  OB7 --> OB8["OB-08 Protect your data"]
  OB8 --> OB9["OB-09 Choose a server"]
  OB9 --> OB10["OB-10 Quick self-test"]
  OB10 --> OB11["OB-11 First connection"]
  OB11 --> OB12["OB-12 Home with coach marks"]
```

**Shared onboarding chrome:** no tab bar; a **dot-matrix step indicator** at the top (“03 / 10” in Doto, small); back circle (`NF-01`) on every screen except OB-01; a ghost “Skip” where skipping is allowed; primary button L (`NF-02`) pinned at the bottom with the safe-area inset. The glow header (`NF-10`) is present on every screen and shifts colour as the user progresses (neutral → violet → mint). Progress is persisted so the user resumes at the same step after process death.

### OB-00 Splash

| | |
|---|---|
| Goal | Decide where to go; never show a blank screen |
| Visual | Neutral glow, NetFuse wordmark, a two-line “fuse” animation (two thin lines merge into one), 1.2 s maximum |
| Logic | Read `desiredConnected`, crash marker, onboarding step; attach to service if running |
| Edge | If the native service reports a state, skip the animation and go straight to Home |

### OB-01 Welcome

| | |
|---|---|
| Goal | One sentence of value, one action |
| Hero | Glow card (violet shimmer idle), Doto numerals counting up “0 → 186” with two thin lines merging beneath |
| Headline | **Two connections. One steadier internet.** |
| Body | NetFuse combines your Wi-Fi and mobile data so a drop in one doesn’t drop your call. |
| Primary | **Get started** |
| Secondary | Ghost: “Already set up? Restore” (only if a device registration is found on the server; hidden otherwise) |
| Notes | Avoid promising “2× speed”; see OB-02 |

### OB-02 How it works (3 swipeable cards)

Honest expectations are a feature (your section 2). Each card has a small animation and one sentence.

| Card | Headline | Body | Animation |
|---|---|---|---|
| 1 | **Use every connection at once** | Wi-Fi, mobile data, even a USB cable, working together. | Three lines merge into one thick line |
| 2 | **Stay online when one drops** | If one connection fails, the others carry on, usually in under two seconds. | One line breaks, traffic reroutes |
| 3 | **Faster when it can be, never slower** | Many downloads at once get the biggest boost. A single download may gain little. Smart mode picks the best way automatically and tells you why. | A gauge settles on “Best option” |

Controls: dot pager (dot-matrix), **Next** primary, “Skip intro” ghost (jumps to OB-03).

### OB-03 Privacy and what the server sees

| | |
|---|---|
| Goal | Informed consent; trust |
| Headline | **How your data travels** |
| Body (draft) | NetFuse sends your traffic, encrypted, to a NetFuse server, which passes it to the internet. That means the server can see which sites your phone connects to. We don’t keep logs of what you browse. We keep only usage totals for your data allowance. |
| Detail rows | Encrypted on every connection · No browsing logs · Totals kept for quota only · You can disconnect anytime |
| Toggle | “Share anonymous diagnostics to improve NetFuse”, **off by default** (telemetry is opt-in; your section 13) |
| Primary | **I understand** |
| Link | Read privacy policy |
| **Copy review needed** | The sample string in your plan (“We never read your content”) is stronger than your own privacy design, because the exit server sees decrypted traffic. The draft above states the limit plainly. Have it reviewed before any public release (your section 14). |

### OB-04 Notifications

| | |
|---|---|
| Goal | Get notification permission (Android 13+) so the foreground service and drop alerts work |
| Hero | Neutral glow; mock notification card “NetFuse · Bonded · Wi-Fi + Mobile · 186 Mbps” with a Disconnect action |
| Headline | **Know what’s happening** |
| Body | NetFuse shows a small notification while it runs, so you can see the connection and disconnect with one tap. |
| Primary | **Allow notifications** → system dialog |
| Secondary | Ghost “Not now” |
| If denied | Continue. Home shows a dismissible info banner “Notifications are off. You won’t see alerts if the connection drops.” with **Turn on** |
| Bridge | none (Flutter plugin permission request) |
| Edge | On Android versions without the runtime permission, auto-skip this screen |

### OB-05 VPN permission (blocking)

| | |
|---|---|
| Goal | Obtain the Android VPN consent |
| Headline | **One permission needed** |
| Body (draft) | Android asks for your OK before an app can route traffic through a tunnel. NetFuse uses it only to combine your connections. |
| Visual | Illustration of the Android key icon dialog, with the “OK” highlighted; violet glow |
| Primary | **Continue** → `requestVpnPermission()` → system dialog |
| Granted | Event arrives from the service; advance with a mint tick animation |
| Denied | **VPN-001 sheet** (see section 6): “Without this, NetFuse can’t combine connections.” Primary **Try again**, secondary **Explore with sample data** (read-only demo using simulated snapshots, clearly labelled) |
| Edge | If another VPN is already active, show a note: “Android allows one VPN at a time. Starting NetFuse will switch your other VPN off.” (see VPN-002) |
| Bridge | `isVpnPermissionGranted()`, `requestVpnPermission()` |

### OB-06 Keep NetFuse running (optional)

| | |
|---|---|
| Goal | Reduce OEM background kills (R4) |
| Headline | **Keep NetFuse running** |
| Body | Some phones close background apps to save battery. Allowing NetFuse to run in the background keeps your connection steady. |
| Content | Brand detection (vivo/iQOO, Xiaomi, Samsung, OnePlus, Oppo/Realme, others) with **3 to 4 numbered steps and screenshots** for that brand; a generic fallback |
| Primary | **Open battery settings** (deep link where the OEM allows) |
| Secondary | Ghost “Skip for now” (also reachable later in Settings > Keep NetFuse running) |
| Verify | On return, check the battery-optimisation exemption flag; checklist item turns mint or stays amber |

### OB-07 Find your connections

| | |
|---|---|
| Goal | Show what NetFuse can use; set expectations about hardware limits |
| Hero | Glow shifts violet; four **checklist rows** (`NF-44`) animate in order |
| Rows | **Wi-Fi** (name, band) · **Mobile data** (carrier, 4G/5G) · **USB Ethernet** (“Optional. Plug in an adapter to add it”) · **Bluetooth** (“Experimental. Low speed. Used as backup”) |
| Status | Each row: searching (spinner) → found (mint tick) / not available (grey “Not detected”) / needs attention (amber, for example captive portal “Sign in to this Wi-Fi”) |
| Smart copy | **Two or more found:** “Great, you can combine 2 connections.” **Only one:** NET-002 info card “Add another connection to start bonding” with “Show me how” (Wi-Fi on + mobile data on). |
| Primary | **Continue** (enabled with at least one link) |
| Notes | The test of simultaneous Wi-Fi plus cellular (your Phase 0, R1) happens silently here; if the device can’t hold both, show: “Your phone can’t keep both on at the same time. NetFuse will use the best one and switch automatically.” |

### OB-08 Protect your data

| | |
|---|---|
| Goal | Set cost controls before any traffic flows (R10) |
| Headline | **You’re in control of mobile data** |
| Controls | **Segmented control** (`NF-41`): Mobile data role → *Backup only* (**default**) · Aggregate · Off. **Slider** (`NF-42`) daily budget (default 1 GB, detents every 100 MB, “No limit”). **Switch** “Don’t use mobile data while roaming” (**on**). **Switch** “Use mobile data only when Wi-Fi is slower than ___ Mbps” (off; opens a small stepper when on). |
| Live preview | Segmented arc (`NF-12`) showing “0 of 1 GB” so the user sees what the budget means |
| Primary | **Save and continue** |
| Secondary | Ghost “Use recommended” (applies defaults, one tap) |
| Edge | Skip is allowed; defaults apply |

### OB-09 Choose a server

| | |
|---|---|
| Goal | Pick a region; show it was chosen sensibly |
| Layout | Radio cards (`NF-43`) with live ping: “Chennai · 18 ms · Low load”, “Mumbai · 24 ms”, “Singapore · 61 ms” |
| Default | **Automatic** (lowest RTT and load; the client measures RTT itself, your `GET /v1/servers`) preselected |
| Primary | **Continue** |
| Edge | If the directory call fails: SRV-001 banner “Couldn’t load servers. Using the last known one.”, continue with cached or a built-in default |
| Bridge | HTTPS `GET /v1/servers`, device registration `POST /v1/devices` happens silently here |

### OB-10 Quick self-test

| | |
|---|---|
| Goal | Prove it works before the first connect; surface problems early |
| Layout | Checklist with live rows: *Each link reaches the internet* · *Server reachable* · *Encrypted handshake works* · *DNS and IPv6 safe* · *Best packet size found* |
| Visual | Tick ring (`NF-11`) fills as steps complete; centre shows “4 of 5” |
| Results | All pass: mint “Ready”. Partial: amber chip on the failing row with a plain-language fix (for example “UDP is blocked on this Wi-Fi. NetFuse will use compatibility mode.”). Hard failure: map to the code in section 6 and offer **Retry** / **Skip test** |
| Primary | **Connect now** (enabled even if amber, disabled on hard failure) |
| Bridge | Diagnostics self-test (your section 15) |
| Duration | Target under 8 s; progress text after 8 s |

### OB-11 First connection

| | |
|---|---|
| Goal | The payoff moment |
| Hero | Large **Connect orb** (`NF-60`) in the tick ring, idle glow |
| Sequence | Tap orb → VPN service starts → states preparing, discovering, handshaking (violet shimmer; caption “Finding links… 2 found”) → **bonded** (haptic success; ring sweeps; glow cross-fades violet → mint over 400 ms; pill “BONDED · 2 LINKS”; Doto numeral counts up to the live Mbps) |
| Copy | “You’re bonded.” / “Wi-Fi and mobile data are working together.” |
| Primary | **Go to Home** |
| If one link | “Connected on one link. Add another to start bonding.” (state `singlePath`, sky glow) |
| If it fails | Section 6 error surface; **Retry** returns to this screen |
| Bridge | `connect(serverId)`, snapshot stream |

### OB-12 Home with coach marks

Three one-time coach marks (spotlight with a dimmed scrim), each dismissible by tap:

1. **The ring:** “Your combined speed, live.”
2. **Link cards:** “Each connection, with its own controls.”
3. **The state pill:** “Tap for why NetFuse chose this mode.” (Smart mode explanation)

Then the onboarding flag is stored (`DataStore`) and the tab bar appears.

### Onboarding rules

| Rule | Detail |
|---|---|
| Resume | Persist the current step; reopening continues there |
| Back | Allowed everywhere; granted permissions aren’t revoked by going back |
| Skippable | OB-02, OB-04, OB-06, OB-08 (defaults apply), OB-10 (with a warning) |
| Not skippable | OB-03 (consent), OB-05 (VPN permission), OB-07 (needs at least one link to continue) |
| Languages | English first; keys ready for Hindi and Telugu (copy lengths budgeted at +30%) |
| Accessibility | Every screen: single focus order, button label states the outcome, progress announced (“Step 3 of 10”) |
| Analytics | None before OB-03 consent; telemetry stays off unless the user opts in |
| Time budget | OB-01 to OB-09 combined under 60 s; OB-10 plus OB-11 under 30 s on a good network |

---

## 5. Core task flows

Each flow lists the UI at every step. “Glow” is the header colour (README 7.2).

### F1 Connect (returning user)

```mermaid
sequenceDiagram
  actor U as User
  participant UI as Home screen
  participant S as Kotlin service
  U->>UI: Tap Connect orb
  UI->>S: connect(serverId)
  S-->>UI: phase = preparing (violet glow, haptic light)
  S-->>UI: phase = discoveringLinks ("Finding links... 2 found")
  S-->>UI: phase = handshaking
  S-->>UI: phase = bonded (mint glow, ring sweeps, haptic success)
  Note over UI: After 8 s without bonded, caption shows the current step
  S-->>UI: Error event? present by severity (section 6)
```

| Step | Screen state | Glow | Pill |
|---|---|---|---|
| Idle | Orb, last session summary under the ring | Neutral | “OFFLINE” |
| Tap | Orb collapses into the ring; ticks light one by one | Violet | “CONNECTING” |
| Bonded | Mbps numeral rolls up; link cards slide in | Mint | “BONDED · 2 LINKS” |
| Single | Same, one card live, tip chip “Add another link” | Sky | “ONE LINK” |

**First connect after install or update:** the system VPN dialog appears once; flow continues automatically on grant.

### F2 Disconnect

1. User taps the **Disconnect** pill under the hero, or the notification action.
2. Service stops cleanly (`disconnecting`): glow fades to neutral in 400 ms, ticks drain.
3. Home shows the **session summary** card (duration, data per link, average speed) with Share/Close.
4. No confirmation dialog (reversible); Undo isn’t needed because reconnecting is one tap.

### F3 Manage a link

```mermaid
flowchart TD
  A["Links tab"] --> B["Tap a link card to expand"]
  B --> C{"Change what?"}
  C -- "Role" --> D["Segmented control: Aggregate, Backup, Off (applies instantly)"]
  C -- "Budget" --> E["Slider with detents; arc updates live"]
  C -- "Policy" --> F["Use only if Wi-Fi slower than X, avoid roaming"]
  C -- "Details" --> G["Link detail screen (key-value list, history chart)"]
  D --> H["Toast with Undo (5 s)"]
  E --> H
  F --> H
```

- Changes call `setLinkRole` / `setLinkBudgetMb`; the card reflects the service’s reply, not the optimistic value, within 500 ms.
- Setting a cellular link to *Aggregate* for the first time shows a one-time sheet: “This can use your mobile data quickly. Set a daily budget?” with **Set budget** / **Continue without**.

### F4 Smart mode switches to the best single link (PERF-001)

1. Service decides bonding isn’t clearly better (your section 10.5).
2. Glow goes **sky**, pill “BEST LINK ONLY”; info banner: “Using your fastest link only, because bonding was slower right now.” with **Why?** and **Force bonding**.
3. **Why?** opens a sheet with a two-line mini chart (bonded vs best single, last 60 s) and the numbers.
4. **Force bonding** (advanced) is a confirm dialog: “This may be slower or less steady. Smart mode will stay off for 10 minutes.” Re-tests every 30 to 60 s.

### F5 A link drops during use (failover moment)

| Time | What the user sees |
|---|---|
| 0 s | Link card turns grey, state “Disconnected”; glow cross-fades mint → amber; haptic warning |
| < 2 s | Warning banner: “Mobile data lost. You’re still online on Wi-Fi.” Speed numeral dips then settles |
| Recovery | Card returns to `probing`, then `ready`; glow returns to mint; banner auto-dismisses with “Back to 2 links” toast |
| Last link lost | Pill “RECONNECTING” (amber, fast pulse); after backoff and region switch fails, **Blocking** screen (SRV-001 / NET-001) |

Background version: if the app is closed, a notification “Mobile data lost. Still online on Wi-Fi.” with **Open**.

### F6 Add a connection (USB Ethernet, Bluetooth, relay phone)

1. Links tab: **+ Add connection** (dashed card).
2. Bottom sheet with three options and a short explanation each:
   - **USB Ethernet:** “Plug in an adapter.” (live detection; shows supported-adapter help.)
   - **Bluetooth:** “Experimental. Slow. Used as backup.”
   - **Another phone:** “Use a second phone’s data via USB tethering or Wi-Fi hotspot.” (links to a short guide)
3. When a device appears (`TRANSPORT_ETHERNET`, etc.), the card slides in with a one-time tip. If the adapter isn’t recognised, USB-001 toast with **Show supported adapters**.
4. Default role: Ethernet *Aggregate*, Bluetooth *Backup only*, relay phone *Aggregate* with a budget prompt.

### F7 Diagnostics and Send diagnostics

```mermaid
flowchart LR
  A["Home: Inspect link health"] --> B["Diagnostics screen"]
  B --> C["Run self-test"]
  C --> D["Results: per-link, server, MTU, DNS, IPv6"]
  D --> E{"Problem?"}
  E -- no --> F["All good (mint)"]
  E -- yes --> G["Plain-language fix and Retry"]
  D --> H["Send diagnostics"]
  H --> I["Preview exactly what will be shared (redacted)"]
  I --> J["Confirm: share via Android share sheet; support code shown with Copy"]
```

### F8 Change server region

Settings > Server region, or the “Change region” action on SRV-001. Radio cards with live ping; selecting while connected shows “Switching region will reconnect you briefly.” with **Switch** / **Cancel**. During the switch: reconnecting glow (amber) for typically under 3 s, then bonded.

### F9 Review usage and budgets

1. Usage tab: stacked daily bars per link (7 days) and a tile row (Today, This month).
2. Tap a bar for that day; tap a link legend chip to filter.
3. **Budget alerts:** at 80%, an info notification and an amber arc; at 100%, the link is demoted or disabled per its policy; the card shows “Budget reached” with **Raise budget** / **Keep off today**.

### F10 Settings flows

| Setting | Flow |
|---|---|
| **Failure mode** | Two radio cards: *Keep me online* (default; tunnel drops to direct with a visible banner) and *Strict privacy* (traffic is blocked until reconnected). Picking Strict shows a one-line consequence. |
| **Theme** | System / Dark / Light (preview chips) |
| **Language** | English, Hindi, Telugu (when released); restarts the UI with a cross-fade |
| **Telemetry** | Opt-in toggle with “What is shared” link |
| **Keep NetFuse running** | Reopens OB-06 content |
| **Device and account** | Device name, registered devices, **Remove this device** (destructive dialog) |
| **About** | Version, licences, privacy, support code lookup |

### F11 Notification entry points

| Notification | Tap | Action buttons |
|---|---|---|
| Foreground “Bonded · 2 links · 186 Mbps” | Opens Home | **Disconnect** |
| “Mobile data lost, still online on Wi-Fi” | Opens Links | **Open** |
| “Tunnel stopped. Another VPN took over.” (VPN-002) | Opens Home with the banner | **Reconnect** |
| “Daily data budget reached” | Opens that link’s card | **Raise budget** |
| “NetFuse was stopped by your phone” (SYS-001) | Opens the recovery screen | **Open battery settings** |

---

## 6. Failure and recovery flows

Presentation follows your severity table (README 8.1 and your section 12.2). Wording follows “what happened, why it matters, what you can do”. Codes appear only in a small *Details* row with a Copy chip (`NF-57`).

### 6.1 Routing logic

```mermaid
flowchart TD
  A["Kotlin emits ErrorEvent (code, context)"] --> B["Flutter maps to AppFailure"]
  B --> C["ErrorPresenter chooses severity"]
  C --> D{"Severity"}
  D -- "Info" --> E["Chip on the affected card"]
  D -- "Warning" --> F["Inline banner on Home"]
  D -- "Actionable" --> G["Bottom sheet"]
  D -- "Blocking" --> H["Full screen, coral glow"]
  D -- "Security" --> I["Full screen, intense coral, static, no auto-retry"]
  D -- "Background" --> J["System notification"]
  E --> K["Tap: action"]
  F --> K
  G --> K
  H --> K
  I --> K
  K --> L["Command to Kotlin core (retry, change region, request permission)"]
```

### 6.2 Catalogue with UX copy (draft English)

| Code | Surface and glow | Title | Message | Primary | Secondary | After the action |
|---|---|---|---|---|---|---|
| **NET-001** No usable links | Blocking, coral (neutral-dim if just offline) | You’re offline | Turn on Wi-Fi or mobile data and we’ll reconnect automatically. | Open network settings | Run diagnostics | Auto-reconnect when any link appears |
| **NET-002** Only one link | Info banner, sky | Add another connection | NetFuse needs two connections to combine them. Turn on Wi-Fi or mobile data. | Show me how | Dismiss | Banner clears when a second link is ready |
| **NET-003** Link has no internet | Chip on the card, amber | No internet on this link | This connection is up but isn’t reaching the internet. It may need you to sign in. | Sign in to Wi-Fi | Ignore this link | Slow re-probe; card returns to ready |
| **VPN-001** Permission denied | Sheet, violet | One permission needed | Android needs your OK to route traffic through NetFuse. Without it, connections can’t be combined. | Grant permission | Not now | Re-prompts system dialog |
| **VPN-002** Another VPN / revoked | Banner (Actionable), amber | Another VPN took over | NetFuse stopped because another VPN started. Only one VPN can run at a time. | Reconnect | Dismiss | Reconnecting turns the other VPN off |
| **SRV-001** Server unreachable | Banner “Reconnecting…”, amber pulse; full screen if exhausted | We can’t reach the server | We’re trying again and switching to another region if needed. | Retry now | Change region | After backoff and region switch fails: Blocking screen with the same actions |
| **SRV-002** Auth expired | Silent; sheet only if refresh fails | Please sign in again | Your session ended. Sign in to keep using NetFuse. | Sign in again | Later | Re-registers the device |
| **SRV-003** Server busy | Toast, amber | Switching to a faster server | The server you were on is busy. | None (auto) | | Reconnects on another region |
| **SRV-004** Quota exceeded | Blocking, coral | You’ve used your allowance | Your plan’s data is used up until *{resetDate}*. | Manage plan | Disconnect | Fail mode applies (see F10) |
| **SEC-001** Handshake rejected | Security, intense coral, static | We couldn’t verify the server | For your safety, NetFuse stopped. Your connection may not be secure. | Contact support | Report this | **No auto-retry**; connection stays off until the user chooses |
| **SYS-001** Service killed | Recovery screen, amber | NetFuse was stopped by your phone | Your phone closed NetFuse to save battery. Allow it to keep running to avoid this. | Open battery settings | Reconnect | Brand-specific steps shown |
| **SYS-002** Crash recovered | Recovery screen, neutral | NetFuse recovered from a problem | Everything is back to normal. Help us fix it by sending a report. | Send diagnostics | Continue | Clean start; reconnect if desired state was on |
| **PERF-001** Bonding slower than single | Info banner, sky | Using your fastest link only | Combining was slower than your best connection right now, so we switched. | Why? | Force bonding | Re-tests every 30 to 60 s |
| **USB-001** Adapter not recognised | Toast + help link, sky | Adapter not recognised | Your phone didn’t detect this adapter. | Show supported adapters | Dismiss | Card removed |
| **BT-001** Bluetooth PAN failed | Card state, grey | Bluetooth connection failed | Check that the other device is sharing its connection. | Open Bluetooth settings | Dismiss | Retries later |
| **GEN-000** Unknown | Friendly generic screen, neutral | Something went wrong | We tried again but couldn’t fix it. | Retry | Send diagnostics | One silent retry first |

**Rules**
- Titles are 3 to 6 words; messages one to two sentences; no technical terms or exception text.
- Illustrations: offline (NET-001), key (VPN-001), cloud-off (SRV-001), gauge-empty (SRV-004), shield-alert (SEC-001), battery (SYS-001).
- Every blocking or security screen offers a way out of the tunnel (Disconnect or Close).
- A Warning banner **reappears** if the same state recurs (your section 12.2) but not more than once per 10 minutes.

---

## 7. Lifecycle edge cases

| Situation | Behaviour |
|---|---|
| App swiped away while connected | Service keeps running; notification stays; reopening re-attaches within 500 ms |
| Phone reboot | If the user opted in (“Reconnect on restart”), the service restores desired state; otherwise Home shows idle and a one-tap Connect |
| Airplane mode on | NET-001 blocking state, auto-resume when links return |
| Wi-Fi roam or IP change | Silent; no UI (failure #4 in your catalogue) |
| Captive portal on Wi-Fi | Link card `blocked` with “Sign in required”; tapping opens the portal sign-in |
| Doze / background restrictions | Service persists via foreground notification; if killed, SYS-001 on next open |
| Language or theme change while connected | UI recomposes; tunnel unaffected |
| Low battery (≤ 15%) | Optional banner suggesting Backup only for one link to save power |
| First run on tablet / foldable | Same flows; content centred at 560 dp; navigation rail |

---

## 8. Flow metrics

| Metric | Target | Notes |
|---|---|---|
| Onboarding completion | ≥ 85% of users who reach OB-03 | Measure only with telemetry opt-in |
| Time to first bonded connection | < 90 s of user time | From OB-01 to OB-11 excluding system dialogs |
| VPN permission grant rate | ≥ 90% | Priming screen A/B tested |
| Connect success on first try | ≥ 95% on a healthy network | Matches your session setup target (< 3 s) |
| Failover comprehension | ≥ 80% of test users can say what happened | Usability test, scenario 3 |
| Error screens with a clear action | 100% | Your section 19 |
| Raw error text shown | 0 | Enforced by lint and tests |
| Budget surprises (support tickets) | Trending down | Risk R10 |

**Usability test plan (5 users, moderated):** tasks: set up and connect; cut a link and explain what happened; set a daily data limit; find why speed dropped; recover after “NetFuse was stopped”. Success: tasks complete without help, error comprehension quiz passed.

---

## 9. Decisions needed

| # | Decision | Affects | Suggested default |
|---|---|---|---|
| D1 | Personal vs public product (your open question 2) | Sign-in, billing screens, SRV-002/SRV-004 flows | Device-only registration now; add accounts only if public |
| D2 | “Explore with sample data” mode | OB-05 denial path | Include; it helps reviewers and testers |
| D3 | Reconnect on reboot | Settings, battery use | Off by default, offered once after the first successful session |
| D4 | Languages at launch (your open question 7) | Copy budget, fonts | English at launch; Hindi and Telugu strings prepared |
| D5 | Privacy copy | OB-03 | Final wording after legal review |
| D6 | Per-app routing (your open question 4) | Settings, a new flow | Out of v1; leave a placeholder row hidden |
