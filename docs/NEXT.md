# NetFuse Post-Beta Backlog (`docs/NEXT.md`)

Features explicitly deferred outside the `v0.1.0-beta` scope fence (Prompt 20):

1. **Linux Kernel `/dev/net/tun` Driver in `cmd/bondd`:** Replace `MemoryTun` default wiring in `server/cmd/bondd/main.go` with a build-tagged `tun_linux.go` (`IFF_TUN | IFF_NO_PI`) implementing the existing `TunDevice` interface.
2. **Persistent SQLite / PostgreSQL `store.Store`:** Implement `SQLiteStore` / `PostgresStore` behind `server/internal/store.Store` for multi-instance control-plane deployments and durable quota accounting.
3. **Full Dual-Stack IPv6 Tunneling:** Upgrade inner routing & VPS NAT66/delegated prefix allocation so IPv6 flows traverse the bonded tunnel instead of being safely dropped inside TUN (ADR-0003).
4. **Per-App Split Tunneling (Decision D6):** Unhide the per-app routing row in Settings (`S-50`) and wire `VpnService.Builder.addDisallowedApplication` once core bonding soak tests pass.
5. **Hindi (`app_hi.arb`) & Telugu (`app_te.arb`) Professional Translation:** All ARB keys are already scaffolded (`D4`); complete native translations and review expanded-width layouts.
6. **Desktop / iOS Clients:** Extend `proto/` v1 wire compatibility to iOS (`NEPacketTunnelProvider`) and desktop clients sharing `cmd/api` and `cmd/bondd`.
