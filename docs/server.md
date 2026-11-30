# NetFuse Server Operations Guide (`server/` & `infra/`)

> Covers `cmd/api` (Control Plane), `cmd/bondd` (Multipath Data Plane), `cmd/echo` (Phase 0 Probe), and Caddy TLS 1.3 deployment (`ARCH` §§8.1–8.5, Prompts 17–20).
> **Verification Notice:** Go (`go 1.24`) and Docker are not installed on the build host, so `go vet`, `go test -race`, `govulncheck`, and `docker compose up` are marked `UNVERIFIED (Go/Docker not installed on build host)` until run on a Go/Docker host or VPS.

---

## 1. Local Development Run

```bash
cd server
go mod tidy
go vet ./...
go test -race -v ./...

# Fuzz wire packet parser (Prompt 18 / 20)
go test -fuzz=FuzzParseAndOpen -fuzztime=60s ./internal/proto

# Vulnerability check (Prompt 20)
govulncheck ./...

# Start dev control plane with test error injection enabled
NF_DEV=1 NF_QUOTA_MB=50 NF_PUBLIC_HOST=127.0.0.1 go run ./cmd/api

# Start data plane (UDP :51820 + TCP/443 fallback :8443 + local metrics :9102)
go run ./cmd/bondd

# Start Phase 0 UDP echo probe (:9000)
go run ./cmd/echo
```

### Dev-Only Test Knobs (`NF_DEV=1`)
Only active when `NF_DEV=1` is set in the environment:
- `X-NF-Force-Error: <CODE>` header forces any endpoint to reply with the uniform `apiError` JSON envelope for `SRV-001`, `SRV-002`, `SRV-003`, `SRV-004`, `SEC-001`, or `GEN-000`.
- `NF_QUOTA_MB=<N>` assigns a small test quota per newly registered device so `SRV-004` (`quotaResetAt`) can be triggered reproducibly.

---

## 2. Production VPS Deployment (`infra/`)

1. Configure host IPv4 forwarding, NAT `MASQUERADE`, and egress isolation (blocks `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `169.254.0.0/16`, and outbound TCP port 25):
   ```bash
   sudo WAN_IF=eth0 ./infra/bondd-host.sh
   ```
2. Launch Caddy (TLS 1.3 only, `/metrics` returns 403 publicly), `api`, `bondd`, and local `unbound` resolver:
   ```bash
   cd infra
   NF_DOMAIN=api.netfuse.example NF_PUBLIC_HOST=api.netfuse.example docker compose up -d --build
   ```

---

## 3. Key Rotation, Rekey & Graceful Drain

- **Per-session key rotation:** Clients call `POST /v1/sessions/{id}/rekey` every `rekeyMinutes` (60 min) or `rekeyBytes` (10 GB) from `GET /v1/config`. `session.Manager.Rekey` retains the previous key epoch for a 30-second grace window so in-flight packets on slower paths are never dropped.
- **Refresh token rotation:** `POST /v1/auth/refresh` immediately marks the presented refresh token as spent; replay returns `401 SRV-002`.
- **Graceful drain:** Sending `SIGTERM` to `cmd/api` flips `sessions.SetDraining(true)` (so `/healthz` reports `draining` and new `POST /v1/sessions` calls return `503 SRV-003` with `retryAfterSec: 10`), waits up to 10 s for in-flight HTTP requests, and exits cleanly.
- **Scheduler rollback:** Set `NF_SCHEDULER=v1_wrr` on `bondd` (and return `schedulerVersion: "v1_wrr"` from `/v1/config`) to fall back from ECF v2 to WRR v1 without redeploying the mobile client.
