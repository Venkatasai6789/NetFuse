---
trigger: glob
globs: "server/**/*.go"
---
# Go server standards

- Standard library first. Context cancellation everywhere. Table-driven tests, fuzz the packet parser, run `go vet` and `go test -race`.
- Never log payloads, destinations or raw session ids (hash them). Control plane and data plane stay separate binaries.
