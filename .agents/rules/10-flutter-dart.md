---
trigger: glob
globs: "**/*.dart"
---
# Flutter / Dart standards

- Feature-first folders with `presentation`, `application` (Riverpod notifiers) and `data` layers. UI depends only on immutable state (`freezed`). No business logic in widgets.
- All strings through `intl` ARB. No `print`. No hard-coded colours, sizes or durations in features (tokens only).
- Scope rebuilds with `select`. `const` constructors. Paint heavy visuals once into cached pictures behind `RepaintBoundary`. No `BackdropFilter` inside scrolling lists. Chart inputs down-sampled to 240 points or fewer.
- Every public widget has a semantic label, a 48 dp target and a reduce-motion path.
