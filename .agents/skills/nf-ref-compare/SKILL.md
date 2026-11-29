---
name: nf-ref-compare
description: Compare a running NetFuse screen or component with the matching region of the reference PNGs, produce a side-by-side sheet and a measured defect list. Use after building or changing any visible UI and before calling a visual task done.
---
Inputs: the screen or component, the reference image and region (`tools/ref_regions.json`), the theme.
1. Capture ours at 393x852 dark and light into `docs/evidence/<step>/ours-<name>-<theme>.png`. Freeze live data so the image is stable.
2. Crop theirs and build the sheet with `tools/ref_compare.py` (or Windows `System.Drawing` fallback).
3. Measure, do not eyeball. Write `docs/evidence/<step>/compare-<name>.md` with numbers for: (a) hero height as a share of screen height; (b) gaps between cards in dp; (c) card corner radius; (d) numeral height relative to ring diameter; (e) where the brightest band of the glow sits (percent from the top of the hero) and the three glow colours; (f) tab bar height, bottom margin, active label colour; (g) tile padding and gap between label and value; (h) chart stroke width, grid opacity, marker style.
4. Follow the reference's structure, proportion, depth and rhythm. Never copy its content, text or typos. NetFuse tokens win over sampled hex where they differ (`PALETTE` section 12).
5. For every difference above 10 percent, or any structural difference, write: what, which design principle it breaks (`DS` 1.5 or P1 to P8), the fix. Apply the fix, recapture, re-measure. Maximum 3 rounds.
6. Reference crops are evidence only: never add them to app assets.
