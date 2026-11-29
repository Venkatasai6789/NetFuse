---
name: nf-design-review
description: Fresh-eyes visual and UX review of NetFuse screens or components against the reference PNGs and design docs, with a scored rubric and a concrete fix list. Use after building UI or when asked to review, critique or redesign.
---
Inputs: screenshots in `docs/evidence/<step>/`, the `REF-*` images and the relevant DS, NAV and FLOW sections. Judge what a user sees; do not read the implementation first.
Score each item 0 (fails), 1 (partial), 2 (matches), with evidence:
1. Token fidelity
2. Layout and proportion against the reference at 393x852 dp
3. Typography (Geist, Mono, Doto, tabular, hierarchy)
4. Depth and glow (stacked sheet, glass edge, one bottom-weighted glow, no dark shadows)
5. State completeness
6. Motion and haptics as specified
7. Icon and glyph consistency
8. Copy (plain, what, why, what now, from FLOW, no raw codes or typos)
9. Accessibility (contrast, targets, labels, text 2.0, colour never alone)
10. Not templated: would a design lead call this custom, using the purge list in the design-fidelity rule.

Pass = 17 or more out of 20 and no zero. Output a table, the top 5 defects ranked by user impact, and for each a fix that cites a reference principle (DS 1.5, P1 to P8). If failed, redesign the affected region, implement, re-run `/nf-verify`, re-review. Maximum 3 rounds.
