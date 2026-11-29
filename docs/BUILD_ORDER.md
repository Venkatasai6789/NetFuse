# NetFuse Build Order

| Stage | Prompts | Folders Touched | Parallelisable? |
|---|---|---|---|
| 1 | Prompt 0, 1, 9b | `.agents/`, `docs/`, `tools/`, root dotfiles | Sequential (establishes rules & contract) |
| 2 | Prompt 2 | `app/pubspec.yaml`, `app/pigeons/`, `app/lib/data/bridge/`, `app/lib/core/error/`, `app/test/` | Sequential (creates project & bridge seam) |
| 3 | Prompt 3 | `app/lib/core/theme/`, `app/assets/fonts/`, `app/lib/features/gallery/` | Sequential (creates tokens) |
| 4 | Prompts 4, 5 | `app/lib/core/widgets/` (primitives, nav, hero, gauges, orb) | Sequential (shared widgets) |
| 5 | Prompts 6, 7 | `app/lib/core/widgets/` (cards, charts, feedback), `app/lib/features/errors/`, `app/lib/core/l10n/` | Sequential |
| 6 | Prompts 8, 9 | `app/lib/core/router/`, `app/lib/features/onboarding/`, `app/lib/data/` | Sequential |
| 7 | Prompts 10, 11, 12, 13 | `app/lib/features/{dashboard,links,usage,diagnostics,settings,errors}/`, `app/lib/data/db/` | Sequential (shared router & l10n) |
| 8 | Prompt 14 | Gate A QA, coverage scripts, reference comparison, purge-list audit, visual polish | Sequential (freezes UI) |
| 9 | Prompts 15, 16 | `app/android/app/src/main/kotlin/com/netfuse/`, `server/cmd/echo/` | Parallelisable with Prompt 17 (`server/cmd/api`) |
| 10 | Prompts 17, 18, 19, 20 | `server/`, `proto/`, `infra/`, `app/android/` (tunnel, sched), `app/lib/data/api/`, `docs/` | Prompt 17 parallelisable with 16; 18→19→20 sequential |
