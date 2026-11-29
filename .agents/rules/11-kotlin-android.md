---
trigger: glob
globs: "**/*.kt"
---
# Kotlin / Android standards

- Only `TunnelStateMachine` changes the tunnel phase. Errors are the sealed `TunnelError`; `ErrorMapper` never copies exception messages.
- Hot path: no per-packet allocation, no logging in the loop, pooled direct buffers.
- Every tunnel socket is `protect()`ed and `bindSocket()`ed to its `Network`. Call `setUnderlyingNetworks`. Handle `onLost`, `onCapabilitiesChanged`, `onLinkPropertiesChanged`.
- Do not guess `foregroundServiceType` or permission requirements: read current Android docs and record the decision in `docs/adr/`.
