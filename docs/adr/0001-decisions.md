# ADR-0001: NetFuse Product, Architecture & Design Decisions

Date: 29 Nov 2026
Status: Accepted (following documented defaults from `FLOW` §9, `ARCH` §20, and `docs/CONFLICTS.md`)

## Product Decisions (`FLOW` §9 D1–D6, `ARCH` §20)
1. **D1 (Audience & Auth):** Device-only registration (`POST /v1/devices`) for v1; short-lived access tokens (15 min) + rotating refresh tokens. Full user accounts/billing deferred until public launch.
2. **D2 (Sample Data Mode):** Included on `OB-05` VPN denial sheet (`Explore with sample data`) with a persistent, unambiguous `SAMPLE DATA` pill indicator on Home.
3. **D3 (Reconnect on Reboot):** Off by default; offered once after the first successful bonded session and toggleable in Settings.
4. **D4 (Languages):** English (`en`) shipped complete via `intl` ARB; Hindi (`hi`) and Telugu (`te`) ARB templates and key budgets (+30% copy room) prepared with Latin Doto numerals.
5. **D5 (Privacy Copy):** Honest draft from `FLOW` OB-03 used throughout; flagged in `docs/RELEASE_CHECKLIST.md` for legal review prior to any public release.
6. **D6 (Per-App Routing):** Out of v1; hidden placeholder row guarded by compile-time/config `false` flag.
7. **minSdk (`ARCH` Q1):** Android 10 (API 29) as baseline (`minSdk = 29`), subject to physical-device confirmation in Phase 0 (`docs/spikes/phase0.md`).
8. **Post-Device Removal Behaviour (`Prompt 13` S-56):** Removing a device disconnects any active tunnel, clears Keystore credentials, resets onboarding state to `OB-01` (Welcome), and routes cleanly to `/onboarding/welcome` with a confirmation toast.

## Design Conflict Resolutions (`docs/CONFLICTS.md`)
- **C1 (Tab bar in Obsidian):** `surface3` (`#242425`) with 1 px `border.default` in Obsidian; `#101010` in Frost.
- **C2 (`NfLinkCard` radius):** `r.lg` (24 dp) inside 16 dp screen padding; `r.xl` (32 dp) reserved for hero/sheet cards.
- **C3 (Storage split):** Flutter `shared_preferences` owns onboarding step & UI settings; Kotlin `DataStore` owns service desired state (`desiredConnected`, server id, link roles, budgets, reconnect-on-boot).
- **C4 (Logo colour):** Original `#6E8EFD` on `#0E0E0F` for adaptive launcher icon; `context.nf.primary` for in-app vector mark (`#7B93FF` Obsidian, `#2765FF` Frost).
- **C6 (Error title word count):** 2–6 words permitted (accommodating `"You're offline"`).
- **C8 (State machine Cancel edges):** Added legal transitions `{PREPARING, DISCOVERING_LINKS, HANDSHAKING, RECONNECTING} -> DISCONNECTING` in `TunnelStateMachine`.
- **Icon Family (`Prompt 4`):** Custom 24 dp, 1.75 dp stroke rounded-join vector icon system (`NfIcons`) with consistent Lucide-aligned geometry and custom transport glyphs (Wi-Fi, Signal bars, Ethernet plug, Bluetooth rune, Relay phone) + filled tab bar variants — zero dependency bloat and 100% stroke consistency.
