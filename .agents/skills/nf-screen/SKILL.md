---
name: nf-screen
description: Build one NetFuse screen from the NAV inventory and FLOW flows using only design-system components, wired to providers and routes.
---
1. Read the NAV wireframe, state matrix and interaction rows plus the FLOW steps and copy.
2. Compose only from NF components. If one is missing, stop and propose it.
3. Wire to Riverpod providers and `go_router` routes.
4. Implement loading, empty, stale and error states.
5. Write a journey test per flow step.
6. Run `/nf-verify`, then update `docs/PROGRESS.md`.
