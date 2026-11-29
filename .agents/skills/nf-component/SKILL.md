---
name: nf-component
description: Build one NetFuse design-system component (NF-xx) from its DS spec and reference crop, with all states, gallery entry, tests and goldens.
---
1. Read the DS entry, the PALETTE tokens it uses and the reference region. List every state.
2. Implement under `app/lib/core/widgets`, tokens only, immutable inputs, no providers inside.
3. Add semantics, 48 dp targets, haptics, reduce-motion path.
4. Add a gallery entry showing every state in both themes.
5. Widget test per state and a golden per state.
6. Run `/nf-verify`.
7. Update `docs/PROGRESS.md`.
