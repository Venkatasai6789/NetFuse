# NetFuse Progress Ledger

## Environment & Toolchain Audit (29 Nov 2026)
| Tool | Status | Version / Path |
|---|---|---|
| Flutter | OK | 3.50.1 (stable) · `C:\src\flutter\bin\flutter.bat` |
| Dart | OK | 3.14.0 |
| Android SDK | OK | Platform `android-36`, build-tools `37.0.0`, `ANDROID_HOME=C:\Users\pvenk\AppData\Local\Android\Sdk` |
| Java / JDK | OK | JDK 17 (Adoptium) + Android Studio JBR 25 |
| ADB / Emulator | OK (no physical phone attached) | `Medium_Phone_API_37.0` AVD available |
| Git | OK | Installed |
| Node.js | OK | Installed |
| Python | OK (no Pillow/NumPy; PowerShell `System.Drawing` fallback added) | Python 3.13 |
| Go | MISSING | Not installed on host — Go code written & audited statically; `go vet` / `go test -race` marked `UNVERIFIED (Go toolchain not installed)` |
| Docker | MISSING | Not installed on host — `Dockerfile` & `docker-compose.yml` written; runtime marked `UNVERIFIED (Docker not installed)` |

## Status Table (Prompts 0 to 20)

| # | Prompt | Status | Notes / Evidence |
|---|---|---|---|
| 0 | Configure Antigravity workspace | Done | `.agents/rules/` (5), `.agents/skills/` (8), `docs/SOURCE_MAP.md`, `docs/PROGRESS.md` |
| 1 | Resource intake & design contract | Done | `docs/DESIGN_CONTRACT.md`, `docs/BRIDGE_GAP_ANALYSIS.md`, `docs/CONFLICTS.md`, `docs/BUILD_ORDER.md`, `docs/adr/0001-decisions.md` |
| 2 | Scaffold, bridge contract, fake host | In Progress | Next |
| 3 | Foundations: tokens, fonts, theme, gallery | Pending | |
| 4 | Primitives and navigation chrome | Pending | |
| 5 | Hero card, gauges and connect orb | Pending | |
| 6 | Cards and charts | Pending | |
| 7 | Feedback components and error system | Pending | |
| 8 | Router, shell, splash, OB-00 to OB-05 | Pending | |
| 9 | Onboarding OB-06 to OB-12 | Pending | |
| 9b | Extra skills & ref compare scripts | Done | `tools/ref_regions.json`, `tools/ref_compare.py`, `tools/ref_compare.ps1`, `tools/cvd_sim.py`, 3 skills |
| 10 | Home (S-10..S-12) & flows F1, F2, F4, F5 | Pending | |
| 11 | Links (S-20..S-22) & flows F3, F6, F9 | Pending | |
| 12 | Usage & Diagnostics (S-30..S-41) + Drift | Pending | |
| 13 | Settings, Error center, Recovery (S-50..S-72) | Pending | |
| 14 | Gate A: prototype QA & redesign pass | Pending | |
| 15 | Kotlin core, state machine & real bridge | Pending | |
| 16 | Link discovery & Phase 0 spikes | Pending | |
| 17 | Go control plane & real API client | Pending | |
| 18 | Data plane, protocol & single path | Pending | |
| 19 | Multipath, scheduler, reorder, Smart mode | Pending | |
| 20 | Gate B: hardening, chaos, release checklist | Pending | |

## Decisions
- See `docs/adr/0001-decisions.md` for D1–D6 defaults, conflict resolutions, and `minSdk 29`.

## Open Issues
- Go toolchain & Docker not installed on build host (backend runtime verification pending Go/Docker installation).
- Physical Android phone not connected via ADB during build (all `DEVICE GATE` checks documented in `docs/device/` as `UNVERIFIED (awaiting physical device)`).

## Next Step
Execute Prompt 2: Flutter scaffold (`app/`), Pigeon bridge contract, `FakeBondHostApi`, sealed `AppFailure`, lint tests, and widget test harness.
