# NetFuse TalkBack Accessibility Script (Gate A · Prompt 14 Task 6)

> **Status:** `UNVERIFIED (awaiting human TalkBack run on physical Android device)`
> Run with Android TalkBack enabled on the `prototype` or `device` flavour. Record `PASS` / `FAIL` and observed announcements below.

## Preconditions
1. Enable **Settings → Accessibility → TalkBack** on the test phone.
2. Install NetFuse prototype APK: `flutter install --flavor prototype --debug` (or `device`).
3. Verify **Display size & text → Font size = 200%** for the large-text sub-check.

---

## Scenario P1 · First-time Onboarding (`OB-01` → `OB-11`)
1. Open NetFuse fresh. Swipe right through `OB-01`.
   - **Expected:** Headline `"Two connections. One steadier internet."`, body text, then `"Get started, button"` are focused in logical top-to-bottom order. Decorative Doto numeral is excluded or read concisely.
2. Advance through `OB-02` → `OB-05` (VPN Permission).
   - **Expected:** `"Allow VPN connection, button"` is announced cleanly. Denying permission focuses the `VPN-001` sheet headline first.
3. On `OB-08` (Protect your data), navigate to the budget slider.
   - **Expected:** TalkBack announces current budget (e.g. `"1.0 GB"`) and volume keys adjust by 100 MB detents with haptic clicks.

## Scenario P2 · Home Bonded & Live Telemetry (`S-10`, `S-12`)
1. Tap the Connect orb on Home (`S-10`).
   - **Expected:** Polite live region announces phase transitions (`"Connecting"`, `"Bonded, 2 connections"`), NOT every 500 ms speed tick.
2. Swipe through the 4 stat tiles (`Download`, `Upload`, `Latency`, `Packet loss`).
   - **Expected:** Each tile reads value + unit + label in one semantic node (e.g. `"Download 187 Mbps"`).
3. Tap `"Why?"` (`S-12`).
   - **Expected:** Focus jumps to the bottom sheet headline; swiping right visits the explanation, chart summary, and `"Force bonding for 10 minutes"` / `"Close"` buttons.

## Scenario P3 · Links Role Change & Error Surface (`S-20`, `S-21`, `S-71`)
1. Open **Links** tab. Swipe to the Wi-Fi link card.
   - **Expected:** Single coherent summary: `"Home Wi-Fi 5 GHz, ready, 120 down, 18 up, 14 milliseconds"`.
2. Switch Cellular from `Backup` to `Aggregate` using the segmented control.
   - **Expected:** Role change is announced politely once confirmed; Undo toast is reachable.
3. Trigger `SEC-001` from the debug error gallery (About → tap version 5×).
   - **Expected:** Back gesture does NOT dismiss the security overlay; focus lands on `"Secure connection couldn't be verified"`; Details toggle expands `"Error code: SEC-001"` with Copy button; `"Disconnect"` button exits cleanly.

---

## Results Table (to be filled after physical run)

| Scenario | Check | Result (`PASS`/`FAIL`/`UNVERIFIED`) | Notes |
|---|---|---|---|
| P1 | Onboarding order & `NfSlider` detents | `UNVERIFIED` | Pending on-device TalkBack pass |
| P2 | Home live regions (polite, no tick spam) | `UNVERIFIED` | Pending on-device TalkBack pass |
| P3 | Link card semantics & `SEC-001` focus trap | `UNVERIFIED` | Pending on-device TalkBack pass |
| Large text | 200% font scale across Home, Links, Usage | `PASS` (widget test verified) / `UNVERIFIED` (TalkBack) | Automated 2.0x layout overflow check passed |
