# NetFuse × Antigravity: Staged Prompt Pack, Part 2

Version 1.0 · 29 Nov 2026 · Continues Part 1 (Prompts 0 to 9) · Contains Prompts 9b to 20 and Appendices A to E

## P2.1 What this part adds

Part 1 ends with the full onboarding running on the fake service. This part finishes the job:

- **Prompt 9b** adds three more skills so "verify" becomes mechanical: a reference comparison (`/nf-ref-compare`), a flow-to-test converter (`/nf-journey`) and a device gate (`/nf-device-gate`).
- **Prompts 10 to 14** build every remaining screen (Home, Links, Usage, Diagnostics, Settings, Error center, Recovery), each wired to data ports and the fake bridge, then run **Gate A**, a full prototype QA and redesign pass.
- **Prompts 15 to 20** replace the fakes with the real stack: Kotlin service and bridge, link discovery, Go control plane, single-path data plane, multipath with Smart mode, and **Gate B** hardening. Every prompt that touches real networking ends in a **DEVICE GATE** you run on your phone.
- **Appendices A to E** are the reviewer prompt, the fix-or-redesign prompt, a resume prompt, a device log template and a human "does this look generated?" checklist.

Everything in Part 1 still applies: BASE, the aliases (ARCH, PALETTE, DS, FLOW, NAV, LOGO, REF-L1, REF-L2, REF-D1, REF-D2), the precedence rule, one prompt per conversation in Planning mode, the `/nf-verify` gate, `docs/PROGRESS.md` as the ledger, and the scope fence in every prompt.

**Formatting note.** The prompts below sit inside four-backtick fences so the code blocks inside them keep their own fences. Copy everything between the outer fences.

## P2.2 What I checked this session (29 Nov 2026)

| Topic | What the sources say | Effect on this pack |
| --- | --- | --- |
| Antigravity skills | A skill is a folder with a `SKILL.md` (name and description in frontmatter). Workspace skills live in `<workspace>/.agents/skills/`; `.agent/skills/` is still read. The global folder differs between guides (`~/.gemini/config/skills/` in the 2.0 docs, `~/.gemini/antigravity/skills/` in older ones). | Prompt 9b writes to `.agents/skills/` and tells the agent to confirm the path in your build. |
| Antigravity rules | `AGENTS.md` is the cross-tool file; `GEMINI.md` is Antigravity-only and takes precedence. | Part 1's rules stay as they are. |
| Antigravity workflow | Docs and guides recommend explore, plan, then execute, with the agent running tests to verify. Plans are artifacts you can comment on. | Every prompt stays in Planning mode and ends with a gate a command or a short tap sequence can check. |
| Flutter AI tooling | Flutter documents agent skills, the Dart and Flutter MCP server (SDK diagnostics, tests, formatting, runtime introspection), a Developer Knowledge MCP server (official docs search) and package skills installed with `dart run skills get`. | Prompts tell the agent to look an API up through the docs server instead of guessing. Prompt 9b has an optional install step. |
| Foreground service for VPN | Android 14 requires a declared foreground-service type. The AOSP ToyVpn sample declares `specialUse`, the `FOREGROUND_SERVICE_SPECIAL_USE` permission and a subtype property of `vpn`. | Prompt 15 starts from that declaration, but requires an ADR and a Play-policy check, because rules change by release. |
| Third-party UI automation MCP (flutter_skill) | It patches `main.dart` and adds an app dependency. | Not used. The official Dart MCP server plus `integration_test` cover this project, with no extra code in your app. |

Antigravity changes quickly. If a menu or folder name differs in your build, tell the agent and let it adapt. Sources: antigravity.google/docs (skills, implementation plan, CLI best practices), docs.flutter.dev/ai/tools, developer.android.com/about/versions/14/changes/fgs-types-required, android.googlesource.com ToyVpn manifest.

## P2.3 Prompt index (Part 2)

| # | Prompt | Builds | Gate evidence |
| --- | --- | --- | --- |
| 9b | Extra skills | `/nf-ref-compare`, `/nf-journey`, `/nf-device-gate`, helper scripts | Scripts run, skills listed |
| 10 | Home | S-10 to S-12, flows F1, F2, F4, F5 | 10-phase by 2-theme matrix, P2 to P4 journeys |
| 11 | Links | S-20 to S-22, flows F3, F6, F9 budget reached | Role revert, Undo and P5 tests |
| 12 | Usage and diagnostics | S-30, S-31, S-40, S-41, Drift, flows F7, F9 | Redaction and budget-alert tests |
| 13 | Settings, error center, recovery | S-50 to S-57, S-60, S-61, S-70 to S-72, F8, F10, F11 | Deep-link, P6 and P7 tests |
| 14 | **Gate A: prototype QA** | Scenarios P1 to P7, accessibility, redesign pass | Report plus your sign-off |
| 15 | Kotlin core and real bridge | Service, state machine, notification, desired state | JUnit plus DEVICE GATE |
| 16 | Link discovery | Orchestrator, registry, Phase 0 spikes, echo server | Spike report plus DEVICE GATE |
| 17 | Go control plane and API client | `/v1` endpoints, Dio client, real repositories | Contract tests, local E2E |
| 18 | Data plane, single path | Protocol spec, `bondd`, tunnel engine, crypto | Test vectors plus DEVICE GATE |
| 19 | Multipath and Smart mode | Scheduler, reorder buffer, probes, failover | ARCH section 19 metrics on device |
| 20 | **Gate B: hardening and release** | Chaos, fuzz, security, error coverage on the real stack | Coverage matrix, release checklist |

---

## Part A2: Extra verification skills

### Prompt 9b: Reference comparison, journey and device-gate skills

Run this once, after Prompt 9 and before Prompt 10. It takes about five minutes and makes every later gate stricter.

**Do this yourself first** (optional, PowerShell, inside `C:\Users\pvenk\Downloads\NetFuse\app` once the Flutter project exists):

```
dart run skills get
python -m pip install pillow numpy
```

The first command installs skills that your Flutter packages ship themselves. In Antigravity's MCP settings you can also add Flutter's Developer Knowledge MCP server (official Flutter and Dart docs search) from the Flutter AI setup page; it is optional.

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then write the files.

ROLE
Workflow engineer. You add three skills and two helper scripts. No app code.

RESOURCES TO EXPLORE
- docs/PROGRESS.md and docs/SOURCE_MAP.md
- .agents/skills/nf-verify/SKILL.md (read it as the style model)
- [NAV] BASE\04-ia-navigation-and-prototype.md : 9.4 (scenarios P1 to P7), 9.5, 9.6
- [FLOW] BASE\03-user-flow-and-onboarding.md : section 5 (flows F1 to F11)
- [REF-D1] BASE\435c97e1adfad1ca05e6affed7a407d6.png, [REF-D2] BASE\a6468f9e5c01d0c671e87938944fa989.png, [REF-L1] BASE\7e7a5127b7a223336873367a6af76709.png, [REF-L2] BASE\303e3f39192cca17413bebd344f2dc3e.png (open each; confirm 1200x900 px before trusting the crop boxes below)

TASKS
1. Confirm where this Antigravity build reads workspace skills (.agents/skills or .agent/skills) and write the three skills below in that folder.
2. Write tools/ref_regions.json, tools/ref_compare.py and tools/README.md exactly as given. Run the script once on REF-D1 "heart" against itself to prove crop and sheet work. If a crop box is off by more than a few pixels, correct the JSON and say so.
3. Do not touch app/, server/ or the spec files.
4. Update docs/PROGRESS.md and commit: chore: add reference-compare, journey and device-gate skills

SCOPE FENCE
.agents/, tools/, docs/ only.

ACCEPTANCE CRITERIA (show output)
- The agent lists nf-ref-compare, nf-journey and nf-device-gate among its skills.
- python tools/ref_compare.py crop and sheet produce two PNGs in docs/evidence/9b/.
- git status is clean after the commit.

FILES

=== tools/ref_regions.json ===
{
  "_note": "Boxes are x0,y0,x1,y1 in pixels on the 1200x900 reference PNGs. Approximate. Correct them if a crop is off and say so.",
  "REF-D1": {
    "file": "435c97e1adfad1ca05e6affed7a407d6.png",
    "regions": {
      "sleep":   [55, 90, 395, 810],
      "heart":   [430, 90, 770, 810],
      "bodyage": [805, 90, 1145, 810]
    }
  },
  "REF-D2": {
    "file": "a6468f9e5c01d0c671e87938944fa989.png",
    "regions": {
      "heart_phone":  [100, 70, 470, 848],
      "sleep_panel":  [635, 160, 1092, 750]
    }
  },
  "REF-L1": {
    "file": "7e7a5127b7a223336873367a6af76709.png",
    "regions": {
      "dashboard": [55, 90, 395, 810],
      "resource":  [430, 90, 770, 810],
      "node":      [805, 90, 1145, 810]
    }
  },
  "REF-L2": {
    "file": "303e3f39192cca17413bebd344f2dc3e.png",
    "regions": {
      "dashboard_phone": [60, 90, 602, 900],
      "stat_cards":      [727, 110, 1131, 240],
      "traffic_chart":   [727, 258, 1131, 515],
      "dual_chart":      [727, 530, 1131, 790]
    }
  }
}

=== tools/ref_compare.py ===
"""Crop a region of a reference PNG and build a side-by-side sheet. Evidence only; never ship these crops."""
import argparse, json, pathlib
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parents[1]
REGIONS = json.loads((ROOT / "tools" / "ref_regions.json").read_text(encoding="utf-8"))

def crop(ref: str, region: str, out: pathlib.Path) -> None:
    spec = REGIONS[ref]
    img = Image.open(ROOT / spec["file"]).convert("RGB")
    img.crop(tuple(spec["regions"][region])).save(out)

def sheet(ours: pathlib.Path, theirs: pathlib.Path, out: pathlib.Path) -> None:
    a, b = Image.open(ours).convert("RGB"), Image.open(theirs).convert("RGB")
    h = 900
    a = a.resize((int(a.width * h / a.height), h))
    b = b.resize((int(b.width * h / b.height), h))
    canvas = Image.new("RGB", (a.width + b.width + 60, h + 60), (24, 24, 26))
    canvas.paste(a, (20, 40)); canvas.paste(b, (a.width + 40, 40))
    d = ImageDraw.Draw(canvas)
    d.text((20, 12), "NETFUSE (ours)", fill=(245, 245, 246))
    d.text((a.width + 40, 12), "REFERENCE", fill=(245, 245, 246))
    canvas.save(out)

if __name__ == "__main__":
    p = argparse.ArgumentParser()
    sub = p.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("crop"); c.add_argument("--ref", required=True); c.add_argument("--region", required=True); c.add_argument("--out", required=True)
    s = sub.add_parser("sheet"); s.add_argument("--ours", required=True); s.add_argument("--theirs", required=True); s.add_argument("--out", required=True)
    a = p.parse_args()
    if a.cmd == "crop": crop(a.ref, a.region, pathlib.Path(a.out))
    else: sheet(pathlib.Path(a.ours), pathlib.Path(a.theirs), pathlib.Path(a.out))

=== tools/README.md ===
ref_compare.py crop --ref REF-D1 --region heart --out docs/evidence/<step>/theirs-heart.png
ref_compare.py sheet --ours docs/evidence/<step>/ours-home-dark.png --theirs docs/evidence/<step>/theirs-heart.png --out docs/evidence/<step>/sheet-home-dark.png
Reference crops are evidence only. They are never added to app assets, traced or reused.

=== .agents/skills/nf-ref-compare/SKILL.md ===
---
name: nf-ref-compare
description: Compare a running NetFuse screen or component with the matching region of the reference PNGs, produce a side-by-side sheet and a measured defect list. Use after building or changing any visible UI and before calling a visual task done.
---
Inputs: the screen or component, the reference image and region (tools/ref_regions.json), the theme.
1. Capture ours. Launch the prototype flavour on nf_393 through the Dart and Flutter MCP, open the screen, screenshot dark and light into docs/evidence/<step>/ours-<name>-<theme>.png. Freeze live data (fake host paused) so the image is stable.
2. Crop theirs and build the sheet with tools/ref_compare.py.
3. Measure, do not eyeball. Write docs/evidence/<step>/compare-<name>.md with numbers for: (a) hero height as a share of screen height; (b) gaps between cards in dp; (c) card corner radius; (d) numeral height relative to ring diameter; (e) where the brightest band of the glow sits (percent from the top of the hero) and the three glow colours, sampled from pixels; (f) tab bar height, bottom margin, active label colour; (g) tile padding and the gap between label and value; (h) chart stroke width, grid opacity, marker style. Put reference and ours side by side in a table.
4. Rules of comparison. Follow the reference's structure, proportion, depth and rhythm. Never copy its content, text or typos. NetFuse tokens win over sampled hex where they differ (PALETTE section 12). Where the reference is a different product (health, servers), translate the pattern, not the subject.
5. For every difference above 10 percent, or any structural difference, write: what, which design principle it breaks (DS 1.5 or P1 to P8), the fix. Apply the fix, recapture, re-measure. Maximum 3 rounds, then report what remains.
6. Reference crops are evidence only: never add them to app assets.

=== .agents/skills/nf-journey/SKILL.md ===
---
name: nf-journey
description: Turn a NetFuse flow (FLOW F1 to F11, NAV scenarios P1 to P7) into a runnable integration test on the fake bridge, with a screenshot after every step and a PASS or FAIL table. Use when a prompt asks for journeys or when verifying a feature end to end.
---
1. Read the flow in FLOW or NAV and list its steps as: action, expected UI, expected bridge call, expected glow and pill.
2. Write app/integration_test/journeys/<id>_test.dart using the NfJourney helper (create it once in app/integration_test/support/nf_journey.dart).
3. Never use pumpAndSettle while ambient animations run (the glow breathes forever and the test would never settle). Use pump(Duration) steps, or start the app with the test flag that turns ambient motion off. Motion itself is tested separately in widget tests.
4. Run: flutter test integration_test/journeys/<id>_test.dart -d <emulator id> --flavor prototype. Save screenshots to docs/evidence/<step>/journeys/<id>/NN-name.png.
5. Write docs/evidence/<step>/journeys/<id>/results.md: step, expected, observed, PASS or FAIL. A failing step is a defect: classify DESIGN, FEATURE or REGRESSION and fix the root cause.
Helper sketch:
  class NfJourney {
    NfJourney(this.tester, this.binding, this.fake);
    final WidgetTester tester; final IntegrationTestWidgetsFlutterBinding binding; final FakeBondHostApi fake;
    Future<void> tapKey(String k) async { await tester.tap(find.byKey(ValueKey(k))); await tester.pump(const Duration(milliseconds: 120)); }
    Future<void> advance(Duration d) async { fake.clock.advance(d); await tester.pump(d); }
    Future<void> expectPill(String t) async => expect(find.text(t), findsOneWidget);
    Future<void> shot(String n) async { await binding.convertFlutterSurfaceToImage(); await tester.pump(); await binding.takeScreenshot(n); }
  }

=== .agents/skills/nf-device-gate/SKILL.md ===
---
name: nf-device-gate
description: Write exact on-device test steps for behaviour an emulator cannot prove (VPN, simultaneous networks, foreground service, failover), wait for the user's results, and record them. Use at the end of every prompt that touches Kotlin networking or the Go data plane.
---
1. Write docs/device/<step>.md with: preconditions (build, flavour, phone state), numbered steps with exact PowerShell and adb commands, expected result per step, a results table the user fills in, and a log-capture command.
2. Useful commands (PowerShell): adb devices; adb install -r app\build\app\outputs\flutter-apk\app-device-debug.apk; adb logcat -v time -s NetFuse; adb shell dumpsys connectivity (pipe to Select-String for VPN or the app id); adb shell dumpsys activity services <applicationId>; adb shell am force-stop <applicationId>; adb shell am kill <applicationId>; adb shell cmd connectivity airplane-mode enable (Android 11 or later, if supported); adb shell svc wifi disable (not on every ROM).
3. STOP and ask me to run the steps. Do not mark anything verified from emulator evidence. When I paste results, record each as PASS, FAIL or BLOCKED in the file and in docs/PROGRESS.md, with the phone model, Android version and build commit.
4. A step that fails becomes an Open issue with the log lines that show it. Never rewrite the expected result to match a failure.
````

**You should end with:** three new skills in the agent's list, two helper scripts and a clean commit.

---

## Part B2: Screens and flows on the fake service (Prompts 10 to 14)

### Prompt 10: Home (S-10, S-11, S-12) and flows F1, F2, F4, F5

Also drag REF-D1, REF-L1 and REF-L2 into the chat. Home is the screen people judge the whole app by. Review it slowly.

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then build with /nf-screen. Verify with /nf-verify, /nf-ref-compare and /nf-journey.

ROLE
Flutter engineer building the Home tab: the screen that shows connection state at a glance. State first, numbers second, controls third.

RESOURCES TO EXPLORE (read fully, open the images)
[NAV] BASE\04-ia-navigation-and-prototype.md : 1.3 (content model), 4.1 and 4.2 (wireframes), 5.1 to 5.5 (gestures, per-component behaviour, collapsing hero, live data, feedback timing), 6 (state matrix), 7 (choreography), 8 (adaptive layout)
[FLOW] BASE\03-user-flow-and-onboarding.md : F1, F2, F4, F5 and the copy in 6.2 for NET-002, PERF-001, SRV-001
[DS] BASE\02-design-system.md : NF-03, NF-04, NF-10, NF-11, NF-20, NF-22, NF-50, NF-51, NF-60 and section 3.6
[PALETTE] BASE\README (1).md : 7.2 (glow per phase), 8.1, 8.3
[ARCH] BASE\README.md : 7.2 (TunnelSnapshot, LinkSnapshot), 10.5 (Smart mode)
[REF-D1] BASE\435c97e1adfad1ca05e6affed7a407d6.png : hero card with glow, ring and the stacked sheet below it (Heart and Body Age phones)
[REF-L1] BASE\7e7a5127b7a223336873367a6af76709.png : dashboard phone: dial, pill button, stat cards, floating tab bar
[REF-L2] BASE\303e3f39192cca17413bebd344f2dc3e.png : stat cards and charts close-up
Also docs/DESIGN_CONTRACT.md (rows for S-10 to S-12), docs/PROGRESS.md and docs/adr/.

DATA THIS SCREEN NEEDS (from NAV 1.3)
- Tunnel: phase, strategy, strategyReason, bondedDownMbps, bondedUpMbps, activeError, from the bridge stream (about every 500 ms, UI shows 2 Hz).
- Links: id, transport, role, state, downMbps, upMbps, rttMs, lossPercent, bytesUsedToday.
- Servers: region and RTT for the footer chip, from ServerRepository.
- Last session: duration, data per link, average speed, from a new SessionRepository (fake now, Drift in Prompt 12).

BUILD
1. State layer. TunnelController (Riverpod Notifier) owns an immutable TunnelUiState: the latest snapshot, the time it arrived, the freshness and the chosen rate axis. Freshness comes from age: under 3 s live, 3 to 10 s stale, over 10 s lost (Home then shows "Reconnecting to NetFuse service..." and calls currentSnapshot()). Widgets read slices with select, never the whole snapshot.

   enum Freshness { live, stale, lost }
   Freshness freshnessOf(Duration age) =>
       age < const Duration(seconds: 3) ? Freshness.live
     : age < const Duration(seconds: 10) ? Freshness.stale : Freshness.lost;

   final heroPhaseProvider = tunnelControllerProvider.select((s) => s.snapshot.phase);
   // in a widget: final phase = ref.watch(tunnelControllerProvider.select((s) => s.snapshot.phase));

2. View-model table. Encode the NAV 6 state matrix as ONE exhaustive switch so the compiler forces every phase. All visible words come from ARB keys, never string literals.

   HomeVm homeVmFor(TunnelSnapshot s, int linkCount) => switch (s.phase) {
     TunnelPhase.idle => HomeVm(pill: Pill.offline, glow: GlowKind.idle, control: HomeControl.connect, links: LinksArea.readySummary),
     TunnelPhase.preparing => HomeVm(pill: Pill.connecting, glow: GlowKind.connecting, control: HomeControl.cancel, links: LinksArea.skeleton),
     TunnelPhase.bonded => HomeVm(pill: Pill.bonded(linkCount), glow: GlowKind.bonded, control: HomeControl.disconnect, links: LinksArea.live),
     // ...all 10 phases, copied from NAV 6. A test iterates TunnelPhase.values.
   };

3. Hero. NfGlowCard with the NfTickRing and NfDotNumeral, the state pill, and NfConnectOrb in idle, failed and connecting states. Ring tap toggles Download and Upload (numeral rolls, choice remembered for the session). Long-press shows peak and average in a tooltip that releases on lift. State pill tap opens S-12 (Why this mode?) as a bottom sheet.
4. Collapsing hero (NAV 5.3). Drive it from scroll offset with one pure function, so it is testable and reversible with the same curve.

   // 0..8 dp: full hero. 8..160 dp: ring scales 1.0 -> 0.4, glow height compresses to 120 dp.
   // > 160 dp: 56 dp compact bar (state dot, "186 Mbps", pill, Disconnect icon), glow becomes a 2 dp line.
   double heroProgress(double offset) => ((offset - 8) / (160 - 8)).clamp(0.0, 1.0);
   // Implement with a SliverPersistentHeaderDelegate (minExtent 56 + safe area) that reads shrinkOffset and paints
   // the same cached glow picture at a different height. Do not rebuild the glow per frame.

5. Content under the hero (sheet overlaps the glow by 24 dp): "Why" line with a Why? action, a 2 by 2 grid of NfStatTile (Download, Upload, Latency, Packet loss, tabular numerals, kebab menu with Show chart and Copy value), "Connections" header with View all, compact NfLinkCard rows (tap goes to /links, not expand here), then the Disconnect pill and Inspect link health (to /home/diagnostics). Idle shows the Ready summary card and the last-session line from SessionRepository. Tile tap opens a 24 h chart sheet with a container transform.
6. Choreography guard. At most two animated regions at once; everything else waits 60 ms (NAV 7). Implement one small MotionBudget service used by the hero, the tiles and the link cards, and a test that proves a third region is delayed.
7. Flows.
   F1 Connect: orb tap, light haptic, ring ticks light in sequence, glow to violet in 400 ms, link cards slide in as found, bonded gets the success haptic and the numeral roll. After 8 s without bonded, a caption shows the current step. Tap while connecting shows a Cancel text action; confirm calls disconnect().
   F2 Disconnect: no confirmation. Glow fades to neutral in 400 ms, ticks drain, the session summary card (S-11, route /home/summary) appears with Share and Close.
   F4 Smart mode: when strategy is "best-single" the glow is sky, the pill reads BEST LINK ONLY, the PERF-001 info banner appears with Why? (S-12 sheet with a two-line mini chart: bonded versus best single, last 60 s) and Force bonding (confirm dialog; Smart mode stays off for 10 minutes; use the fake clock).
   F5 Failover: link card turns grey, glow cross-fades mint to amber, warning haptic, banner "Mobile data lost. You're still online on Wi-Fi." within 2 s, recovery toast "Back to 2 links".
8. Live data rules: numbers roll only when the value changes by at least 1 unit; charts append one point per second and down-sample to 240 points or fewer; stop listening when backgrounded and call currentSnapshot() before the stream resumes on return.
9. Adaptive layout per NAV 8 (360 dp, 600 dp rail, text scale 2.0 single-column tiles). The glow and pill also appear on the other tabs as a shorter hero in the same colour: expose a reusable NfTabHero for Prompts 11 to 13.

SCOPE FENCE
features/dashboard, core/widgets additions (NfTabHero, MotionBudget), data/session (port plus fake), router entries for /home and /home/summary, l10n keys, tests. No Links, Usage or Settings screens.

ACCEPTANCE CRITERIA
- Unit test: homeVmFor is exhaustive and each of the 10 phases matches the NAV 6 row (pill, glow, control, links area).
- Goldens: 10 phases by 2 themes (20) at 393x852, plus bonded at 360x640 and at text scale 2.0.
- Collapsing hero: heroProgress(0)=0, (8)=0, (84)=0.5, (160)=1, (400)=1; golden at offsets 0, 80, 200; scrolling back restores the full hero.
- Staleness: fake clock moves 3 s and tiles show the stale state; 10 s shows the reconnecting message and calls currentSnapshot().
- Journeys with /nf-journey: P2 (connect, read speed, disconnect, summary), P3 (Wi-Fi loss, banner, recovery), P4 (slow bonding, PERF-001, Why?, Force bonding lockout 10 minutes).
- Orb: during connecting the control reads Cancel; Back cancels with a 3 s Undo snackbar (NAV 2.5).
- Power check: with the Hero on screen no more than two regions animate (instrumented assertion).
- No stock Card, ListTile, Chip, AppBar or ElevatedButton in the render tree.

VERIFY
/nf-verify, then /nf-ref-compare for Home idle and Home bonded in dark against REF-D1 (Heart and Body Age phones) and in light against REF-L1 (dashboard). Record measured differences and fix those above 10 percent. Commit: feat(home): S-10 to S-12 with flows F1, F2, F4, F5
````

**You should end with:** a working Home on the fake service, 20 phase goldens, three journeys and a comparison sheet. Run Appendix A in a new conversation.

### Prompt 11: Links (S-20, S-21, S-22) and flows F3, F6, F9

Also drag REF-L1, REF-D1 and REF-D2 into the chat.

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then build with /nf-screen. Verify with /nf-verify, /nf-ref-compare and /nf-journey.

ROLE
Flutter engineer building the Links tab: where the user decides which connections are used, when, and how much data each may spend. The service's answer is the truth; the UI never pretends.

RESOURCES TO EXPLORE
[NAV] BASE\04-ia-navigation-and-prototype.md : 2.2 (routes /links, /links/:id, /links/:id/history), 3 (S-20 to S-22), 4.3 and 4.4 (wireframes), 5.1, 5.2 (link card, segmented control, slider, toast rows), 6, 7
[FLOW] BASE\03-user-flow-and-onboarding.md : F3, F5, F6, F9, 6.2 (NET-002, NET-003, USB-001, BT-001), 7 (captive portal)
[DS] BASE\02-design-system.md : NF-22, NF-23, NF-24, NF-25, NF-30, NF-32, NF-35, NF-41, NF-42, NF-53, NF-12
[PALETTE] BASE\README (1).md : 4.4, 8.2, 9 (link colours, dash patterns)
[ARCH] BASE\README.md : 7.4 (per-transport table), 10.1 (roles and policies), 11.2 (failures 1, 2, 18 to 20)
[REF-L1] BASE\7e7a5127b7a223336873367a6af76709.png : Resource Usage phone (table rows with status dots) and Node Overview phone (device card, key-value list)
[REF-D1] BASE\435c97e1adfad1ca05e6affed7a407d6.png and [REF-D2] BASE\a6468f9e5c01d0c671e87938944fa989.png : glass tiles and stepped chart
Also docs/BRIDGE_GAP_ANALYSIS.md for testLink, renameLink and any other missing calls (add them with /nf-bridge).

DATA THIS SCREEN NEEDS
- Links list from the snapshot stream (all eight LinkSnapshot fields) plus per-link policy (role, budget in MB, "use only if Wi-Fi slower than X Mbps", avoid roaming) from SettingsRepository.
- Usage today per link (bytesUsedToday) for the budget bar.
- Detail screen: a 60 minute history for the dual chart and a state history for the stepped chart, from a LinkHistoryRepository (fake now: generate realistic series; real in Prompt 16).

BUILD
1. Links screen (S-20) with NfTabHero (same glow colour, shorter), NfLinkCard list, dashed "+ Add a connection" card. States: 0, 1, 2 and 4 links; blocked; budget reached; unsupported adapter.
2. Link card behaviour exactly as NAV 5.2: tap expands in place (240 ms, shows budget and policies); tap chevron or name opens /links/:id with a container transform; long-press menu (Test connection, Rename, Open settings); swipe left reveals Disable with an Undo toast (5 s).
3. Authoritative role changes. The card shows the pending choice immediately, but the committed value is whatever the service reports within 500 ms. If the service rejects or is silent, the thumb returns and a toast explains.

   class LinkPolicyController extends AutoDisposeFamilyNotifier<LinkPolicyState, String> {
     Future<void> setRole(LinkRole next) async {
       final prev = state.role;
       state = state.copyWith(pendingRole: next);                    // thumb moves, card dims slightly
       try {
         await ref.read(bondHostPortProvider).setLinkRole(arg, next)
             .timeout(const Duration(milliseconds: 500));
         ref.read(toastProvider).show(l10n.toastRoleChanged, undo: () => setRole(prev), ttl: const Duration(seconds: 5));
       } on Object {
         state = state.copyWith(pendingRole: null);                  // revert to the committed role
         ref.read(toastProvider).show(l10n.toastRoleRejected);
       }
     }
   }
   // Durations above come from NfMotion/NfTiming tokens in the real code, not literals.

4. Budget. NfSlider with 100 MB detents and a Doto readout; commit on release through setLinkBudgetMb; the NfSegArc preview animates; at 80 percent the arc turns amber, at 100 percent the card shows "Budget reached" with Raise budget and Keep off today (scenario P5, plus the notification content model from NF-58).
5. First-time cellular Aggregate sheet (F3): "This can use your mobile data quickly. Set a daily budget?" with Set budget and Continue without. Remember the answer per link.
6. Link detail (S-21): NfDeviceCard, NfKeyValueList, NfDualChart (Speed, last hour, with the NfRangePill), NfStepChart (State history), role segmented control, budget slider, policy rows, "Test this connection" (fake result shown inline; real in Prompt 16). Route guard: unknown id returns to /links with a toast.
7. Add connection (S-22) per F6: bottom sheet with USB Ethernet, Bluetooth (Experimental. Slow. Used as backup.) and Another phone rows. When the fake host adds an ethernet link, its card slides in with a one-time tip; an unrecognised adapter shows the USB-001 toast with Show supported adapters. Default roles: Ethernet Aggregate, Bluetooth Backup only, relay phone Aggregate with a budget prompt.

   LinkRole defaultRoleFor(LinkTransport t) => switch (t) {
     LinkTransport.ethernet => LinkRole.aggregate,
     LinkTransport.bluetooth => LinkRole.backupOnly,
     LinkTransport.cellular => LinkRole.backupOnly,   // cost control first (Constitution)
     LinkTransport.wifi => LinkRole.aggregate,
   };

8. Captive portal: a blocked Wi-Fi card says "Sign in required" and tapping it asks the bridge to open the portal. NET-003 appears as a chip on the card, never a banner.

SCOPE FENCE
features/links, link-history port and fake, bridge additions through /nf-bridge, router entries for /links, /links/:id and /links/:id/history, l10n keys, tests.

ACCEPTANCE CRITERIA
- Goldens: Links with 0, 1, 2 and 4 links, in dark and light; link detail in ready, lost, blocked and backup.
- A test proves the committed role changes only after the service reply, reverts after 500 ms of silence and restores on Undo.
- Slider: dragging across 300 MB fires 3 detent haptics and commits once on release (mock the haptic channel and the bridge).
- Journeys: F3 (expand, role, budget, Undo), F6 (USB appears, unknown adapter toast), P5 (budget reached, Raise budget).
- Deep link netfuse://links/wifi-1 opens the detail; netfuse://links/missing returns to /links with a toast.
- Semantics: "Wi-Fi, ready, 120 down, 18 up, 14 milliseconds" and role changes are announced politely.
- The cellular link defaults to Backup only and shows the budget prompt on first Aggregate.

VERIFY
/nf-verify, then /nf-ref-compare for the link card list against the Resource Usage phone in REF-L1 (row rhythm, status dots) and the link detail against the Node Overview phone (device card, key-value list) and REF-D2 (glass tiles). Commit: feat(links): S-20 to S-22 with flows F3, F6 and budget reached
````

**You should end with:** a Links tab that feels like the references and behaves honestly. Run Appendix A.

### Prompt 12: Usage and diagnostics (S-30, S-31, S-40, S-41) and flows F7, F9

Also drag REF-D1 and REF-L2 into the chat.

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then build with /nf-screen. Verify with /nf-verify, /nf-ref-compare and /nf-journey.

ROLE
Flutter engineer building the Usage tab, the diagnostics flow and the local database behind them. Privacy is a feature here: what leaves the phone is previewed, redacted and chosen by the user.

RESOURCES TO EXPLORE
[NAV] BASE\04-ia-navigation-and-prototype.md : 1.3 (Usage history, Diagnostics), 2.2, 3 (S-30, S-31, S-40, S-41), 4.5 (Usage wireframe), 5.1 (pull to refresh only here), 5.2 (usage bar, range pill), 5.4
[FLOW] BASE\03-user-flow-and-onboarding.md : F7, F9, 6.2 (NET-001 run diagnostics action, GEN-000 Send diagnostics)
[DS] BASE\02-design-system.md : NF-11 (ring as progress), NF-12, NF-20, NF-24, NF-33, NF-34, NF-35, NF-44, NF-57
[PALETTE] BASE\README (1).md : 9 (chart colours, grid), 8.3
[ARCH] BASE\README.md : 15 (client observability and self-test), 13 (privacy commitments), 12.8
[REF-D1] BASE\435c97e1adfad1ca05e6affed7a407d6.png : Sleep and Body Age (tick ring, stepped chart, glass tiles)
[REF-L2] BASE\303e3f39192cca17413bebd344f2dc3e.png : stat cards and charts

DATA THIS SCREEN NEEDS
- Usage history per link per day, Drift (SQLite). Fed by bytesUsedToday from the bridge; the day rolls over at local midnight.
- Budgets per link from SettingsRepository for the arcs and the 80 and 100 percent alerts.
- Self-test results (per link, server, MTU, DNS, IPv6) from the bridge call runSelfTest() as a stream of steps (add with /nf-bridge; fake now, real in Prompts 16 and 18).

BUILD
1. Drift schema, repositories and a 30 day generator for the fake.

   class UsageDaily extends Table {
     TextColumn get linkId => text()();
     DateTimeColumn get day => dateTime()();            // local midnight
     IntColumn get bytesDown => integer()();
     IntColumn get bytesUp => integer()();
     @override Set<Column> get primaryKey => {linkId, day};
   }
   class SessionLog extends Table {
     IntColumn get id => integer().autoIncrement()();
     DateTimeColumn get startedAt => dateTime()();
     IntColumn get durationSec => integer()();
     TextColumn get perLinkJson => text()();             // {linkId: bytes}, no addresses
     RealColumn get avgDownMbps => real()();
   }
   // Upsert rule: the bridge reports a running total for today, so store max(existing, reported). Never add.

2. BudgetWatcher: emits one event per link per day at 80 percent (info, amber arc) and 100 percent (demote or disable per the link's policy; card shows Budget reached). Fake clock tests for midnight rollover and for not repeating an alert.
3. Usage screen (S-30) with NfTabHero in violet and a Doto "2.4 GB today" numeral, NfRangePill (7 days or 30 days), stacked NfUsageBars by link (tap a bar shows the day total with View day), link legend chips that filter, tile row (Today, This month) and budget arcs per link. Pull to refresh. States: empty ("No data yet"), loading skeleton, over budget.
4. Day detail (S-31) at /usage/:day with NfListRow per link and an NfSpark.
5. Diagnostics (S-40, route /home/diagnostics): idle, running (NfTickRing as progress with a "4 of 5" centre and an NfChecklistItem per step), pass (mint), partial, fail (plain-language fix and Retry). Steps: each link, the server, MTU, DNS, IPv6 leak status.
6. Send diagnostics (S-41): build the report, REDACT it, and show exactly what will be shared as monospaced text before the share sheet (share_plus). Show a support code with a Copy chip (NF-57).

   final _ipv4 = RegExp(r'\b(?:\d{1,3}\.){3}\d{1,3}\b');
   final _ipv6 = RegExp(r'\b(?:[A-Fa-f0-9]{1,4}:){2,7}[A-Fa-f0-9]{1,4}\b');
   final _mac  = RegExp(r'\b(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}\b');
   String redact(String s, {required Iterable<String> ssids}) {
     var out = s.replaceAll(_ipv4, '[ip]').replaceAll(_ipv6, '[ip]').replaceAll(_mac, '[mac]');
     for (final n in ssids) { out = out.replaceAll(n, '[wifi]'); }
     return out;
   }
   // The support code is random (NF-XXXXXX), never derived from a device or network identifier.

7. Pull to refresh only on Usage and Diagnostics (NAV 5.1). Home and Links stay live.

SCOPE FENCE
features/usage, features/diagnostics, data/db (Drift), repositories and fakes, the bridge addition runSelfTest through /nf-bridge, router entries, l10n keys, tests.

ACCEPTANCE CRITERIA
- Property test: for 500 generated report strings containing random IPv4, IPv6, MAC and SSID values, redact() output contains none of them.
- The preview shows byte for byte the text that is passed to the share sheet (test).
- Drift tests: upsert keeps the maximum, midnight rollover creates a new row, 30 day query returns in under 50 ms on the emulator.
- BudgetWatcher fires at 80 percent once and at 100 percent once per day.
- Goldens: Usage empty, loaded, over budget; Diagnostics idle, running (3 of 5), pass, partial, fail; both themes.
- Journeys: F7 (run self-test, fail one step, retry, send diagnostics, copy code) and F9 (open Usage, tap a bar, View day, filter by link, raise a budget).
- Text scale 2.0: stat tiles become one column, bar labels never overlap.

VERIFY
/nf-verify, then /nf-ref-compare Usage hero against REF-D1 Sleep Overview (number plus glow plus sheet) and Diagnostics ring against the Body Age ring. Commit: feat(usage): S-30, S-31, S-40, S-41 with Drift and redacted diagnostics
````

**You should end with:** Usage and diagnostics working on local data, and a redaction test you can trust. Run Appendix A.

### Prompt 13: Settings, Error center and Recovery (S-50 to S-57, S-60, S-61, S-70 to S-72) and flows F8, F10, F11

Also drag REF-D1 and REF-L1 into the chat.

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then build with /nf-screen. Verify with /nf-verify, /nf-ref-compare and /nf-journey.

ROLE
Flutter engineer finishing the app's last tab and its safety nets: settings, the error history, blocking and security screens, recovery and notification entry points.

RESOURCES TO EXPLORE
[NAV] BASE\04-ia-navigation-and-prototype.md : 2.2 and 2.3 (routes, redirect and deep-link table), 2.5, 3 (S-50 to S-57, S-60, S-61, S-70 to S-72), 5.2 (banner, sheet, toast, notification rows), 9.4 (P6, P7)
[FLOW] BASE\03-user-flow-and-onboarding.md : F8, F10, F11, 6.1, 6.2 (all 16 codes), 7 (lifecycle), 9 (decisions D1 to D6)
[DS] BASE\02-design-system.md : NF-24, NF-40, NF-43, NF-50 to NF-58, section 5 patterns
[PALETTE] BASE\README (1).md : 7.2 (security glow never animates), 8.1
[ARCH] BASE\README.md : 12.2, 12.6, 12.7, 11.3 (OEM variability)
[REF-D1] BASE\435c97e1adfad1ca05e6affed7a407d6.png : glow card as a status header
[REF-L1] BASE\7e7a5127b7a223336873367a6af76709.png : key-value and list rows
Also docs/adr/0001-decisions.md (D1 to D6 answers).

DATA THIS SCREEN NEEDS
- Settings: fail mode, theme, language, telemetry consent, reconnect on restart, selected region (SettingsRepository, ServerRepository).
- Error history: code, severity, timestamp and redacted context (Drift table ErrorLog, keep the newest 50 entries and 30 days).
- Device: name, registration state (DeviceRepository fake).
- Recovery: killed or crash markers and the detected brand (boot state from Prompt 8, OEM steps from OB-06 content, a single OemGuideRepository shared by both).

BUILD
1. Settings (S-50) with NfTabHero and NfListRow groups, a "Permission missing" banner when VPN or notification permission is gone, then the sub-screens:
   S-51 region (radio cards with live ping; selecting while connected shows "Switching region will reconnect you briefly." with Switch and Cancel; the fake plays the amber reconnecting glow for about 3 s, then bonded; F8),
   S-52 failure mode (two radio cards, Keep me online default, Strict privacy with a one-line consequence; calls setFailMode),
   S-53 keep running (reuses the OB-06 content), S-54 appearance and language (System, Dark, Light preview chips; English now, Hindi and Telugu keys reserved), S-55 privacy and telemetry (opt-in switch plus a What is shared sheet), S-56 device and account (Remove this device behind a destructive dialog; propose the after-removal behaviour in the plan and record it in an ADR), S-57 about (version, licences through LicenseRegistry in a styled screen, privacy link, support code lookup).
   Placeholder row for per-app routing is hidden behind a false flag (D6). Offer "Reconnect on restart" once, after the first successful session (D3).
2. Error center (S-60) and detail (S-61): list rows with a severity dot plus word, empty state "No problems", detail with plain explanation, the support code chip and the same actions as the live surface. Write every ErrorEvent that reaches the presenter into ErrorLog.
3. Blocking (S-70) and Security (S-71) overlays: wrap with PopScope(canPop: false) so Back is disabled; always offer Close or Disconnect; SEC-001 never auto-retries and its glow never animates, even with reduce motion off.

   PopScope(
     canPop: false,   // Blocking and Security screens: system Back is disabled (NAV 2.5)
     child: NfFullScreenError(presentation: present(failure, l10n), onClose: disconnectAndClose),
   );

4. Recovery (S-72, /recovery/:kind): killed (SYS-001) with brand steps and Open battery settings, crash (SYS-002) with Send diagnostics and Continue. Shown once per marker by redirect.
5. Notification entry points (F11). The real notification arrives in Prompt 15; here build the content model and the router that maps each tap to its route, and test it with fake intents.

   final notificationRoutes = <NotificationKind, String Function(NotificationPayload)>{
     NotificationKind.foreground:    (_) => '/home',
     NotificationKind.linkLost:      (_) => '/links',
     NotificationKind.anotherVpn:    (_) => '/home?banner=VPN-002',
     NotificationKind.budgetReached: (p) => '/links/${p.linkId}',
     NotificationKind.serviceKilled: (_) => '/recovery/killed',
   };

6. Deep links: netfuse:// mirrors every route; an unknown link opens /home (NAV 2.3).
7. Debug-only: tapping the version five times in About opens the error gallery (P6). Compiled out of release builds.

SCOPE FENCE
features/settings, features/errors (error center, recovery, overlays), ErrorLog Drift table, notification router and content model, router entries, l10n keys, tests.

ACCEPTANCE CRITERIA
- All NAV 2.3 redirect and deep-link rows pass as tests, including unknown deep link to /home and unknown link id to /links with a toast.
- Blocking and Security overlays: system Back does nothing; Close or Disconnect works; SEC-001 never retries (fake clock) and the glow is static.
- Error center: after the P6 gallery runs, ErrorLog has one row per code; retention drops the 51st entry.
- Settings journeys: change theme (300 ms cross-fade), failure mode, switch region while connected (F8), remove device, then the after-removal route recorded in the ADR.
- Recovery journeys: P7 with the killed flag shows brand steps; crash marker shows SYS-002 once.
- Release build search: the debug gallery entry point is absent (grep the release bundle or a build-mode test).

VERIFY
/nf-verify, then /nf-ref-compare for the Settings hero and the blocking screen's coral glow against REF-D1 (Heart: red glow card). Commit: feat(settings): S-50 to S-57, error center, recovery and notification routes
````

**You should end with:** every screen in NAV section 3 exists on the fake service. Run Appendix A.

### Prompt 14: Gate A, prototype QA and redesign pass

This is the quality gate for everything the user can see. Nothing real is wired until it passes. Drag all four reference PNGs and the logo into the chat.

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then execute. Use /nf-verify, /nf-ref-compare, /nf-journey and /nf-design-review.

ROLE
QA lead and design lead for the NetFuse prototype. You do not add features. You prove every screen and flow works on the fake service, judge the design against the references like a strict reviewer, and redesign what falls short.

RESOURCES TO EXPLORE
[NAV] BASE\04-ia-navigation-and-prototype.md : 3 (screen inventory and states), 6 (state matrix), 8 (adaptive layout), 9.4 (P1 to P7), 9.6 (review checklist), 10.3 (definition of done)
[FLOW] BASE\03-user-flow-and-onboarding.md : 4 (onboarding rules), 5 (F1 to F11), 6.2 (copy), 8 (metrics)
[DS] BASE\02-design-system.md : 1.5 and 2 (principles), 6 (accessibility), 7.4 (performance), 8 (governance)
[PALETTE] BASE\README (1).md : 10 (contrast), 11 (do and don't)
[REF-L1] 7e7a5127b7a223336873367a6af76709.png, [REF-L2] 303e3f39192cca17413bebd344f2dc3e.png, [REF-D1] 435c97e1adfad1ca05e6affed7a407d6.png, [REF-D2] a6468f9e5c01d0c671e87938944fa989.png, [LOGO] logo.png (all in BASE)
Also docs/DESIGN_CONTRACT.md, docs/CONFLICTS.md, docs/PROGRESS.md and every docs/evidence/ folder so far.

TASKS
1. Coverage matrix: docs/GATE_A_COVERAGE.md listing every screen state in NAV 3, every phase in NAV 6, every code in FLOW 6.2 and every NF-xx component, each with its golden path and journey id. Write a script that fails when any row has no golden or journey. Show zero gaps.
2. Run P1 to P7 and F1 to F11 as /nf-journey tests on nf_393 (dark and light) and nf_360 (dark). Fix FEATURE defects at the root.
3. Reference fidelity board. For Home (idle, bonded, degraded, failed), Links, Usage and Settings capture dark and light and build sheets against the matching reference regions with /nf-ref-compare. Measure, list differences above 10 percent, fix them, recapture. Output docs/evidence/gate-a/refboard/.
4. "Not generated" audit, mechanical part. Write test/lint/purge_list_test.dart that fails on: stock Material widgets in render trees (ElevatedButton, TextButton, Card, ListTile, AppBar, NavigationBar, default Switch, Slider, TabBar, Chip), raw Color(0x...), Colors.*, raw Duration literals and TextStyle without a token outside core/theme, and any string literal inside a Text widget in features/. Report the count before and after.
5. Copy audit: a script reads the ARB file and checks FLOW 6.2 rules (titles 3 to 6 words, with the recorded CONFLICTS exception; messages one or two sentences; no word Exception, null, stack, path, multipath or quota outside SRV-004). Show the output.
6. Accessibility. Run the Flutter tap-target, labelled-target and contrast guidelines on every screen golden. Write the colour-blind simulator below and run it on Home in all 8 glow states, the link cards and the charts; confirm state is still readable from the icon and word. Write docs/a11y/talkback_script.md (steps for P1, P2, P3 that I will run on my phone with TalkBack) and wait for my results.
7. Adaptive: widget tests at 360 dp, 393 dp, 600 dp (navigation rail), 840 dp (two panes), landscape phone and text scale 2.0 for Home, Links and Usage.
8. Performance, honestly. On the emulator capture indicative numbers only. Give me the exact commands to run on my phone and record the results when I paste them: flutter run --profile -d <phone> --flavor prototype --trace-startup (cold start to first frame under 1.2 s) and a DevTools timeline during connect and during a chart scrub (60 fps target). Mark every performance claim UNVERIFIED until then.
9. Design review in a fresh conversation. Ask me to open Appendix A. Do not grade your own work. When I paste its report, fix everything that scored 0 or 1 using Appendix B and re-run the gate.
10. Write docs/GATE_A_REPORT.md: results table, evidence links, open issues, UNVERIFIED list, and a one-page "what changed since the references" summary that shows where NetFuse deliberately differs (domain, copy, tokens, link glyphs, glow per state).
11. UI freeze: after Gate A, visible changes only through Appendix B fixes. Tag: gate-a.

SCOPE FENCE
test/, integration_test/, tools/, docs/, and fixes inside app/lib that the gate demands. No new features, no new dependencies except dev-only test helpers.

ACCEPTANCE CRITERIA
- Coverage script reports zero gaps.
- All journeys PASS in dark and light; no overflow at 360 dp or text scale 2.0.
- purge_list_test passes with zero violations (or each exception is listed with a reason).
- Reference board exists for Home, Links, Usage and Settings in both themes with measured differences all under 10 percent or explained.
- Appendix A report: every screen group at 17 of 20 or higher and no zero in any category.
- No raw error text anywhere (the P6 gallery walk).
- I have signed off in writing (see HUMAN SIGN-OFF).

FILES

=== tools/cvd_sim.py ===
"""Approximate colour-blindness simulation (Machado 2009, severity 1.0) for review screenshots."""
import sys, numpy as np
from PIL import Image
M = {
  "protanopia":   np.array([[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]]),
  "deuteranopia": np.array([[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]]),
}
def to_lin(c):  c = c / 255.0; return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
def to_srgb(c): c = np.clip(c, 0, 1); return (np.where(c <= 0.0031308, c * 12.92, 1.055 * (c ** (1 / 2.4)) - 0.055) * 255).astype(np.uint8)
def simulate(src, kind, dst):
    a = np.asarray(Image.open(src).convert("RGB"), dtype=np.float64)
    Image.fromarray(to_srgb(to_lin(a) @ M[kind].T)).save(dst)
if __name__ == "__main__":
    simulate(sys.argv[1], sys.argv[2], sys.argv[3])   # python tools/cvd_sim.py in.png protanopia out.png

HUMAN SIGN-OFF (I do this, you wait)
1. I open the prototype on my phone in dark and light and walk P1 to P3.
2. I read every message in the error gallery against FLOW 6.2.
3. I compare the Home screen with REF-D1 and REF-L1 and answer: Does it feel like the same family, and does it feel designed rather than generated?
4. I reply "Gate A approved" or send a list of changes.
````

**You should end with:** a coverage matrix with no gaps, a reference board, a purge-list test, a Gate A report and your sign-off. Do not start Prompt 15 until you have written "Gate A approved".

---

## Part C2: The real stack (Prompts 15 to 20)

**Before you start Part C2:** the UI is frozen. Real behaviour arrives behind the same `BondHostPort` and repositories the screens already use, so the screens do not change. Emulators cannot prove simultaneous Wi-Fi and cellular, `VpnService` behaviour, failover or throughput. Every prompt below that touches networking ends with a DEVICE GATE, and the agent may not call anything verified without your pasted results (Appendix D has a template). Use your strongest model for Prompts 15 to 20. Record your phone's model and Android version in `docs/PROGRESS.md` before Prompt 15.

### Prompt 15: Kotlin core, state machine and real bridge

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then build. Use /nf-bridge for every bridge method. End with /nf-verify and /nf-device-gate.

ROLE
Senior Android engineer. You build the Kotlin foreground service, the state machine and the real bridge. Packets are NOT in scope yet: the engine is a simulated stub that moves through phases so the real service lifecycle, notification and persistence can be proven on the phone first.

RESOURCES TO EXPLORE
[ARCH] BASE\README.md : 4.3 (the tunnel lives in a Kotlin service), 7.2 (Pigeon contract), 7.3 (modules), 7.6 (state machine), 9 (connect sequence), 11.2 (failures 12 to 14), 12.4 to 12.6 (typed errors, safety nets), Appendix A (manifest), Appendix B (VPN builder), Appendix C (desired state)
[FLOW] BASE\03-user-flow-and-onboarding.md : 5 F1, F2, F11, 7 (lifecycle edge cases), 6.2 (VPN-001, VPN-002, SYS-001, SYS-002)
[NAV] BASE\04-ia-navigation-and-prototype.md : 2.3 (boot redirects), 5.4 (reattach rules)
Also docs/BRIDGE_GAP_ANALYSIS.md, docs/adr/, app/pigeons/bond_api.dart and the existing Kotlin stub. Use the Android CLI skills and the Developer Knowledge MCP for anything about VpnService or foreground services; do not guess.

BUILD
1. Decisions first (ADRs, read the current Android docs): the foregroundServiceType for a VPN service on your target SDK, the permissions it needs, and how Play policy treats it. Start from the AOSP ToyVpn pattern below and change it only with a recorded reason.

   <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
   <uses-permission android:name="android.permission.FOREGROUND_SERVICE_SPECIAL_USE" />
   <service
       android:name=".vpn.BondVpnService"
       android:permission="android.permission.BIND_VPN_SERVICE"
       android:foregroundServiceType="specialUse"
       android:exported="false">
     <property android:name="android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE" android:value="vpn" />
     <intent-filter><action android:name="android.net.VpnService" /></intent-filter>
   </service>

2. TunnelStateMachine: the ONLY place the phase changes. Encode ARCH 7.6 as data. NAV 2.5 and 5.2 also require Cancel while preparing, finding, securing or reconnecting, which the ARCH diagram does not show: add those edges to Disconnecting, and record the amendment in an ADR and in docs/CONFLICTS.md.

   class TunnelStateMachine(private val publish: (TunnelPhase) -> Unit) {
     private val allowed: Map<TunnelPhase, Set<TunnelPhase>> = mapOf(
       IDLE            to setOf(PREPARING),
       PREPARING       to setOf(DISCOVERING_LINKS, FAILED, DISCONNECTING),
       DISCOVERING_LINKS to setOf(HANDSHAKING, FAILED, DISCONNECTING),
       HANDSHAKING     to setOf(BONDED, SINGLE_PATH, RECONNECTING, FAILED, DISCONNECTING),
       BONDED          to setOf(DEGRADED, RECONNECTING, DISCONNECTING),
       DEGRADED        to setOf(BONDED, SINGLE_PATH, DISCONNECTING),
       SINGLE_PATH     to setOf(BONDED, RECONNECTING, DISCONNECTING),
       RECONNECTING    to setOf(HANDSHAKING, FAILED, DISCONNECTING),
       FAILED          to setOf(IDLE),
       DISCONNECTING   to setOf(IDLE),
     )
     @Volatile var phase: TunnelPhase = IDLE; private set
     @Synchronized fun move(to: TunnelPhase) {
       if (to !in allowed.getValue(phase)) {
         if (BuildConfig.DEBUG) error("Illegal transition $phase -> $to")
         Log.w("NetFuse", "ignored $phase -> $to"); return          // release: log and ignore
       }
       phase = to; publish(to)
     }
   }
   // Use the enum names exactly as Pigeon generates them; adjust the identifiers above.

3. Typed errors and ErrorMapper exactly as ARCH 12.4 (copy only the exception class name, never the message). Add the remaining codes from FLOW 6.2 so every code has a Kotlin type, and unit-test each mapping.
4. BondVpnService: foreground notification (channel, ongoing, a Disconnect action that stops the service without opening the app), VPN permission check through the bridge (prepare()), a no-packet TUN is allowed only in this prompt, onRevoke emits VPN-002, onDestroy cleans up. Use ServiceCompat.startForeground with the type from the ADR.
5. DesiredState in DataStore (ARCH Appendix C): desiredConnected, selectedServerId, link roles and budgets. The service reads it at start; Flutter only observes and requests. Optional start on boot behind the D3 setting, off by default.
6. Safety nets: Thread.setDefaultUncaughtExceptionHandler writes a small crash marker (code, timestamp, no payload); on next start the boot state exposes crash and killed flags (killed = desiredConnected is true but the service is absent).
7. Bridge implementation of every HostApi method and the two EventChannel streams (snapshot every 500 ms while visible, errors immediately). Every HostApi call is wrapped so failures return typed errors and never throw raw platform exceptions into Dart.
8. SimulatedEngine: plays the same phase script as FakeBondHostApi (idle, preparing, discoveringLinks, handshaking, bonded) with realistic timings, driven through TunnelStateMachine, so the UI can be tested against the REAL service lifecycle. It is replaced in Prompts 16 to 19.
9. Flutter side: RealBondHostApi implements BondHostPort using the generated API and the EventChannel; wire the device flavour; keep prototype on the fake. Add a debug banner "SIMULATED ENGINE" in the device flavour until Prompt 18.
10. NotificationBuilder produces the five F11 notifications from the Prompt 13 content model and PendingIntents with netfuse:// deep links.

SCOPE FENCE
app/android, app/pigeons, app/lib/data/bridge (real adapter), docs/adr, docs/device. No UI changes. No sockets, no encryption, no networking.

ACCEPTANCE CRITERIA
- JUnit: every legal transition passes, every illegal one is rejected (parameterised over the full phase matrix); ErrorMapper maps each exception class to its code and never copies a message; crash marker is written and read.
- Pigeon regenerates with no diff; flutter analyze, flutter test and gradlew test are green; the prototype flavour still passes Gate A tests.
- DEVICE GATE (via /nf-device-gate, docs/device/15.md) with expected results:
  1. Install the device flavour. Tap Connect: the system VPN dialog appears once; grant it; phases advance in the UI and the notification shows.
  2. Swipe the app away: the notification stays; reopen: the UI re-attaches within 500 ms to the live phase.
  3. Tap Disconnect in the notification: the service stops without opening the app; the UI shows idle.
  4. adb shell am force-stop <applicationId> while connected, then reopen: /recovery/killed appears (SYS-001) with brand steps.
  5. Start another VPN app while connected: VPN-002 banner and notification appear.
  6. Reboot with and without "Reconnect on restart": behaviour matches FLOW 7.
  Record PASS, FAIL or BLOCKED per step with logs.

VERIFY
/nf-verify, then /nf-device-gate. Commit: feat(core): Kotlin service, state machine and real bridge (simulated engine)
````

**You should end with:** the real service lifecycle proven on your phone with a simulated engine and the screens unchanged.

### Prompt 16: Link discovery and the Phase 0 spikes

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then build. Use /nf-bridge for new bridge methods. End with /nf-verify and /nf-device-gate.

ROLE
Android networking engineer. You make links real and you answer the Phase 0 questions with evidence, because everything after this depends on the answers.

RESOURCES TO EXPLORE
[ARCH] BASE\README.md : 2 (reality check), 7.3 (NetworkOrchestrator, LinkRegistry, HealthMonitor), 7.4 (the per-transport table and code), 11.2 (failures 1 to 4, 18 to 20), 17 (Phase 0 spikes a to e), 18 (R1, R13), 20 (open questions 1, 3)
[FLOW] BASE\03-user-flow-and-onboarding.md : OB-07, F5, F6, 6.2 (NET-001 to NET-003, USB-001, BT-001), 7 (captive portal)
[NAV] BASE\04-ia-navigation-and-prototype.md : 1.3 (Link fields), 4.3
Also the existing Kotlin core, docs/adr/ and docs/CONFLICTS.md.

BUILD
1. NetworkOrchestrator: one NetworkCallback per transport (Wi-Fi, cellular, Ethernet, Bluetooth). Keep cellular alive with requestNetwork, create and destroy Path objects in LinkRegistry as networks appear and vanish, and handle onAvailable, onLost, onCapabilitiesChanged and onLinkPropertiesChanged. Treat NET_CAPABILITY_VALIDATED as the signal for "has internet"; an unvalidated Wi-Fi becomes the blocked state with the sign-in action.

   val cellularReq = NetworkRequest.Builder()
       .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
       .addTransportType(NetworkCapabilities.TRANSPORT_CELLULAR)
       .build()
   cm.requestNetwork(cellularReq, cellularCallback)       // keeps it up while Wi-Fi is the default

   fun openPathSocket(network: Network, server: InetSocketAddress): DatagramSocket =
       DatagramSocket().also { s ->
           vpnService.protect(s)       // never loop tunnel traffic into our own TUN
           network.bindSocket(s)       // pin to exactly this link
           s.connect(server)
       }

2. LinkRegistry maps Path state to the bridge's LinkSnapshot (id, transport, role, state ready/probing/lost/blocked, rates, rtt, loss, bytesUsedToday). Persist link roles and budgets in DataStore. Enforce budgets in the registry (the Prompt 11 budget bar then reflects real numbers).
3. setUnderlyingNetworks with the active networks whenever the set changes (so Android reports metered and validated state correctly).
4. Bridge methods: testLink(linkId) returning RTT and a plain result, openCaptivePortal(linkId), a capability flag simultaneousWifiCellular reported by the actual spike, and real LinkHistory (60 minute rolling in memory, 24 h usage rollups into Drift through the existing repository).
5. A tiny Go UDP echo server (server/cmd/echo/main.go) so the spikes have a counterpart:

   // server/cmd/echo/main.go: replies with "<src-addr> <payload>" so the client can see which link reached it.
   func main() {
       pc, err := net.ListenPacket("udp", ":9000"); if err != nil { log.Fatal(err) }
       buf := make([]byte, 1500)
       for { n, a, err := pc.ReadFrom(buf); if err != nil { continue }
             pc.WriteTo([]byte(a.String()+" "+string(buf[:n])), a) }
   }

6. Phase 0 spike harness inside the device flavour (a hidden screen, debug only): open two bound UDP sockets (Wi-Fi and cellular), send numbered packets to the echo server for 60 s each, log round-trip time and loss per link, and show the echo's observed source address so the two public IPs are visibly different.
7. Write docs/spikes/phase0.md with one section per ARCH 17 spike (a to e): question, method, result, go or no-go, and the minSdk decision (ARCH open question 1) as an ADR once the results are in.

SCOPE FENCE
app/android (net, registry), bridge additions, server/cmd/echo, docs/spikes, docs/adr, tests. No UI redesign: the existing screens now show real links.

ACCEPTANCE CRITERIA
- JUnit with fakes: path created and removed on callbacks, unvalidated Wi-Fi becomes blocked, budgets demote a link at 100 percent.
- With the device flavour on your phone, the Links tab shows your real Wi-Fi and, with mobile data on, your real mobile connection, with live rates and RTT.
- DEVICE GATE (docs/device/16.md):
  1. Wi-Fi on and mobile data on: both appear as ready within 3 s; the spike shows two different public source addresses at the echo server.
  2. Both sockets receive for 60 s at the same time (spike a, b).
  3. Turn Wi-Fi off: the card goes to lost within 1 s, the other keeps working; turn it back on and it returns.
  4. Connect to a captive-portal or unvalidated Wi-Fi if one is available: blocked with Sign in required (NET-003).
  5. USB Ethernet adapter, if you own one: appears as a link or not (spike c); Bluetooth PAN (spike d); a relay phone over USB tethering (open question 3). Record each as supported, partial or unsupported with the adapter or device model.
  Spike (e), the Glorytun baseline, is a server-side task: list the exact commands for me to run, do not run them yourself.

VERIFY
/nf-verify, then /nf-device-gate. Update the ARCH risk register status in docs/PROGRESS.md (R1, R13). Commit: feat(net): link discovery, registry and Phase 0 spikes
````

**You should end with:** a Phase 0 report with a go or no-go per link type, decided by your phone.

### Prompt 17: Go control plane and the real API client

This prompt touches `server/` and the Dart data layer, so it can run in a second conversation beside Prompt 16 if you keep the scope fences.

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then build. End with /nf-verify.

ROLE
Backend engineer (Go) and Flutter data-layer engineer. You build the control plane exactly as the architecture describes and replace the fake repositories with real ones. The data plane is NOT in scope.

RESOURCES TO EXPLORE
[ARCH] BASE\README.md : 4.2 (who owns what), 5 (technology decisions), 8.1 and 8.2 (planes and the /v1 API), 8.5 (deployment), 12.3 (error pipeline), 13 (security and privacy), 14 (legal), 15 (server observability), 16 (testing)
[FLOW] BASE\03-user-flow-and-onboarding.md : OB-09, F8, F10 (device and account), 6.2 (SRV-001 to SRV-004), 9 (D1: device-only registration by default)
[NAV] BASE\04-ia-navigation-and-prototype.md : 1.3 (Server, Settings, Session rows), 9.5 (repositories behind ports)
Also docs/adr/0001-decisions.md, docs/BRIDGE_GAP_ANALYSIS.md, the repository ports and fakes from Prompts 9 and 12, and the Go version reported by go version (adapt the snippets below to it).

BUILD (server/)
1. cmd/api with the stdlib router. Endpoints from ARCH 8.2: POST /v1/devices, POST /v1/auth/refresh, GET /v1/servers, POST /v1/sessions, POST /v1/sessions/{id}/rekey, DELETE /v1/sessions/{id}, GET /v1/config, POST /v1/telemetry, GET /healthz, GET /metrics (not public). Write the OpenAPI document first (server/openapi.yaml) and generate or hand-write handlers to match it.
2. One error shape everywhere, with stable codes the client can map without parsing text (SRV-001 to SRV-004, SEC-001 for rejected handshakes):

   type apiError struct {
       Code       string            `json:"code"`
       Retryable  bool              `json:"retryable"`
       RetryAfter *int              `json:"retryAfterSec"`
       Context    map[string]string `json:"context,omitempty"`   // redacted, structured
   }
   func writeErr(w http.ResponseWriter, status int, e apiError) {
       w.Header().Set("Content-Type", "application/json")
       w.WriteHeader(status)
       _ = json.NewEncoder(w).Encode(map[string]any{"error": e})
   }

3. Session creation: X25519 key agreement inside the authenticated HTTPS call, HKDF to separate client-to-server and server-to-client keys. No custom primitives. Verify the HKDF API in your Go version (crypto/hkdf exists in recent releases; otherwise golang.org/x/crypto/hkdf).

   curve := ecdh.X25519()
   serverPriv, _ := curve.GenerateKey(rand.Reader)
   clientPub, err := curve.NewPublicKey(req.ClientPublicKey)       // 32 bytes, reject anything else
   if err != nil { writeErr(w, 400, apiError{Code: "SEC-001"}); return }
   shared, _ := serverPriv.ECDH(clientPub)
   salt := append(append([]byte{}, req.ClientPublicKey...), serverPriv.PublicKey().Bytes()...)
   okm, _ := hkdf.Key(sha256.New, shared, salt, "netfuse v1 keys", 64)
   c2s, s2c := okm[:32], okm[32:]                                    // separate keys per direction
   // Response: server public key, sessionId, inner IP, MTU (start 1280), data-plane endpoints, expiry. Never log keys.

4. Device registration with short-lived access tokens (15 minutes) and rotating refresh tokens; revoke on DELETE. Storage: SQLite for the MVP behind an interface so Postgres can follow (ARCH 5). Per-device rate limits and a plan quota that produces SRV-004 with quotaResetAt in the context.
5. Development-only test knobs, compiled in only when NF_DEV=1: header X-NF-Force-Error: <code> makes any endpoint fail with that code (used by Gate B to reach every error on the real stack), and NF_QUOTA_MB sets a tiny quota.
6. Security basics: TLS 1.3 in production (Caddy in front, infra/docker-compose.yml), no payload or destination logging, session ids hashed in logs, JSON logs, Prometheus metrics, graceful shutdown, drain mode.
7. Tests: table-driven handler tests, contract tests that validate every response against openapi.yaml, go vet, go test -race.

BUILD (Flutter and bridge)
8. Decide and record in an ADR who holds secrets. Recommended: Kotlin owns the refresh token in Keystore-backed storage (check the current Android recommendation for the storage library, because older helper libraries have been deprecated) and performs session calls; Dart obtains a short-lived access token through a bridge method when it needs one and never persists it.
9. Real repositories behind the existing ports: ServerRepository (GET /v1/servers, client-side RTT by timing a request to each region's probe address, refresh every 60 s, cached fallback), DeviceRepository (registration, removal), config and telemetry (opt-in only; analytics objects are not constructed before consent).
10. Dio client with ONE place that turns every transport or API problem into an AppFailure, so no screen ever sees an exception:

   class ApiErrorInterceptor extends Interceptor {
     @override
     void onError(DioException e, ErrorInterceptorHandler handler) =>
         handler.reject(DioException(requestOptions: e.requestOptions, error: mapDioError(e), type: e.type));
   }
   AppFailure mapDioError(DioException e) {
     final body = e.response?.data;
     final code = (body is Map && body['error'] is Map) ? body['error']['code'] as String? : null;
     if (code != null) return failureFromCode(code, context: (body as Map)['error']['context']);
     return switch (e.type) {
       DioExceptionType.connectionTimeout ||
       DioExceptionType.sendTimeout ||
       DioExceptionType.receiveTimeout ||
       DioExceptionType.connectionError => const ServerUnreachable(),   // SRV-001
       _ => const UnknownFailure(),                                     // GEN-000
     };
   }
   // 401 handling: a QueuedInterceptor refreshes once, retries once, then maps to SRV-002.

11. Cleartext HTTP is allowed only in debug builds through a debug-only network security config, so a phone on your LAN can reach a dev server. Release builds require TLS.

SCOPE FENCE
server/ (cmd/api, internal/store, internal/session), infra/, app/lib/data (repositories, API client), bridge additions through /nf-bridge, docs/adr. No UDP data plane, no packet code.

ACCEPTANCE CRITERIA
- go vet and go test -race are green; every response validates against openapi.yaml.
- A Go test proves the client and server derive the same two keys from a shared test vector, and that a malformed public key yields SEC-001.
- With NF_DEV=1, each X-NF-Force-Error code reaches the Flutter app as the correct AppFailure and presentation (test through a mock HTTP adapter, then once for real).
- Local E2E: docker compose up for the API; the device flavour registers, lists regions with live RTT, and creates a session (keys derived on both sides, log lines show hashed ids only).
- Token expiry: after 15 minutes of fake clock, a request refreshes silently; a revoked refresh token yields SRV-002 and the sign-in sheet.
- No secrets in Dart storage (grep and a test), no payload logging (log-capture test).

VERIFY
/nf-verify. Write docs/server.md (how to run, deploy, rotate, drain). Commit: feat(server): control plane, API client and real repositories
````

**You should end with:** a working control plane, real region ping and a request path that turns every failure into a friendly screen.

### Prompt 18: Data plane, single path

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then build. End with /nf-verify and /nf-device-gate.

ROLE
Network protocol engineer (Go and Kotlin). You write the wire protocol, the server data plane and the client tunnel engine for ONE path, so a real phone browses the real internet through your VPS. Multipath comes in Prompt 19.

RESOURCES TO EXPLORE
[ARCH] BASE\README.md : 5 (transport decision record, crypto), 7.3 and 7.5 (engine and packet flow), 8.3 (outer packet), 8.4 (server pipeline and host setup), 9 (connect flow), 10.3 and 10.4, 13 (threat model), 16 (testing), 17 (Phase 1 gate), Appendix B (VPN builder)
[FLOW] BASE\03-user-flow-and-onboarding.md : OB-10, OB-11, 6.2 (SEC-001, SRV-001)
Also docs/spikes/phase0.md (results decide which transports work), the control-plane session keys from Prompt 17, and the Kotlin service from Prompt 15.

BUILD
1. proto/PROTOCOL.md and proto/vectors.json FIRST. All multi-byte fields are big-endian. The 20 byte header is the AEAD associated data:

   offset 0  Ver (1)   1 Type (1)   2 PathID (1)   3 Reserved (1)
   offset 4  SessionID (8)          12 PacketNumber (8)        then ciphertext + 16 byte tag
   Types: DATA, PROBE, PROBE_ACK, CONTROL, CLOSE.
   Cipher: ChaCha20-Poly1305. Keys are per direction (from Prompt 17), so the 12 byte nonce is 4 zero bytes followed by the packet number. Packet numbers start at 1 and never repeat within a key.

   Go generates the vectors (key, header, plaintext, expected ciphertext and tag). Kotlin and Go tests both load proto/vectors.json.

2. Client crypto library decision (ADR). Verify on your minSdk test device which ChaCha20-Poly1305 and X25519 implementations exist in the platform; otherwise choose an audited library (Tink, BouncyCastle or a libsodium binding), check its licence, and record the choice. No custom primitives. The same vectors must pass on the device, not only on the JVM.
3. Go data plane (cmd/bondd): UDP read loop, parse header, session lookup by SessionID (not by source IP, so roaming works), replay check, decrypt, write to TUN, Linux NAT, return path encrypts and sends to the last authenticated source address. Unauthenticated packets are dropped silently. Replay window shared per session; check read-only before decrypting and mark only after the tag verifies:

   type replayWindow struct{ max, bits uint64 }                 // 64 packet window; widen for production
   func (w *replayWindow) Seen(pn uint64) bool {
       if pn > w.max { return false }
       off := w.max - pn
       return off >= 64 || w.bits&(1<<off) != 0
   }
   func (w *replayWindow) Mark(pn uint64) {
       if pn > w.max { if s := pn - w.max; s >= 64 { w.bits = 0 } else { w.bits <<= s }; w.max = pn }
       w.bits |= 1 << (w.max - pn)
   }

4. TUN and NAT: choose the TUN library by ADR (check licences). Host setup script infra/bondd-host.sh with the safe defaults from ARCH 8.4 (forwarding, MASQUERADE, and egress rules so tunnel clients cannot reach the server's private network, the cloud metadata address or outbound SMTP):

   sysctl -w net.ipv4.ip_forward=1
   iptables -t nat -A POSTROUTING -s 10.8.0.0/16 -o eth0 -j MASQUERADE
   iptables -A FORWARD -s 10.8.0.0/16 -d 10.0.0.0/8     -j DROP
   iptables -A FORWARD -s 10.8.0.0/16 -d 169.254.0.0/16 -j DROP
   iptables -A FORWARD -s 10.8.0.0/16 -p tcp --dport 25 -j DROP
   // Prefer nftables in production. Add a DNS resolver at the tunnel gateway and per-session rate limits.

5. Kotlin TunnelEngine for one path: the VPN builder from ARCH Appendix B (addRoute for 0.0.0.0/0 and ::/0, DNS at the tunnel resolver, MTU 1280, blocking mode), a TUN reader thread (pooled direct buffers, no per-packet allocation, no logging in the loop), one receiver thread, the framing below, and SessionManager doing POST /v1/sessions then key derivation.

   const val HEADER_LEN = 20
   fun writeHeader(b: ByteBuffer, type: Byte, pathId: Byte, sessionId: Long, packetNumber: Long) {
       b.put(1); b.put(type); b.put(pathId); b.put(0)     // ver, type, path, reserved (ByteBuffer is big-endian)
       b.putLong(sessionId); b.putLong(packetNumber)
   }
   // AEAD associated data is exactly these 20 bytes. Crypto objects are per thread.

6. IPv6 decision (ADR): capture ::/0 into the tunnel and either tunnel it or drop it. Never leak. If you drop it, say so as a known limitation in docs/KNOWN_LIMITATIONS.md.
7. Engine states drive the real state machine: preparing, discoveringLinks, handshaking, then SINGLE_PATH after the first PROBE_ACK (BONDED needs two paths, Prompt 19). A crypto failure produces SEC-001, stops, and never retries by itself. Remove the SIMULATED ENGINE banner only when this works on the device.
8. Self-test (OB-10, S-40) becomes real for one link: server reachable, MTU, DNS through the tunnel, IPv6 leak status.

SCOPE FENCE
proto/, server/cmd/bondd, server/internal/{proto,session,reorder-stub,nat}, infra/, app/android tunnel and session packages, docs/adr, docs/device. No scheduler, no second path.

ACCEPTANCE CRITERIA
- Both Go and Kotlin pass every vector in proto/vectors.json; tampering with any header byte or the tag fails authentication on both sides; replaying a packet is dropped (tests).
- Go fuzz test for the packet parser runs for 60 s without a panic; go test -race green; gradlew test green.
- DEVICE GATE (docs/device/18.md), with the VPS running bondd and the API:
  1. Connect from the app: phase goes through the real steps to ONE LINK; the app shows no simulated banner.
  2. Open a "what is my IP" site: it shows the VPS address, not your carrier or Wi-Fi address. Browse three ordinary sites and play a video.
  3. Run a throughput test through the tunnel (browser speed test, or iperf3 if you have a phone client) and record the numbers next to the same test without the tunnel.
  4. Swipe the app away: tunnel and notification stay; toggle airplane mode and back: reconnects with backoff (no reboot).
  5. Start the API with NF_DEV=1 and a deliberately wrong server key: SEC-001 full-screen security warning appears, no auto-retry, a way out is offered.
  6. Self-test shows MTU, DNS and IPv6 results; confirm there is no IPv6 or DNS leak with an external leak test.
  Record PASS, FAIL or BLOCKED with logs.

VERIFY
/nf-verify, then /nf-device-gate. Commit: feat(tunnel): protocol, bondd and single-path engine
````

**You should end with:** your phone browsing through your own server, proven by evidence you pasted.

### Prompt 19: Multipath and Smart mode

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then build. End with /nf-verify and /nf-device-gate.

ROLE
Network engineer finishing the product's reason to exist: several links, one connection, and an honest decision about when bonding actually helps.

RESOURCES TO EXPLORE
[ARCH] BASE\README.md : 2 (what bonding can and cannot do), 7.5, 8.3, 10 (all: roles, scheduler evolution, rate estimation, reorder buffer, Smart mode), 11 (fallback ladder and failure catalogue), 16 (lab commands and chaos checklist), 17 (Phase 2 and Phase 4 gates), 19 (success metrics)
[FLOW] BASE\03-user-flow-and-onboarding.md : F1, F4, F5, 6.2 (PERF-001, SRV-001, SRV-003)
[NAV] BASE\04-ia-navigation-and-prototype.md : 5.4, 6 (phases bonded, degraded, singlePath, reconnecting)
Also docs/spikes/phase0.md and the engine from Prompt 18.

BUILD
1. HealthMonitor: PROBE and PROBE_ACK per path carrying timestamps and receive counters; compute RTT, jitter, loss and an EWMA delivery-rate estimate; mark a path unhealthy after 3 missed probes, with an interval short enough to detect loss in under 1 s (record the numbers in an ADR); probe upward periodically.
2. Scheduler v1 weighted round robin by measured rate, then v2 earliest-completion-first behind the same interface. Respect roles (Aggregate, Backup only, Disabled), budgets, queue caps and the unmetered-first policy. Keep v1 selectable by a remote config flag so a bad scheduler can be turned off.

   fun choose(paths: List<Path>, len: Int): Path? =
       paths.filter { it.state == READY && it.role != DISABLED && it.budgetOk && it.queueBytes < it.queueCap }
            .ifEmpty { paths.filter { it.role == BACKUP_ONLY && it.state == READY } }
            .minByOrNull { p ->                                    // seconds until this packet would be delivered
                (p.queueBytes + len) * 8.0 / maxOf(p.estRateBps, 1.0) + p.rttMs / 2000.0
            }

3. Reorder buffer on both ends. Release timeout is adaptive: about the largest RTT difference between active paths plus jitter, capped (start at 150 ms). A packet that misses the window is dropped and counted as a late drop (a health metric: if it climbs, demote the slow path). Run a 10 ms tick so held packets release even when no new packet arrives.

   class ReorderBuffer(private val deliver: (Packet) -> Unit, @Volatile var timeoutMs: Long) {
     private var next = 1L
     private val held = java.util.TreeMap<Long, Held>()
     var lateDrops = 0L; private set
     fun onPacket(p: Packet, nowMs: Long) { if (p.number < next) { lateDrops++; return }; held[p.number] = Held(p, nowMs); drain(nowMs) }
     fun tick(nowMs: Long) = drain(nowMs)
     private fun drain(nowMs: Long) {
       while (true) {
         val e = held.firstEntry() ?: return
         if (e.key == next || nowMs - e.value.arrivedMs >= timeoutMs) { next = e.key + 1; held.remove(e.key); deliver(e.value.packet) } else return
       }
     }
   }

4. Server side (Go): per-session multipath, learn each path's latest authenticated source address, return-path scheduler with the same interface, reorder buffer, and the replay window shared across paths so a duplicated packet is dropped.
5. State machine and UI behaviour: first PROBE_ACK on one path gives SINGLE_PATH; a second healthy path gives BONDED; an unhealthy path gives DEGRADED; recovery returns to BONDED; last path lost gives RECONNECTING with exponential backoff and jitter, then the next region (SRV-001 banner, SRV-003 toast), then the Blocking screen if exhausted. Fail mode (keep online or strict) applies at the end of the ladder.

   fun backoffMs(attempt: Int): Long {
     val cap = minOf(30_000L, 500L shl attempt.coerceAtMost(6))
     return cap / 2 + Random.nextLong(cap / 2 + 1)          // equal jitter
   }

6. Smart mode (ARCH 10.5): every 30 to 60 s and on path changes, compare recent bonded goodput and tail latency with the best single path. Bond only if the gain is at least 10 percent and tail latency is not clearly worse; otherwise switch to best-single, set strategy and strategyReason, and emit PERF-001. Design how "best single" is measured while bonded (short trial windows are one option) and record it in an ADR. Force bonding pauses Smart mode for 10 minutes through a bridge call.

   fun shouldBond(b: Window, best: Window, tailTolerance: Double = 1.25): Boolean =
       b.goodputMbps >= best.goodputMbps * 1.10 && b.p95RttMs <= best.p95RttMs * tailTolerance   // tolerance: tune and record

7. Rekey: new keys through POST /v1/sessions/{id}/rekey every N minutes or N GB (values from GET /v1/config), with no packet loss at the switch (accept both key epochs briefly) and a test vector for it.
8. Real data everywhere: link cards, tiles, charts, the Why this mode sheet, per-link usage and budgets now come from the real engine. The prototype flavour and its fake stay for UI tests.
9. Lab notes in docs/lab.md: how to emulate loss, delay and a bandwidth cap per path (ARCH 16). Per-path shaping needs a lab router or a host with two uplinks; if you do not have one, say so, use two real networks, record the conditions you measured, and mark shaped tests BLOCKED instead of pretending.

   tc qdisc add dev eth1 root netem delay 40ms 10ms loss 1%
   tc qdisc add dev eth2 root tbf rate 20mbit burst 32kbit latency 400ms
   iperf3 -c 10.8.0.1 -P 8 -t 60

SCOPE FENCE
app/android (net, sched, tunnel, session), server/cmd/bondd and internal packages, proto (PACKET types, rekey vectors), bridge additions through /nf-bridge, docs. UI screens only change if a defect appears; use Appendix B for that.

ACCEPTANCE CRITERIA
- Unit and property tests: scheduler never picks a Disabled or over-budget path and prefers the lower completion time; reorder buffer under random loss and reordering never delivers out of order and respects the cap; replay window across paths; backoff stays within bounds; Smart mode decision table.
- Protocol vectors updated and passing on both sides (including rekey).
- DEVICE GATE (docs/device/19.md), recording numbers against ARCH 19:
  1. Wi-Fi and mobile data both on: phase reaches BONDED within 3 s; the Home pill reads BONDED, 2 LINKS.
  2. Many-flow throughput (for example iperf3 -P 8 through the tunnel, or a speed test that opens many connections): at least 1.6 times the best single link when the two links are similar; record both link speeds and the result.
  3. Unequal links: bonded is never worse than the best single link (Smart mode switches and shows PERF-001 with a sensible Why?).
  4. Failover: turn Wi-Fi off during a download; speed dips and recovers; the existing connection survives; banner within 2 s; turn it back on and it returns to BONDED.
  5. Both links off, then on: RECONNECTING, backoff, recovery; with the server stopped: SRV-001, region switch if you have a second region, then the Blocking screen.
  6. 30 minute soak with random Wi-Fi toggling: no crash, no stuck phase.
  7. Battery: 1 hour bonded versus 1 hour on a single link, screen off, and report the percentage difference against the 8 percent per hour target.
  Mark anything you could not measure as BLOCKED or UNVERIFIED.

VERIFY
/nf-verify, then /nf-device-gate. Commit: feat(multipath): scheduler, reorder, probes, failover, Smart mode and rekey
````

**You should end with:** a measured answer to the question the whole product exists for, on your own phone.

### Prompt 20: Gate B, hardening, error coverage on the real stack and release

Drag all four reference PNGs into the chat. The agent will judge real-data screens against them again.

**Paste this:**

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then execute. Use /nf-verify, /nf-device-gate, /nf-journey, /nf-ref-compare and /nf-design-review.

ROLE
Release engineer, security reviewer and QA lead. You prove the whole app works on the real stack, find what breaks, fix it and write down honestly what still does not work.

RESOURCES TO EXPLORE
[ARCH] BASE\README.md : 11 (failure catalogue and fallback ladder), 12.7 (error catalogue), 13 (security and privacy), 14 (legal and store policy), 16 (testing and chaos checklist), 17 (Phases 3 to 5 gates), 18 (risk register), 19 (success metrics), Appendix E (definition of done)
[FLOW] BASE\03-user-flow-and-onboarding.md : 6.2 (all 16 codes), 7 (lifecycle), 8 (flow metrics)
[NAV] BASE\04-ia-navigation-and-prototype.md : 10.3 (definition of done per screen)
[PALETTE] BASE\README (1).md : 10 (contrast), 11
Also docs/GATE_A_REPORT.md, docs/spikes/phase0.md, docs/device/*.md, docs/KNOWN_LIMITATIONS.md and docs/adr/.

TASKS
1. Error coverage on the real stack. For every code in FLOW 6.2, trigger it for real, capture the screen (dark and light) and the log line, and record it in docs/GATE_B_ERROR_MATRIX.md. Use these triggers, or propose a better one in the plan:
   NET-001 airplane mode; NET-002 only one link on; NET-003 unvalidated or captive Wi-Fi; VPN-001 deny the permission (fresh install); VPN-002 start another VPN; SRV-001 stop the server; SRV-002 revoke the refresh token; SRV-003, SRV-004 and GEN-000 through NF_DEV=1 (X-NF-Force-Error and NF_QUOTA_MB); SEC-001 wrong server key; SYS-001 force-stop with desired state on; SYS-002 a debug-only crash trigger on a background thread; PERF-001 unequal links; USB-001 an unsupported adapter; BT-001 a failed Bluetooth PAN.
   Any code that cannot be triggered is a defect in the product or the matrix: fix it or say why it cannot be.
2. UDP-blocked fallback (failure 5). Put paths behind a PathTransport interface. If any of your networks blocks UDP, implement TCP on 443 with length-prefixed frames on the Go side and in Kotlin, with the "compatibility mode" chip. If no network shows UDP blocking, still create the seam, simulate the block on the server with a firewall rule, and either implement the minimal TCP framing or list it in docs/KNOWN_LIMITATIONS.md. Do not claim a feature you did not run.
3. Chaos run from ARCH 16: pull a link every 20 to 60 s, toggle airplane mode, swap Wi-Fi networks, swipe away the app, revoke VPN permission, block UDP, throttle a path to 1 Mbps. Provide a PowerShell loop for the adb parts, run it for 30 minutes and then for a 2 hour soak, and record crashes, stuck phases and battery.

   # chaos-wifi.ps1: toggles Wi-Fi every 20 to 60 s for 30 minutes (works where svc wifi is permitted)
   $end = (Get-Date).AddMinutes(30)
   while ((Get-Date) -lt $end) {
     adb shell svc wifi disable; Start-Sleep (Get-Random -Min 20 -Max 60)
     adb shell svc wifi enable;  Start-Sleep (Get-Random -Min 20 -Max 60)
   }

4. Real-data resilience for the UI. Add fixtures and golden or widget tests for: a 32 character Wi-Fi name, emoji and right-to-left names, a carrier name that is long, 0 Mbps, 999.9 Mbps and 1,200 Mbps, 100 percent loss, negative or missing RTT, 10 links, a link that flaps every second, a snapshot that arrives twice, and a stream that goes silent. Nothing may overflow, jump or show raw error text.
5. Security pass. Run govulncheck ./... and the dependency checks the toolchain provides (flutter pub outdated, Gradle dependency reports), record findings and fix or accept each with a reason. Write docs/THREAT_MODEL.md from ARCH 13. Prove by grep and by a log-capture test that no payloads, destinations, keys or tokens are logged on the phone or the server. Run the packet-parser fuzzers for 10 minutes each. State plainly that an independent review is still needed before any public launch (ARCH 13).
6. Compatibility. Run the unit and integration suites on at least three Android API levels (emulators) and list real-device results separately. Write docs/OEM_GUIDES_NEEDED.md: for each brand in OB-06, the exact real-device screenshots I must supply, because the app must not ship invented steps.
7. Release readiness. R8 and shrinker rules checked against Pigeon and Drift, a release build that passes the Gate A suite, signing configuration with placeholders (never a real key in the repository), versioning, a privacy copy status note (D5 final wording needs legal review), Google Play VPN declaration notes from the current policy (read it, do not recall it), and store copy that never promises 2x speed. Write docs/RELEASE_CHECKLIST.md.
8. Fresh-eyes review of the real-data screens: ask me to run Appendix A on Home, Links, Usage and Settings with live data. Fix what it finds through Appendix B.
9. Final regression: the prototype flavour passes the whole Gate A suite and every golden is unchanged unless a change was approved; the device flavour passes docs/device/15 to 19 again on the final build.
10. Write docs/FINAL_REPORT.md: ARCH Appendix E definition of done as a checklist with evidence; ARCH section 19 success metrics with measured numbers or BLOCKED; the Part 1 and Part 2 prompt ledger; every UNVERIFIED item; the known limitations; next steps. Tag: v0.1.0-beta.

SCOPE FENCE
Tests, tools, infra, docs and the fixes this gate demands. New features are out of scope; anything a feature request would add goes into docs/NEXT.md.

ACCEPTANCE CRITERIA
- docs/GATE_B_ERROR_MATRIX.md has all 16 codes with a real trigger, a screenshot in both themes and a log line (or an honest, argued exception).
- The chaos run and the soak finish with no crash and no stuck phase, or each failure is an Open issue with logs.
- All real-data fixtures pass with no overflow.
- No payload, destination, key or token in any log (test output attached).
- govulncheck and dependency results recorded; release build installed and run on the phone.
- Appendix A on real-data screens scores 17 of 20 or higher per screen group.
- FINAL_REPORT.md is complete and every number in it is either measured or marked BLOCKED or UNVERIFIED.
- I have signed off in writing.

VERIFY
/nf-verify and /nf-device-gate. Commit: chore(release): gate B hardening and v0.1.0-beta
````

**You should end with:** a tagged beta, a final report in which every claim is backed by evidence, and an honest list of what is still open.

---

## Appendices

### Appendix A: Fresh-eyes design and feature review (new conversation)

Open a NEW conversation in Planning mode. Attach the screenshots from `docs/evidence/<step>/` and the four reference PNGs. Replace the bracketed parts. Do not tell this reviewer how the screens were built.

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. This is a review only. Do NOT edit any file.

ROLE
You are a design lead with 20 years of experience shipping consumer hardware companion apps. You are skeptical, specific and unimpressed by polish that hides weak structure. You have not seen the code and must not read it first.

INPUTS
- Screens under review: [STEP, for example Prompt 10 Home] in BASE\docs\evidence\[step]\ (dark and light, 393x852 and 360x640, text scale 1.0 and 2.0).
- References: BASE\435c97e1adfad1ca05e6affed7a407d6.png (REF-D1), BASE\a6468f9e5c01d0c671e87938944fa989.png (REF-D2), BASE\7e7a5127b7a223336873367a6af76709.png (REF-L1), BASE\303e3f39192cca17413bebd344f2dc3e.png (REF-L2), logo BASE\logo.png.
- Specs to judge against: BASE\02-design-system.md (principles 1.5 and 2, components, section 6), BASE\README (1).md (palette and glow rules), BASE\04-ia-navigation-and-prototype.md (state matrix, interaction rows) and BASE\03-user-flow-and-onboarding.md (copy).
- Also run /nf-design-review if the skill is available and follow its rubric.

TASKS
1. Open every image. If you cannot view an image, stop and say so. Do not guess.
2. Score each category 0 (fails), 1 (partial), 2 (matches) with evidence that points to a place on a screenshot: token fidelity; layout and proportion against the reference; typography; depth and glow; state completeness; motion and haptics as specified (from the evidence notes, mark UNVERIFIED if only stills exist); icon and glyph consistency; copy; accessibility; "not templated".
3. Run these tests and report each: squint test (can the connection state be read from the glow and numeral alone?), greyscale test (is hierarchy still clear?), cover-the-logo test (does it look like a specific product or a template?), text scale 2.0 test, realistic-data test (are the numbers plausible and unequal, or round and fake?).
4. Compare each screen with its closest reference and name the principle it keeps or breaks. NetFuse should share the reference family's structure and rhythm, not copy its content, text or typos.
5. Feature review: for each flow shown, list what a user could not do, would misunderstand or could do wrongly, citing FLOW or NAV rows.
6. Output: a score table with a total out of 20 per screen group, the top 5 defects ranked by user impact (each with a concrete fix that cites a reference principle), a list of what is genuinely good (maximum three lines), and a verdict: PASS (17 or more and no zero) or FAIL. No praise padding.
````

### Appendix B: Fix or redesign (same conversation as the build, or a new one)

Use after a failed gate or a failed Appendix A. Paste the reviewer's defect list where indicated.

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Plan first, wait for my approval, then fix.

ROLE
Engineer and designer fixing defects at the root. You do not patch symptoms and you do not loosen tests.

DEFECTS (pasted from the review or the gate)
[paste the table or list]

PROCESS
1. Classify each defect: DESIGN (looks or feels wrong), FEATURE (does not work or misleads), REGRESSION (worked before; find the commit with git log and git bisect if needed).
2. For every DESIGN defect, write a short redesign proposal in the plan: what changes in layout, proportion, depth, type, motion or copy; which reference region and principle it follows (DS 1.5 or P1 to P8; REF image and region); and, if the change is large, two options with a recommendation. Wait for my choice on large changes.
3. For every FEATURE defect, reproduce it first with a failing test or a journey, then fix the cause, then keep the test.
4. Implement. Do not touch files outside the affected feature unless a shared component is the cause; if a shared component changes, list every screen that uses it and re-capture them.
5. Re-run: /nf-verify (whole gate), /nf-ref-compare for the affected screens, and /nf-journey for the affected flows. Update goldens only for intended visual changes, and say which and why.
6. Loop at most 3 times. If defects remain, stop and report them with evidence instead of lowering a threshold.
7. Update docs/PROGRESS.md (Decisions and Open issues) and commit: fix(<area>): <what> (review round N)
````

### Appendix C: Resume after an interruption, quota limit or context loss (new conversation)

````
BASE = C:\Users\pvenk\Downloads\NetFuse
MODE: Planning. Do not change any file until I approve.

ROLE
You are taking over a half-finished step.

TASKS
1. Read docs/PROGRESS.md, docs/SOURCE_MAP.md, docs/BUILD_ORDER.md and the newest folder under docs/evidence/.
2. Run git status, git log --oneline -15 and git diff --stat. Tell me: the last prompt that was completed and committed, whether there is uncommitted work, and which files belong to which prompt.
3. Compare the uncommitted work with the scope fence of the next prompt (I will name it: [PROMPT NUMBER]). Anything outside that fence is suspicious; list it.
4. Propose how to continue: what to keep, what to redo, what to discard. Never discard or reset anything without my written approval.
5. Then wait for my go-ahead and continue the step from where it stopped, with the same acceptance criteria and verification.
````

### Appendix D: Device gate log template

Copy this into the chat after you run a DEVICE GATE, or into `docs/device/<step>.md`. Fill every row; use BLOCKED when you could not run a step and say why.

```
Phone: <model>   Android: <version>   ROM/brand: <e.g. vivo/iQOO>   Build: <git commit>   Flavour: device
Networks during the test: Wi-Fi <band, rough speed>, Mobile <operator, 4G or 5G, rough speed>

| Step | Expected (from the prompt) | Result PASS/FAIL/BLOCKED | Evidence (log lines or screenshot name) | Notes |
| ---- | -------------------------- | ------------------------ | ---------------------------------------- | ----- |
| 1    |                            |                          |                                          |       |

Log capture used: adb logcat -v time -s NetFuse > docs\device\<step>.log
```

Then say: "Record these results in docs/device/<step>.md and docs/PROGRESS.md. Mark each PASS, FAIL or BLOCKED exactly as I reported. Turn every FAIL into an Open issue with the log lines. Do not mark anything verified that I did not run."

### Appendix E: The "does this look generated?" checklist (for you, 5 minutes per screen)

You are the final judge. These are the questions a design lead asks. Any "no" is a defect to send through Appendix B.

1. **Squint test.** Blur your eyes or step back: can you read the connection state from the glow colour and the big number alone?
2. **One focal point.** Is there exactly one bright, saturated thing near the focus, as in the references (one red line on the heart chart, one mint ring on the fitness gauge)?
3. **Depth.** Do dark surfaces rise by getting lighter with a thin top edge, with no drop shadows, and does the next card overlap the glow by a visible 24 dp?
4. **Numbers.** Do digits stay the same width when values change, and are the values believable and uneven (186 Mbps, 18 ms, 0.4 percent) instead of round and fake?
5. **Radii and rhythm.** Do the corner radii differ by purpose (cards, tiles, pills, buttons), and do the gaps follow the 4 dp grid with no stray 13 or 17 dp values?
6. **Stock look.** Any default Material tell: ripple, Roboto, standard switch or slider, rounded rectangle card with a shadow, centred empty layout?
7. **Icons.** One line family, one stroke weight, link glyphs that clearly belong together?
8. **Charts.** Stepped lines for states, smooth areas for flow, a scrubber with caps and a live readout, never a default chart widget look?
9. **Copy.** Plain words, what happened, why it matters, what to do next; no raw codes, no "Welcome to", no typos copied from the references?
10. **Motion.** Does anything animate that does not need to, more than two regions at once, or a security state that moves?
11. **Light theme.** Is it the same product as dark (same structure, same tokens, a wash instead of a glow), not a recoloured copy?
12. **Real data.** Put in a long Wi-Fi name, 0 Mbps and a lost link: does it still look designed?

---

*End of Part 2.* To keep a single file, join the two parts in PowerShell:

```
cd C:\Users\pvenk\Downloads\NetFuse
Get-Content "NetFuse___Antigravity_Staged_Prompt_Pack.md","NetFuse_Antigravity_Staged_Prompt_Pack_Part2.md" | Set-Content "NetFuse_Antigravity_Staged_Prompt_Pack_Complete.md" -Encoding utf8
```
