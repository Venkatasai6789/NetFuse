# NetFuse Onboarding Redesign — Design Bible & Asset Matrix (From Scratch)

## Source References
- **Dribbble Inspiration:** `media_1796104275560_e1859d76.jpg` (upper editorial hero visual, seamless gradient fade into copy, sleek `3 px` segmented top progress bar, circular back button, zero dead space, signature pill CTA)
- **Dark Reference ("Obsidian"):** `435c97e1adfad1ca05e6affed7a407d6.png` (`REF-D1`), `a6468f9e5c01d0c671e87938944fa989.png` (`REF-D2`)
- **Light Reference ("Frost"):** `7e7a5127b7a223336873367a6af76709.png` (`REF-L1`), `303e3f39192cca17413bebd344f2dc3e.png` (`REF-L2`)
- **Official Brand Mark:** `logo.png` (two rounded parallel `#6E8EFD` lines curving upward and merging into one thicker line)
- **Specs:** `README (1).md` (`PALETTE`), `02-design-system.md` (`DS`), `03-user-flow-and-onboarding.md` (`FLOW §4`), `04-ia-navigation-and-prototype.md` (`NAV`)

## Token Contract
### Obsidian (Dark — Default)
- Screen Canvas: `#0E0E0F` + 3% monochrome film grain (no pure `#000000` body)
- Elevated Surfaces: `#141415` (`surface1`), `#1B1B1C` (`surface2`), `1 px` `rgba(255,255,255,0.14)` top glass edge, zero drop shadows
- Primary Pill CTA: `#7B93FF` Fuse Blue fill, `#0A0A0A` semibold text
- Accents: `#7EFFD1` Mint (bonded/verified), `#7782FD` Violet (connecting/smart), `#87CCFF` Sky (Wi-Fi/info), `#FFBE3D` Amber (backup/battery/caution), `#FF6B5E` Coral (dropped/error)

### Frost (Light)
- Screen Canvas: `#DDE6FD` → `#F1F4FF` → `#FFFFFF` top-left to bottom wash
- Elevated Surfaces: `#FFFFFF` (`surface1`), `#F6F8FF` (`surface2`), `#E3E8F5` border, soft `rgba(39,101,255,0.06)` elevation shadow
- Primary Pill CTA: `#2765FF` Cobalt Blue fill, `#FFFFFF` semibold text
- Accents: `#1FA35C` / `#157515` Mint, `#5B4BD0` / `#7B63D8` Violet, `#0B6FB8` Sky, `#D08600` / `#F5AF00` Amber, `#CE1212` Coral

## Two-Track Asset Plan
1. **Track A — UI Screen Interface Concepts (`imagegen-frontend-mobile`)**: Full 9:16 phone-framed UI screens + Dark/Light triptychs for `OB-01`..`OB-11` (`13` views × `2` themes + `2` triptychs).
2. **Track B — Standalone Hero Images (`ai-image-generation` / `belt`)**: Clean, edge-dissolving or transparent PNG hero artwork plates (`app/assets/images/onboarding/{dark,light}/`) for every screen's upper hero zone (`OB-01`, `OB-02a`, `OB-02b`, `OB-02c`, `OB-03`, `OB-04`, `OB-05`, `OB-06`, `OB-07`, `OB-09`).
