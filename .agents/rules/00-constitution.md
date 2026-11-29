---
trigger: always_on
---
# NetFuse constitution

## Sources
Spec files are mapped in `docs/SOURCE_MAP.md` (`ARCH`, `PALETTE`, `DS`, `FLOW`, `NAV`, `LOGO`, `REF-*`). Never modify them. If documents conflict, precedence is `PALETTE` (colour) > `DS` (components) > `FLOW` (copy, flows) > `NAV` (routes, interaction) > `ARCH` (architecture). Never resolve a conflict silently: record it in `docs/CONFLICTS.md` and surface it in the plan.

## Working agreement
1. Start every task by reading `docs/PROGRESS.md`. End every task by updating it (Done, Decisions, Open issues, Next step).
2. Plan first. Stay inside each step's scope fence.
3. Done means: acceptance criteria met AND the `/nf-verify` gate passes AND evidence saved in `docs/evidence/<step>/`. Never claim done on a failing or skipped check. Never delete, skip or loosen a test or golden to make it pass.
4. Small Conventional Commits; tag `step-XX` at the end of each prompt.
5. Shell is PowerShell on Windows. Do not rely on `&&` chaining or bash-only syntax.

## Architecture guardrails (ARCH section 4)
- Flutter owns screens, navigation, state and error presentation. It never touches sockets, packets or VPN lifecycle.
- Kotlin owns the VPN service, network binding, packets and crypto. It sends typed error codes, never UI text.
- The tunnel lives in a Kotlin foreground service. Flutter only observes and requests.
- Errors are data: code plus redacted context. No raw exception text on any screen, ever.
- No custom crypto primitives. No payload logging. No secrets in Dart or SharedPreferences.

## Product guardrails
- UI copy says **Connection**; code and tabs say **Link**. Never show `path`, `multipath` or `quota` (quota only for `SRV-004`).
- Cellular defaults to **Backup only**, roaming avoided, budget prompted. Never promise 2x speed.
- Copy comes from `FLOW` sections 4 and 6.2. Where `ARCH` sample copy conflicts, `FLOW` wins.

## Honesty
Mark anything you could not verify as `UNVERIFIED` with the reason. Emulator evidence cannot prove real network behaviour; label it `emulator-only`.
