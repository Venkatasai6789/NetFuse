---
trigger: model_decision
description: Apply when creating or changing any Flutter UI, widget, theme, screen, animation, icon or copy in NetFuse.
---
# Design fidelity contract

Look: a calm instrument panel. Dark-first Obsidian, light Frost. Layout and language follow `REF-D1` and `REF-D2` (dark) and `REF-L1` and `REF-L2` (light).

## Tokens only
- Colour, type, spacing, radius and motion come from `core/theme`. A test fails on raw `Color(0x...)`, `Colors.*` or raw durations in feature code.
- Dark: surfaces get lighter to rise, 1 px top highlight, NO drop shadows, no pure `#000000` (tab bar and status bar excepted).
- One glow per screen, only on the hero card, driven by tunnel state (`PALETTE` 7). Never animate the security glow. Colour is never alone: pair it with an icon and a word.
- Mint means healthy only, amber means watch, coral means broken. Never decorative. No sixth accent.

## Type
Geist for UI, Geist Mono for labels, units, chips and deltas, Doto for hero numerals. Live numbers use tabular figures. Hero and tile values clamp at 1.3x text scale. Minimum 12 sp.

## Purge these tells of generated design
Stock Material widgets showing (`ElevatedButton`, `Card`, `ListTile`, `AppBar`, `NavigationBar`, default `Switch`, `Slider`, `TabBar`, ripple); Roboto; purple-blue blob gradients; emoji or mixed-stroke icons; one radius for everything; shadows on dark; big empty centred layouts; spinners where a skeleton fits; "Welcome to" filler copy; round fake data (use realistic values such as 186 Mbps, 18 ms, 0.4 %); identical stagger on everything; neon saturation; extra dividers.

## Do instead
Optical alignment on the 4 dp grid, tabular numerals, the 24 dp stacked-sheet overlap, glass tile edge, tick rings and segmented arcs (never plain donuts), stepped lines for state and smooth areas for flow, specific plain-language copy, pressed, focus, disabled and loading states on every control, haptics per `DS` 3.7, motion per `DS` 3.6 with at most two animated regions at once.

## Done for any UI
Every state in `DS` and `NAV` exists in dark and light, at text scale 1.0 and 2.0, with TalkBack labels, 48 dp targets, a reduce-motion path and a golden test.
