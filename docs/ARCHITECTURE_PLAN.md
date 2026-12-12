# NetFuse — Multi-Link Internet Bonding for Android

> **Working title.** Rename freely.
> **Stack:** Flutter (UI) + Kotlin (native networking core) + Go (bonding server on a VPS).
> **Status:** Planning document. Nothing here is built yet; every number is a target to be validated, not a promise.

---

## Table of contents

1. [Vision, goals and non-goals](#1-vision-goals-and-non-goals)
2. [Reality check: what bonding can and cannot do](#2-reality-check-what-bonding-can-and-cannot-do)
3. [Requirements](#3-requirements)
4. [System architecture](#4-system-architecture)
5. [Technology decisions](#5-technology-decisions)
6. [Repository layout](#6-repository-layout)
7. [Client design (Flutter + Kotlin)](#7-client-design-flutter--kotlin)
8. [Backend design](#8-backend-design)
9. [End-to-end connect flow](#9-end-to-end-connect-flow)
10. [Scheduling and reordering](#10-scheduling-and-reordering)
11. [Failure modes and fallback ladder](#11-failure-modes-and-fallback-ladder)
12. [Error handling and UX](#12-error-handling-and-ux)
13. [Security and privacy](#13-security-and-privacy)
14. [Legal and store policy](#14-legal-and-store-policy)
15. [Observability and diagnostics](#15-observability-and-diagnostics)
16. [Testing strategy](#16-testing-strategy)
17. [Delivery roadmap](#17-delivery-roadmap)
18. [Risk register](#18-risk-register)
19. [Success metrics](#19-success-metrics)
20. [Open questions](#20-open-questions)
21. [Appendix](#21-appendix)

---

## 1. Vision, goals and non-goals

### Vision
Let a phone use **several internet links at the same time** (mobile data, Wi-Fi, USB Ethernet, Bluetooth tethering, a second phone's hotspot) and present them to every app as **one faster, more reliable connection**.

### Goals
- **G1 Aggregation:** higher total throughput when many flows run in parallel (browsing, downloads with multiple connections, streaming plus background sync).
- **G2 Failover:** when a link drops, existing connections keep working with no visible interruption (target under 2 seconds to react).
- **G3 Cost control:** the user decides which links are used, when, and how much data each may consume.
- **G4 Friendly failure:** no raw exceptions on screen. Every failure maps to a clear explanation and a next action.
- **G5 Transparency:** live per-link speed, latency, loss and data usage.

### Non-goals (v1)
- iOS (different VPN and multi-network APIs; separate native core needed).
- Root-only tricks. The app must work on a normal, unrooted phone.
- Making a single TCP stream faster than the sum of what the server and links can deliver. See section 2.
- Bypassing carrier policies, geo-blocking or paywalls.
- Running a public VPN business in v1 (see section 14).

---

## 2. Reality check: what bonding can and cannot do

Read this before writing code. It shapes every later decision.

| Claim | Truth |
|---|---|
| "Two links = 2x speed" | Only with enough parallel flows and similar-quality links. A single download over one TCP connection often gains little, because of reordering and head-of-line blocking. |
| "Works with any website" | Yes, but only through a **server you control** that merges the links, because each link has its own public IP. |
| "Merge two SIMs on one phone" | Not on most phones. The iQOO 15R is Dual SIM **Dual Standby**: both SIMs register for calls, but only one carries mobile data at a time, and there is no eSIM. A second SIM needs a **second device** acting as a relay or hotspot. |
| "Bluetooth adds speed" | Barely. Bluetooth PAN is low single-digit Mbps in practice. Treat it as a backup path, not an accelerator. |
| "Always faster" | No. Mixing a fast link with a slow, high-latency one can be **slower** than the fast link alone. The app must detect this and drop or demote the bad link. |
| "Free to run" | The server needs bandwidth equal to what you want to achieve, plus CPU for crypto. Your bonded speed can never exceed the VPS's own network speed. |

**Design consequence:** build a *Smart mode* that continuously compares bonded performance with the best single link and automatically picks the better strategy, with an explanation in the UI.

---

## 3. Requirements

### Functional
| ID | Requirement |
|---|---|
| F1 | Discover available links: Wi-Fi, cellular, Ethernet (USB OTG), Bluetooth PAN. |
| F2 | Keep cellular and Wi-Fi alive **simultaneously** (Android normally prefers one). |
| F3 | Capture all device traffic through a local VPN interface and tunnel it to the bonding server. |
| F4 | Per-link controls: on/off, "backup only", data budget, "only when Wi-Fi is slow". |
| F5 | Live dashboard: throughput, RTT, loss, data used per link; bonded total. |
| F6 | Automatic degradation: bonded, then fewer links, then single link, then direct (no tunnel). |
| F7 | Account and device registration with the backend; server selection by latency and load. |
| F8 | User-friendly error screens, banners and recovery actions for every failure class. |
| F9 | Diagnostics export with sensitive data redacted. |
| F10 | Persistent foreground notification with Disconnect action. |

### Non-functional
| Area | Target |
|---|---|
| Throughput (client core, Kotlin) | 150 to 300 Mbps aggregate on a flagship device (iQOO 15R class). Rust core is the upgrade path if more is needed. |
| Added latency | Under 15 ms over the best single path, excluding the detour to the server. |
| Failover | Link failure detected in under 1 s; traffic rerouted in under 2 s. |
| Battery | Under 8% extra drain per hour while actively bonding two links (to be measured). |
| Reliability | Tunnel survives Flutter UI being killed. Auto-reconnect with exponential backoff and jitter. |
| Security | Authenticated encryption, replay protection, forward secrecy, no payload logging. |
| Supported OS | Android 10+ (API 29+). Verify the exact minimum in Phase 0. |

---

## 4. System architecture

### 4.1 Component view

```mermaid
flowchart LR
  subgraph Phone["Android phone"]
    subgraph FL["Flutter layer"]
      UI["Screens and state (Riverpod)"]
      ERR["Error presenter"]
    end
    subgraph KT["Kotlin core"]
      BR["Bridge (Pigeon and EventChannel)"]
      ORCH["Network Orchestrator"]
      HM["Health Monitor"]
      SCH["Scheduler"]
      ENG["Tunnel Engine"]
      VPN["BondVpnService and TUN"]
      SES["Session Manager"]
    end
  end

  subgraph Links["Physical links"]
    L1["Wi-Fi"]
    L2["Cellular SIM"]
    L3["USB Ethernet"]
    L4["Bluetooth PAN"]
    L5["Relay phone hotspot"]
  end

  subgraph Cloud["VPS (Mumbai, Chennai or Singapore)"]
    API["Control plane API"]
    DP["Data plane: bondd"]
    DB[("PostgreSQL")]
    NAT["TUN and NAT"]
  end

  NET(("Internet"))

  UI <--> BR
  ERR <--> UI
  BR <--> ORCH
  BR <--> SES
  ORCH --> HM
  ORCH --> ENG
  HM --> SCH
  SCH --> ENG
  ENG <--> VPN
  SES <-->|"HTTPS"| API
  ENG <-->|"UDP, one socket per link"| L1
  ENG <--> L2
  ENG <--> L3
  ENG <--> L4
  ENG <--> L5
  L1 --> DP
  L2 --> DP
  L3 --> DP
  L4 --> DP
  L5 --> DP
  API --> DB
  DP --> NAT
  NAT --> NET
```

### 4.2 Responsibilities

| Layer | Owns | Must never |
|---|---|---|
| Flutter | Screens, navigation, state, error presentation, settings, localisation | Touch sockets, packets, or VPN lifecycle |
| Kotlin core | VPN service, network binding, packet pipeline, crypto, scheduler, state machine | Decide how errors look to the user (it sends **typed error codes** only) |
| Control plane (HTTPS) | Auth, device registration, key agreement, server list, config, quotas | Handle user packets |
| Data plane (UDP) | Per-session decrypt, reorder, NAT, return-path scheduling | Log payloads |

### 4.3 Key architectural rule
**The tunnel lives in a Kotlin foreground service, not in Flutter.** The Flutter engine can be killed by Android at any time. The service keeps running, persists the user's *desired state* (connected or not), and Flutter simply re-attaches and renders whatever state the service reports.

---

## 5. Technology decisions

| Decision | Choice | Why | Alternatives considered |
|---|---|---|---|
| UI | Flutter | One codebase for dashboards, charts, error screens; fast UI iteration | Native Compose (more boilerplate for UI-heavy screens) |
| Networking core | Kotlin | Direct access to `ConnectivityManager`, `VpnService`, `Network.bindSocket` | Flutter-only (impossible, see below) |
| Hot path later | Rust via JNI/UniFFI | Only if profiling shows Kotlin is the bottleneck | Start in Kotlin to avoid FFI complexity |
| Server | Go | Simple concurrency, good UDP and TUN libraries, easy deployment | Rust (faster, steeper), Python (too slow for data plane) |
| Transport | Custom UDP multipath tunnel (v1) | Full control, simplest to reason about | See alternatives below |
| Crypto | ChaCha20-Poly1305 AEAD, X25519 key agreement, HKDF | Fast on phones without AES hardware assumptions, well-reviewed | Do **not** invent primitives |
| State management | Riverpod | Testable, good for streams | Bloc (equally valid) |
| Bridge | Pigeon for commands and data classes, EventChannel for streams | Type-safe, generated, fewer runtime mismatches | Raw MethodChannel |
| Storage (Flutter) | Drift (SQLite) for history and usage, `shared_preferences` for UI settings | Queryable usage stats | Isar |
| Secrets | Android Keystore, accessed from Kotlin | Keys never cross into Dart | Flutter secure storage for tokens only if necessary |
| Server DB | PostgreSQL (SQLite for MVP) | Users, devices, quotas | None needed for data plane |

**Why Flutter alone cannot do this:** Dart has no API to bind a socket to a specific Android `Network`, and `VpnService` must be a native Android service. Packages such as `connectivity_plus` only *report* the active connection type.

### Transport alternatives (decision record)
| Option | Pros | Cons | Verdict |
|---|---|---|---|
| **A. Custom UDP multipath tunnel** | Total control, simple model, aggregates a single flow | You own the protocol and its bugs | **Chosen for v1** |
| B. Multipath QUIC (as in the mqvpn project) | Standards-based, encrypted, built-in congestion control | Complex; fewer mature libraries | Strong v2 candidate, study before v2 |
| C. Wrap Glorytun or MLVPN | Fastest prototype; proven | Android integration needs native builds; less UX control | Use **on the server** for Phase 0 baseline |
| D. One WireGuard tunnel per link + ECMP | Easy | Flows pinned to one link, so a single download does not aggregate | Rejected |
| E. Kernel MPTCP | Elegant | Not available to Android apps | Rejected |

---

## 6. Repository layout

```
netfuse/
├── README.md
├── app/                          # Flutter application
│   ├── lib/
│   │   ├── core/                 # theme, l10n, error model, result types, logging
│   │   ├── features/
│   │   │   ├── onboarding/       # permissions walkthrough
│   │   │   ├── dashboard/        # connect button, bonded stats, link cards
│   │   │   ├── links/            # per-link settings and policies
│   │   │   ├── usage/            # data usage history
│   │   │   ├── diagnostics/      # self-test, export bundle
│   │   │   ├── settings/
│   │   │   └── errors/           # ErrorPresenter, error screens, banners
│   │   ├── data/                 # bridge client, API client, repositories
│   │   └── main.dart
│   ├── pigeons/bond_api.dart     # bridge contract (source of truth)
│   ├── android/
│   │   └── app/src/main/kotlin/.../
│   │       ├── bridge/           # generated Pigeon + hand-written glue
│   │       ├── vpn/              # BondVpnService
│   │       ├── net/              # NetworkOrchestrator, LinkRegistry, HealthMonitor
│   │       ├── tunnel/           # TunnelEngine, packet codec, reorder buffer
│   │       ├── sched/            # schedulers
│   │       ├── session/          # SessionManager, key handling
│   │       └── errors/           # TunnelError, ErrorMapper
│   └── test/ integration_test/
├── server/                       # Go
│   ├── cmd/api/                  # control plane
│   ├── cmd/bondd/                # data plane
│   ├── internal/{proto,session,reorder,sched,nat,store,metrics}/
│   └── Dockerfile
├── infra/                        # docker-compose, Terraform, nftables rules, systemd
├── proto/                        # protocol spec, test vectors
└── docs/                         # ADRs, threat model, runbooks
```

---

## 7. Client design (Flutter + Kotlin)

### 7.1 Flutter layer

**Architecture:** feature-first folders, with three layers per feature: `presentation` (widgets), `application` (Riverpod notifiers), `data` (repositories). The UI only depends on **immutable state objects**; it never sees raw exceptions.

**Screens**

| Screen | Purpose |
|---|---|
| Onboarding | Explains why VPN permission, notifications and (optionally) battery exemption are needed, **before** the system dialogs appear |
| Dashboard | One big Connect button; bonded speed; a card per link (status chip, Mbps, RTT, loss, data used); Smart mode indicator |
| Link settings | Enable/disable, role (Aggregate, Backup only), data budget, "use only if Wi-Fi is slower than X" |
| Usage | Daily and per-link data usage charts |
| Diagnostics | Self-test (probe each link and the server), export redacted report |
| Settings | Server region, fail-open or strict mode, language, theme, telemetry opt-in |
| Error center | History of recent problems with plain-language explanations |

**Suggested packages:** `flutter_riverpod`, `go_router`, `freezed` and `json_serializable`, `fl_chart`, `drift`, `dio`, `pigeon` (dev), `intl`.

### 7.2 Bridge contract (Flutter to Kotlin)

Define the contract once in Pigeon so both sides are generated and cannot drift.

```dart
// app/pigeons/bond_api.dart
import 'package:pigeon/pigeon.dart';

enum LinkTransport { wifi, cellular, ethernet, bluetooth }
enum LinkRole { aggregate, backupOnly, disabled }
enum TunnelPhase {
  idle, preparing, discoveringLinks, handshaking,
  bonded, degraded, singlePath, reconnecting, failed, disconnecting
}

class LinkSnapshot {
  late String id;
  late LinkTransport transport;
  late LinkRole role;
  late String state;          // "ready", "probing", "lost", "blocked"
  late double downMbps;
  late double upMbps;
  late int rttMs;
  late double lossPercent;
  late int bytesUsedToday;
}

/// Errors cross the bridge as CODES, never as exception text.
class ErrorEvent {
  late String code;           // e.g. "SRV-001"
  late Map<String, String?> context;  // redacted, structured details
  late int timestampMs;
}

class TunnelSnapshot {
  late TunnelPhase phase;
  late List<LinkSnapshot?> links;
  late double bondedDownMbps;
  late double bondedUpMbps;
  late String strategy;       // "bonded", "best-single", "direct"
  late String? strategyReason;
  ErrorEvent? activeError;
}

@HostApi()
abstract class BondHostApi {
  void connect(String serverId);
  void disconnect();
  void setLinkRole(String linkId, LinkRole role);
  void setLinkBudgetMb(String linkId, int? megabytes);
  void setFailMode(bool strict);
  TunnelSnapshot currentSnapshot();
  bool isVpnPermissionGranted();
  void requestVpnPermission();     // result arrives as an event
}
```

Streams (`TunnelSnapshot` every ~500 ms while visible, `ErrorEvent` immediately) go over an `EventChannel`. The Flutter side stops listening when backgrounded to save battery; the service keeps working.

### 7.3 Kotlin core modules

| Module | Responsibility |
|---|---|
| `BondVpnService : VpnService` | Establishes the TUN interface, owns the engine lifecycle, shows the foreground notification, calls `setUnderlyingNetworks()` with the bonded networks |
| `NetworkOrchestrator` | Registers `NetworkCallback`s per transport; keeps cellular alive with `requestNetwork`; creates and destroys **Paths** as networks appear and vanish |
| `LinkRegistry` | Holds `Path` objects (id, transport, `Network`, bound `DatagramSocket`, stats, role, state) |
| `HealthMonitor` | Sends probes per path, computes RTT, jitter, loss, estimates rate; emits path-state changes |
| `Scheduler` | Chooses a path per outbound packet (section 10) |
| `TunnelEngine` | Reader thread (TUN to scheduler to socket) and one receiver thread per path (socket to decrypt to reorder to TUN) |
| `SessionManager` | Talks to the control plane, performs key agreement, rekeys, refreshes tokens |
| `TunnelStateMachine` | Single source of truth for `TunnelPhase` and legal transitions |
| `ErrorMapper` | Converts low-level exceptions into `TunnelError` codes |

### 7.4 Managing links on Android

Core calls (verify exact behaviour on-device in Phase 0):

```kotlin
// 1. Ask Android to keep a specific kind of network up (even if another is default)
val req = NetworkRequest.Builder()
    .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
    .addTransportType(NetworkCapabilities.TRANSPORT_CELLULAR)
    .build()
cm.requestNetwork(req, cellularCallback)   // onAvailable(network) gives us the handle

// 2. Create a socket for the tunnel, keep it out of our own VPN, pin it to that link
val sock = DatagramSocket()
vpnService.protect(sock)        // tunnel traffic must not loop back into the TUN
network.bindSocket(sock)        // route this socket over exactly this link
sock.connect(serverAddress)
```

**Per-transport notes**

| Transport | How | Caveats |
|---|---|---|
| Wi-Fi | `TRANSPORT_WIFI` request | Captive portals: detect with `NET_CAPABILITY_VALIDATED` and show a "sign in to Wi-Fi" UI instead of using the link |
| Cellular | `TRANSPORT_CELLULAR` request | Android may tear it down when Wi-Fi is active unless explicitly requested. Only the **data SIM** is available (DSDS). Respect data saver and roaming |
| USB Ethernet (OTG) | Appears as `TRANSPORT_ETHERNET` when the OS recognises the adapter | **Chipset and ROM dependent**. Declare `uses-feature android.hardware.usb.host` with `required=false`. Test specific adapters early |
| Bluetooth PAN | `TRANSPORT_BLUETOOTH` | Experimental; the other device must offer PAN; low throughput; default role `backupOnly` |
| Second phone | Joins its hotspot over Wi-Fi (appears as another Wi-Fi network) | Android usually allows only one Wi-Fi at a time on many devices, so the relay may need to use **USB tethering or Ethernet** instead. Treat Wi-Fi+Wi-Fi as research |

Always: call `setUnderlyingNetworks()` on the VPN so the OS reports metered/validated state correctly, and handle `onLost`, `onCapabilitiesChanged` and `onLinkPropertiesChanged` for every path.

### 7.5 Packet flow

**Uplink (phone to internet)**
```
App traffic
  -> TUN fd read (dedicated thread, pooled direct buffers)
  -> classify (DNS, SYN, small, bulk)
  -> Scheduler picks Path
  -> frame header (session, path, packet number) + AEAD encrypt
  -> that Path's bound UDP socket
  -> (carrier / Wi-Fi / Ethernet)
  -> VPS bondd
```

**Downlink (internet to phone)**
```
VPS bondd Scheduler picks the Path for each return packet
  -> UDP to the phone's address on that Path
  -> Path receiver thread: parse header, replay check, decrypt
  -> Reorder buffer (by packet number, adaptive timeout)
  -> TUN fd write
  -> App
```

Performance rules for the hot path: no per-packet allocation, reuse buffers, avoid logging in the loop, batch syscalls where possible, and keep crypto objects per thread.

### 7.6 Connection state machine

```mermaid
stateDiagram-v2
  [*] --> Idle
  Idle --> Preparing: user taps Connect
  Preparing --> DiscoveringLinks: VPN permission granted
  Preparing --> Failed: permission denied
  DiscoveringLinks --> Handshaking: at least 1 link ready
  DiscoveringLinks --> Failed: no usable links after timeout
  Handshaking --> Bonded: 2 or more paths healthy
  Handshaking --> SinglePath: only 1 path healthy
  Handshaking --> Reconnecting: server unreachable
  Bonded --> Degraded: a path is unhealthy
  Degraded --> Bonded: path recovered
  Degraded --> SinglePath: only 1 path left
  SinglePath --> Bonded: second path recovered
  Bonded --> Reconnecting: all paths lost or session invalid
  SinglePath --> Reconnecting: last path lost
  Reconnecting --> Handshaking: backoff elapsed
  Reconnecting --> Failed: retries exhausted
  Failed --> Idle: user dismisses or retries
  Bonded --> Disconnecting: user taps Disconnect
  Degraded --> Disconnecting: user taps Disconnect
  SinglePath --> Disconnecting: user taps Disconnect
  Disconnecting --> Idle
```

Only `TunnelStateMachine` may change phase. Illegal transitions throw in debug and are logged and ignored in release.

---

## 8. Backend design

### 8.1 Two planes

| Plane | Protocol | Binary | Purpose |
|---|---|---|---|
| **Control** | HTTPS (TLS 1.3), JSON/OpenAPI | `cmd/api` | Identity, key agreement, server directory, config, quotas, telemetry |
| **Data** | UDP | `cmd/bondd` | Carry encrypted tunnel packets |

Keeping them separate lets you scale, secure and deploy each independently, and keeps the hot path free of database calls.

### 8.2 Control plane API (v1)

| Endpoint | Purpose |
|---|---|
| `POST /v1/devices` | Register a device; returns device id and refresh token |
| `POST /v1/auth/refresh` | Rotate access token |
| `GET /v1/servers` | Regions with load and probe address (client measures RTT itself) |
| `POST /v1/sessions` | Body: client X25519 public key, device id, capabilities. Response: server public key, session id, inner IP, MTU, data-plane endpoints, expiry |
| `POST /v1/sessions/{id}/rekey` | Fresh key agreement for long sessions |
| `DELETE /v1/sessions/{id}` | Graceful end |
| `GET /v1/config` | Remote tunables: probe interval, scheduler parameters, feature flags |
| `POST /v1/telemetry` | Opt-in, aggregate, redacted |
| `GET /healthz`, `GET /metrics` | Health and Prometheus metrics (not public) |

All errors return a stable shape so the client can map them without parsing text:

```json
{ "error": { "code": "SRV-004", "retryable": false, "retryAfterSec": null, "context": { "quotaResetAt": "2026-12-01T00:00:00Z" } } }
```

### 8.3 Data plane protocol (v1)

**Outer packet (UDP payload)**

```
+------+------+--------+----------+------------------+----------------------+
| Ver  | Type | PathID | Reserved | SessionID (8 B)  | PacketNumber (8 B)   |
| 1 B  | 1 B  | 1 B    | 1 B      |                  | monotonic per sender |
+------+------+--------+----------+------------------+----------------------+
| AEAD ciphertext (inner IP packet or control frame) | Auth tag (16 B)       |
+-----------------------------------------------------------------------------+
```

- **Types:** `DATA`, `PROBE`, `PROBE_ACK` (carries timestamps and receive counters), `CONTROL` (add/remove path, rekey notice), `CLOSE`.
- **AEAD:** ChaCha20-Poly1305; header is authenticated as associated data; nonce is derived from direction and packet number (never reused).
- **Replay protection:** sliding window bitmap per session, shared across paths.
- **Key agreement (v1):** ephemeral X25519 exchanged inside the authenticated HTTPS `POST /v1/sessions`; HKDF derives separate keys per direction. Rekey every N minutes or N GB. (v2 option: in-band Noise handshake.)
- **Session identity:** by `SessionID`, **not** by source IP, so a path changing address (Wi-Fi roam, new CGNAT mapping) does not break the session. The server learns each path's latest source address from authenticated packets.
- **MTU:** start the inner MTU conservatively (about 1280), then probe upward without relying on ICMP; the client and server both lower it if probes fail.
- **Anti-amplification and abuse:** the server only replies to authenticated packets; unauthenticated packets are dropped silently.

### 8.4 Server pipeline

```mermaid
flowchart LR
  A["UDP sockets (batch read)"] --> B["Parse header"]
  B --> C["Session lookup"]
  C --> D["Replay check"]
  D --> E["Decrypt"]
  E --> F["Reorder buffer"]
  F --> G["TUN write"]
  G --> H["Linux NAT (nftables)"]
  H --> I(("Internet"))
  I --> J["Conntrack return"]
  J --> K["TUN read"]
  K --> L["Per-session scheduler"]
  L --> M["Encrypt and send on chosen path"]
```

**Host setup essentials (Linux)**

```bash
sysctl -w net.ipv4.ip_forward=1
# NAT out of the public interface (use nftables in production)
iptables -t nat -A POSTROUTING -s 10.8.0.0/16 -o eth0 -j MASQUERADE
# Egress safety: clients must not reach the server's own network
iptables -A FORWARD -s 10.8.0.0/16 -d 10.0.0.0/8     -j DROP
iptables -A FORWARD -s 10.8.0.0/16 -d 169.254.0.0/16 -j DROP   # cloud metadata
iptables -A FORWARD -s 10.8.0.0/16 -p tcp --dport 25 -j DROP   # outbound SMTP abuse
```

Also plan for: IPv6 policy (see section 13), DNS resolver on the server (for example `unbound` at the tunnel gateway), conntrack table sizing, and per-session rate limits.

### 8.5 Deployment and scaling
- **MVP:** one small VPS (2 vCPU, 2 to 4 GB RAM) in Mumbai or Chennai, Docker Compose, Caddy or nginx in front of the API, bondd bound directly to a UDP port.
- **Pick provider by:** port speed, monthly traffic cap, UDP friendliness, and ability to allow VPN/relay use under its terms.
- **Scale-out:** stateless API behind a load balancer; bondd scales by **sharding sessions across servers** (a session lives on exactly one server). The `GET /v1/servers` directory steers clients.
- **Capacity rule of thumb:** one core handles a few hundred Mbps of AEAD plus NAT; measure with `iperf3` before promising numbers.
- **Resilience:** health checks, systemd or container restart policies, and a **drain mode** (stop accepting new sessions, let existing ones end) for upgrades.

---

## 9. End-to-end connect flow

```mermaid
sequenceDiagram
  actor U as User
  participant F as Flutter UI
  participant K as Kotlin core
  participant OS as Android OS
  participant A as Control API
  participant D as bondd (data plane)

  U->>F: Tap Connect
  F->>K: connect(serverId)
  K->>OS: VpnService.prepare()
  OS-->>U: System VPN consent dialog
  U-->>OS: Allow
  OS-->>K: Permission granted
  K->>OS: requestNetwork() per transport
  OS-->>K: onAvailable(Network) for each live link
  K->>A: POST /v1/sessions (client public key)
  A-->>K: server public key, session id, inner IP, MTU
  K->>K: Derive keys (X25519 + HKDF)
  K->>OS: Builder.establish() creates TUN
  K->>D: PROBE on every bound path
  D-->>K: PROBE_ACK (RTT, rate hint)
  K-->>F: Snapshot (phase = bonded or singlePath)
  F-->>U: Dashboard shows live links
  Note over K,D: Steady state: data flows over all healthy paths,<br/>health probes run continuously
```

Failure at any step produces a `TunnelError` code (section 12); the flow never throws raw exceptions into the UI.

---

## 10. Scheduling and reordering

### 10.1 Link roles and policies
| Role | Behaviour |
|---|---|
| Aggregate | Always eligible for traffic |
| Backup only | Used only when no Aggregate path is healthy, or the user turns on "boost" |
| Disabled | Never used |

Extra policies: per-link **data budget** (stop or demote at the limit), **use only if Wi-Fi is slower than X Mbps**, **avoid on roaming**, **unmetered first**. In India, with common daily data caps, these matter as much as raw speed.

### 10.2 Scheduler evolution
1. **v1: weighted round robin** by measured rate. Simple and predictable.
2. **v2: earliest-completion-first.** For each packet choose the path minimising `(queued_bytes + packet_len) / estimated_rate + RTT/2`. This is the same idea as ECF-style multipath schedulers.
3. **v3: latency-critical duplication.** DNS, TCP SYN and tiny packets can be sent on the two best paths; the receiver drops the duplicate by packet number.
4. **v3+: reordering-aware (BLEST-style)** logic to avoid sending on a slow path if it would block the head of line.

```text
on_outbound(packet):
    if packet.is_latency_critical and redundancy_enabled:
        send(packet, best_path); send(packet, second_best_path); return
    candidates = [p for p in paths if p.state == HEALTHY and p.role != DISABLED
                                      and p.budget_ok and p.queue_bytes < p.queue_cap]
    if not candidates: candidates = backup_paths
    chosen = argmin over candidates of (p.queue_bytes + packet.len) / p.est_rate + p.rtt / 2
    send(packet, chosen)
```

### 10.3 Rate estimation
The receiver reports per-path receive counters and timestamps in `PROBE_ACK` frames; the sender maintains an EWMA of delivery rate and periodically probes upward. Inner TCP already performs congestion control, so the tunnel does **not** retransmit; it only avoids overfilling slow paths (which would cause bufferbloat).

### 10.4 Reorder buffer
- Holds out-of-order packets keyed by packet number.
- Release timeout is adaptive: roughly the largest RTT difference between active paths plus jitter, capped (start with 150 ms).
- A packet that misses the window is dropped; TCP will recover. Track "late drops" as a health metric; if it climbs, demote the slow path.

### 10.5 Smart mode
Every 30 to 60 seconds (and on path changes) compare recent bonded goodput and latency against the best single path. If bonding is not clearly better (for example, less than 10% gain or higher tail latency), switch to **best-single** and tell the user why. Re-test periodically.

---

## 11. Failure modes and fallback ladder

### 11.1 Ladder

```mermaid
flowchart TD
  A["Bonded: 2+ healthy paths"] -->|"a path degrades"| B["Degraded: bad path demoted or dropped"]
  B -->|"recovers"| A
  B -->|"only one path remains"| C["Single path through the tunnel"]
  C -->|"tunnel session broken"| D["Reconnect with backoff and jitter"]
  D -->|"UDP blocked or timing out"| E["Alternate transport: TCP on 443 or other port"]
  E -->|"region or server unhealthy"| F["Switch to next best server region"]
  F -->|"all servers fail"| G{"Fail mode"}
  G -->|"Keep me online (default)"| H["Direct connection, tunnel off, visible banner"]
  G -->|"Strict privacy"| I["Block traffic and show full-screen explanation"]
  D -->|"recovered"| C
```

**Fail-open vs fail-closed:** this app is about speed, not anonymity, so the default is **fail-open** ("keep me online") with a clear, persistent banner. A **strict** setting blocks traffic instead, for users who prefer that.

### 11.2 Failure catalogue

| # | Failure | Detection | Automatic response | User-visible result |
|---|---|---|---|---|
| 1 | One link lost | `onLost`, 3 missed probes | Remove path, reroute queued packets | Link card turns grey, small banner, speed drops |
| 2 | Link up but no internet (captive portal, dead gateway) | No `VALIDATED`, probe timeout | Mark `blocked`, keep retrying slowly | Card shows "Sign in required" or "No internet on this link" |
| 3 | Cellular torn down by OS | Callback lost while Wi-Fi active | Re-request cellular | Brief "reconnecting mobile data" state |
| 4 | Path changes IP (roaming, CGNAT rebinding) | Authenticated packet from new source | Update path endpoint server-side, re-probe | None |
| 5 | UDP blocked on a network | Handshake or probes fail only on that path | Try TCP/443 fallback transport for that path | Info chip "using compatibility mode" |
| 6 | Server unreachable | Control API or probes time out | Exponential backoff, then next region | "Reconnecting", then region switch notice |
| 7 | Server overloaded | `SRV-003`, high RTT | Move to another region | Brief notice |
| 8 | Auth or token expired | 401 | Silent refresh; if refresh fails, re-register | Sign-in sheet only if needed |
| 9 | Quota exceeded | `SRV-004` | Disconnect tunnel, fail mode applies | Full-screen usage screen |
| 10 | MTU black hole | Large packets lost, small pass | Lower inner MTU, re-probe | None (silent) |
| 11 | Bonded slower than single | Smart mode metrics | Switch to best-single | Banner "Using your fastest link only, because..." |
| 12 | Another VPN takes over or user revokes permission | `onRevoke()` | Stop engine cleanly | Banner "Another VPN is active" with Reconnect |
| 13 | Service killed by battery management | Desired-state flag set but service absent on next launch | Restart service if allowed | Recovery screen with OEM-specific steps |
| 14 | App or native crash | Uncaught-exception handler wrote a marker | Clean start | "NetFuse recovered from a problem" screen with Send diagnostics |
| 15 | Clock skew | Handshake rejects timestamps | Re-sync using server time from API | Silent, or "Check your date and time" |
| 16 | Key or handshake verification failure | Crypto error | **Never retry silently**; stop | Security warning screen |
| 17 | Memory pressure, thread starvation | Queue overflow metrics | Shed load, shrink buffers | Possible "high load" chip |
| 18 | USB adapter unplugged or unsupported | `onLost`, USB detach | Remove path | Card removed with a short toast |
| 19 | Bluetooth PAN drops | `onLost` | Remove path | Card greyed |
| 20 | Data cap on a link reached | Budget counter | Demote or disable that path | Card shows "Budget reached" |

### 11.3 Long-term issues to plan for now
- **Android version changes:** VPN, foreground-service and background-network policies change almost every release. Add a CI matrix over several API levels and read release notes each year.
- **OEM variability:** vendor ROMs (including vivo/iQOO's) manage background apps aggressively. Maintain an in-app **"Keep NetFuse running"** guide per brand, and test on at least three OEMs.
- **Carrier behaviour:** some carriers throttle UDP or rate-limit VPN-like patterns. Keep the TCP/443 fallback and make the transport pluggable.
- **Protocol evolution:** version byte, feature flags and capability negotiation from day one, so old apps keep working with new servers.
- **Server cost and abuse:** per-account quotas, rate limits, egress filters, and anomaly alerts before opening to others.

---

## 12. Error handling and UX

### 12.1 Principles
1. **Never show an exception message, stack trace or raw error code as the main content.** Codes appear only in a small "Details" area for support.
2. **Every error answers three questions:** what happened, why it matters, what can I do now.
3. **Prefer silent recovery.** Only surface what the user can act on or must know.
4. **Choose the lightest UI that fits** (table below).
5. **Be honest about uncertainty.** "We couldn't reach the server" is better than a guessed cause.
6. **All strings localised** (English first; add Hindi and Telugu early if your users need them).
7. **Errors are data.** Kotlin emits typed codes with redacted context; Flutter owns wording, illustration and actions.

### 12.2 Severity and presentation

| Severity | Example | UI pattern | Dismissible |
|---|---|---|---|
| Info | "Using compatibility mode on Wi-Fi" | Chip on the affected card | Yes |
| Warning | One link lost, still connected | Inline banner at top of dashboard | Yes, reappears if state recurs |
| Actionable | VPN permission needed | Bottom sheet with primary action button | Yes |
| Blocking | No usable links, server unreachable after retries | Full-screen state with illustration and steps | Via action only |
| Security | Verification failure | Full-screen warning, no auto-retry | Via action only |
| Background | Tunnel dropped while app is closed | Notification with a clear action | Yes |

### 12.3 Error pipeline

```mermaid
flowchart LR
  A["Kotlin: exception or failed check"] --> B["ErrorMapper to TunnelError (code, retryable, context)"]
  B --> C["Bridge: ErrorEvent (no text)"]
  C --> D["Flutter: AppFailure (sealed class)"]
  D --> E["ErrorPresenter chooses severity and UI pattern"]
  E --> F["Localised copy, illustration, actions"]
  F --> G["User action: Retry, Fix, Switch region, Send diagnostics"]
  G --> H["Command back to Kotlin core"]
```

### 12.4 Kotlin: typed errors (no UI text)

```kotlin
sealed class TunnelError(val code: String, val retryable: Boolean) {
    data object NoUsableLinks        : TunnelError("NET-001", true)
    data object OnlyOneLink          : TunnelError("NET-002", false)
    data class  LinkNoInternet(val linkId: String)   : TunnelError("NET-003", true)
    data object VpnPermissionDenied  : TunnelError("VPN-001", false)
    data object VpnRevoked           : TunnelError("VPN-002", true)
    data object ServerUnreachable    : TunnelError("SRV-001", true)
    data object AuthExpired          : TunnelError("SRV-002", true)
    data object ServerBusy           : TunnelError("SRV-003", true)
    data class  QuotaExceeded(val resetAt: String?)  : TunnelError("SRV-004", false)
    data object HandshakeRejected    : TunnelError("SEC-001", false)
    data object ServiceKilled        : TunnelError("SYS-001", true)
    data object CrashRecovered       : TunnelError("SYS-002", false)
    data class  Unknown(val cause: String) : TunnelError("GEN-000", true)
}

object ErrorMapper {
    fun from(t: Throwable): TunnelError = when (t) {
        is java.net.UnknownHostException, is java.net.SocketTimeoutException -> TunnelError.ServerUnreachable
        is javax.crypto.AEADBadTagException -> TunnelError.HandshakeRejected
        is SecurityException -> TunnelError.VpnPermissionDenied
        else -> TunnelError.Unknown(t.javaClass.simpleName)   // class name only, never message
    }
}
```

### 12.5 Flutter: failures and presentation

```dart
// core/error/app_failure.dart
sealed class AppFailure {
  const AppFailure(this.code);
  final String code;
}
class NoUsableLinks extends AppFailure { const NoUsableLinks() : super('NET-001'); }
class VpnPermissionDenied extends AppFailure { const VpnPermissionDenied() : super('VPN-001'); }
class ServerUnreachable extends AppFailure { const ServerUnreachable() : super('SRV-001'); }
class QuotaExceeded extends AppFailure {
  const QuotaExceeded(this.resetAt) : super('SRV-004');
  final DateTime? resetAt;
}
class UnknownFailure extends AppFailure { const UnknownFailure() : super('GEN-000'); }

// features/errors/error_presentation.dart
enum Surface { chip, banner, sheet, fullScreen, securityScreen }

class ErrorPresentation {
  const ErrorPresentation({
    required this.surface,
    required this.title,        // localised
    required this.message,      // localised, plain language
    this.primary,               // main recovery action
    this.secondary,
    this.illustration,
    this.supportCode,           // shown small under "Details"
  });
  final Surface surface;
  final String title, message;
  final ErrorAction? primary, secondary;
  final String? illustration, supportCode;
}

ErrorPresentation present(AppFailure f, AppLocalizations l10n) => switch (f) {
  NoUsableLinks() => ErrorPresentation(
      surface: Surface.fullScreen,
      title: l10n.errNoLinksTitle,        // "You're offline"
      message: l10n.errNoLinksBody,       // "Turn on Wi-Fi or mobile data and we'll reconnect automatically."
      primary: ErrorAction.openNetworkSettings,
      secondary: ErrorAction.runDiagnostics,
      illustration: 'assets/err/offline.svg',
      supportCode: f.code),
  VpnPermissionDenied() => ErrorPresentation(
      surface: Surface.sheet,
      title: l10n.errVpnPermTitle,        // "One permission needed"
      message: l10n.errVpnPermBody,       // "Android needs your OK to route traffic through NetFuse. We never read your content."
      primary: ErrorAction.requestVpnPermission,
      supportCode: f.code),
  // ...one branch per failure, exhaustively checked by the compiler
  _ => genericRecoverable(f, l10n),
};
```

The `sealed` hierarchy means the compiler forces a presentation for every new failure type.

### 12.6 Global safety nets
- **Flutter:** `FlutterError.onError`, `PlatformDispatcher.instance.onError`, and `runZonedGuarded` convert anything unexpected into `UnknownFailure`, which shows a friendly "Something went wrong" screen with **Retry** and **Send diagnostics**.
- **Kotlin:** `Thread.setDefaultUncaughtExceptionHandler` writes a small crash marker (code, timestamp, redacted info). On next start, a **recovery screen** explains what happened and offers to reconnect.
- **Bridge:** every `HostApi` call is wrapped; failures return typed errors, never throw raw platform exceptions into Dart.
- **Network calls:** the API client maps HTTP and timeout problems to `AppFailure` in one place.

### 12.7 Error catalogue with UX

| Code | Trigger | Auto-recovery | UI | Primary action |
|---|---|---|---|---|
| NET-001 | No usable links | Watch for networks, reconnect when one appears | Full screen: "You're offline" + checklist | Open network settings |
| NET-002 | Only one link | None | Info banner: "Add another connection to start bonding" | Show how to enable Wi-Fi or mobile data |
| NET-003 | Link has no internet | Slow re-probe | Card state "No internet on this link" | Open Wi-Fi sign-in (captive portal) |
| VPN-001 | VPN permission denied | None | Bottom sheet explaining why | Grant permission |
| VPN-002 | Another VPN or revoke | None | Banner "Another VPN took over" | Reconnect |
| SRV-001 | Server unreachable | Backoff, TCP fallback, region switch | Banner "Reconnecting..." then full-screen if exhausted | Retry, Change region |
| SRV-002 | Auth expired | Silent refresh | Sign-in sheet only if refresh fails | Sign in again |
| SRV-003 | Server busy | Switch region | Brief notice | None |
| SRV-004 | Quota exceeded | None | Full screen with reset date | Manage plan |
| SEC-001 | Handshake rejected | **No auto-retry** | Security screen | Contact support, Report |
| SYS-001 | Service killed by OS | Restart if allowed | Recovery screen with brand-specific steps | Open battery settings |
| SYS-002 | Crash recovered | Clean start | "Recovered from a problem" | Send diagnostics |
| PERF-001 | Bonding slower than single | Switch to best-single | Info banner with reason | Force bonding (advanced) |
| USB-001 | Adapter not recognised | None | Toast + help link | Show supported adapters |
| BT-001 | PAN failed | Retry later | Card state | Open Bluetooth settings |
| GEN-000 | Unknown | One retry | Friendly generic screen | Retry, Send diagnostics |

### 12.8 UX details that matter
- **Skeleton and empty states** for every list (no links, no usage yet).
- **Optimistic but honest connect:** show "Connecting..." immediately; if it takes over 8 s, show a progress explanation (which step it is on).
- **Accessibility:** error icons paired with text, screen-reader labels, sufficient contrast, no colour-only status.
- **Notification copy** reviewed like UI copy; actions must work without opening the app.
- **Support code** (for example `SRV-001`) in small text with a Copy button; never the only message.

---

## 13. Security and privacy

### Threat model (summary)
| Threat | Mitigation |
|---|---|
| Eavesdropping on any link (public Wi-Fi, carrier) | AEAD encryption end to end between phone and server |
| Tampering, replay | Authenticated headers, sliding replay window, per-direction keys |
| Server impersonation | Server public key delivered over authenticated TLS; consider certificate pinning for the API |
| Stolen device or token | Short-lived access tokens, device revocation, Keystore-backed secrets |
| Abuse of your server as an open relay | Auth required, quotas, rate limits, egress filtering, SMTP block |
| Server compromise | Minimal software on host, SSH keys only, automatic security updates, no payload logs, separate API and data hosts as you grow |
| Traffic leaks while the tunnel is up | Route IPv6 into the TUN and either tunnel it or drop it; set DNS to the tunnel resolver; keep tunnel sockets `protect()`ed |

### Privacy commitments to design in
- The server sees decrypted traffic (it is the exit node). Say so plainly in the privacy policy.
- No payload or destination logging. Keep only the counters required for quotas and health.
- Telemetry is **opt-in**, aggregate and redacted. Diagnostics bundles strip IPs and identifiers by default and are shown to the user before sharing.
- Do not store secrets in Dart or plain SharedPreferences.

### Secure development practices
- Fuzz the packet parser (client and server).
- Test vectors for the protocol in `proto/`, run on both implementations.
- Dependency scanning and pinned versions.
- No custom cryptographic primitives. Get an independent review before any public launch.

---

## 14. Legal and store policy

This is a planning note, **not legal advice**. Talk to a qualified lawyer before offering the service to others.

- **Google Play:** apps using `VpnService` must follow Play's VPN policy and complete the required declaration; core functionality must be genuinely VPN/tunnel related. Re-read the current policy before each release.
- **Disclosure:** explain clearly (in-app and policy) what data the server can see and what is logged.
- **Hosting terms:** confirm your VPS provider allows VPN/relay workloads.
- **India:** regulators have issued directions affecting VPN service providers' record-keeping (CERT-In, 2022). If you ever operate this for the public, verify the current requirements. For personal or small-group use the exposure is different, but confirm.
- **Content and abuse:** terms of service, an abuse contact, and a takedown process before opening access.
- **Licences:** track licences of every dependency (especially if you embed code from open-source bonding projects).

---

## 15. Observability and diagnostics

### Client
- In-app live metrics (per path: rate, RTT, jitter, loss, late-drop rate, queue depth).
- Ring-buffer structured log (levels, event codes, no payloads), exportable.
- **Self-test** button: probes each link, then the server, measures MTU, checks DNS and IPv6 leak status, and reports results in plain language.
- Optional crash reporting with PII scrubbing (opt-in).

### Server
- Prometheus metrics: sessions, paths per session, goodput, drops, reorder-buffer occupancy, handshake failures, CPU, conntrack usage.
- Structured logs (JSON) without user payloads; session ids hashed.
- Dashboards and alerts: handshake failure spike, CPU above threshold, egress saturation, conntrack near limit.
- Synthetic probe from another region every minute.

### Support workflow
User taps **Send diagnostics**, sees exactly what will be shared, and gets a short support code. Support can correlate that code with server-side hashed session data.

---

## 16. Testing strategy

| Level | What | Tools |
|---|---|---|
| Unit | Scheduler, reorder buffer, replay window, packet codec, state machine, error mapper, error presentation | Kotlin JUnit, Go `testing`, Flutter `test` |
| Property and fuzz | Packet parser, reorder logic with random loss and reordering | Go fuzzing, Kotlin property tests |
| Protocol | Shared test vectors run against Kotlin and Go implementations | `proto/` fixtures |
| Widget and golden | Every error surface and every dashboard state, in light and dark, at multiple text scales | Flutter widget and golden tests |
| Integration (device) | Real phone: connect, kill a link, restore, kill the app UI, reconnect | `integration_test`, Android instrumentation |
| Network emulation | Loss, delay, jitter, bandwidth caps per path | `tc netem` and `tbf` on the server side or a lab router |
| Performance | `iperf3` through the tunnel (single and many flows), CPU, memory, battery (Battery Historian) | Scripted benchmarks |
| Compatibility | Several Android versions and OEM ROMs, several USB Ethernet adapters | Device lab, Firebase Test Lab where useful |
| Soak | 24 to 72 hour sessions with random link flapping | Chaos script |
| Security | Replay, truncation, bit-flip tests; basic penetration test | Custom tests, external review |

**Example lab commands (server or lab host)**

```bash
# Add 40 ms delay, 10 ms jitter, 1% loss to one path's interface
tc qdisc add dev eth1 root netem delay 40ms 10ms loss 1%
# Cap one path at 20 Mbit/s
tc qdisc add dev eth2 root tbf rate 20mbit burst 32kbit latency 400ms
# Throughput through the tunnel (many flows)
iperf3 -c 10.8.0.1 -P 8 -t 60
```

**Chaos checklist:** pull a link every 20 to 60 seconds; toggle airplane mode; swap Wi-Fi networks; kill the Flutter process; revoke VPN permission; block UDP; throttle a path to 1 Mbps; fill the server's conntrack.

---

## 17. Delivery roadmap

Estimates assume **one engineer working full time**; double them for part-time or study-schedule work. Each phase ends with an **exit gate**; do not start the next phase until it passes.

| Phase | Duration | Scope | Exit gate |
|---|---|---|---|
| **0. Feasibility spikes** | 2 weeks | (a) iQOO 15R holds Wi-Fi and cellular simultaneously and two sockets bound to different networks both reach a test server. (b) `protect()` plus `bindSocket()` works inside an active `VpnService`. (c) USB Ethernet adapter appears as a network. (d) Bluetooth PAN behaviour. (e) Baseline: Glorytun or OpenMPTCProuter's server with simple client tests | Written results for each spike; go/no-go on each link type |
| **1. Walking skeleton** | 4 weeks | Go server with single-path tunnel, TUN and NAT; Kotlin `VpnService` and engine; Flutter Connect button and status; control API with device registration and key agreement | Phone browses the web through the VPS; connect and disconnect are reliable |
| **2. Multipath core** | 4 weeks | Multiple paths per session, sequence numbers, reorder buffer, probes, weighted round robin, per-link cards | Two links give measurable aggregate gain with many flows; killing a link keeps connections alive |
| **3. Resilience and error UX** | 3 weeks | State machine hardening, backoff and region failover, TCP/443 fallback, full error catalogue UI, recovery screens, crash markers | Chaos checklist passes; every code in section 12.7 has a tested screen |
| **4. Performance and smart behaviour** | 3 weeks | Earliest-completion scheduler, Smart mode, MTU probing, buffer pooling, profiling, optional Rust hot path | Meets throughput and battery targets or has a documented plan |
| **5. Hardening and beta** | 3 weeks | Security review, fuzzing, telemetry (opt-in), onboarding polish, OEM guides, closed beta of 10 to 20 users | Crash-free sessions above 99%, no critical bugs for one week |
| **6. Extensions** | Ongoing | USB Ethernet and Bluetooth roles, relay-phone mode, per-app routing, Multipath QUIC evaluation, iOS study | Per-feature gates |

**Suggested order of first commits**
1. Spike app that opens two bound UDP sockets and logs round trips.
2. Echo server in Go.
3. Add `VpnService` with a pass-through TUN.
4. Encrypt, then add the second path.
5. Only then build the polished Flutter UI around real data.

---

## 18. Risk register

| # | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| R1 | Android blocks or behaves differently for simultaneous networks on some devices | Medium | High | Phase 0 spike on target phone; capability detection at runtime; graceful single-path mode |
| R2 | Gain is small for typical use (single-flow downloads) | High | Medium | Set expectations; Smart mode; focus marketing on reliability and multi-flow speed |
| R3 | Server bandwidth or CPU becomes the bottleneck | Medium | High | Measure early; choose provider by port speed; Rust or kernel-bypass only if proven necessary |
| R4 | OEM background restrictions kill the service | High | High | Foreground service, user guides, recovery screens, test on several brands |
| R5 | Kotlin throughput insufficient | Medium | Medium | Profile; pooling and batching; Rust core behind a stable interface |
| R6 | Protocol bug (reordering, replay window, rekey) causes stalls | Medium | High | Test vectors, fuzzing, soak tests, protocol versioning |
| R7 | Carrier or network blocks UDP | Medium | Medium | TCP/443 fallback transport, pluggable transports |
| R8 | Security flaw in custom tunnel | Low to medium | Very high | Standard primitives only; external review before public launch |
| R9 | Play Store VPN policy rejection | Medium | High | Read policy early; transparent disclosures; sideload or beta distribution as fallback |
| R10 | Data-cost surprises for users | Medium | High | Budgets, warnings, backup-only defaults for cellular |
| R11 | Legal or abuse exposure from running an exit server | Medium | High | Auth and quotas, egress filtering, terms, legal advice before public use |
| R12 | Scope creep (iOS, many transports, per-app routing) | High | Medium | Phase gates; non-goals in section 1 |
| R13 | USB Ethernet or Bluetooth unreliable across hardware | High | Low to medium | Mark experimental; compatibility list |
| R14 | Single developer bus factor | Medium | Medium | ADRs, tests, automated builds, runbooks |

---

## 19. Success metrics

| Metric | Target |
|---|---|
| Bonded goodput (many flows, two similar links) | At least 1.6x the best single link |
| Bonded goodput with unequal links | Never worse than the best single link (Smart mode guarantees this) |
| Failover time after a link loss | Under 2 s, with existing TCP connections surviving |
| Session setup time | Under 3 s on a good network |
| Added latency vs best single path | Under 15 ms |
| Battery overhead while bonding | Under 8% per hour (validate) |
| Crash-free sessions | Above 99.5% |
| Raw error text shown to users | **Zero** (enforced by tests and lint rule) |
| Error screens with a clear action | 100% of catalogued errors |

---

## 20. Open questions

1. Minimum Android version to support (decide after Phase 0).
2. Is the app for personal use, a small group, or a public product? (Drives auth, billing, legal, scaling.)
3. Which relay-phone method is most reliable (hotspot, USB tethering, Ethernet)?
4. Do we need per-app routing (exclude banking apps from the tunnel)?
5. In-band Noise handshake or keep key agreement over HTTPS?
6. Multipath QUIC for v2: build, adopt an existing library, or stay with the custom protocol?
7. Which languages must the UI support at launch?

---

## 21. Appendix

### A. Android manifest essentials

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
<uses-permission android:name="android.permission.CHANGE_NETWORK_STATE" />
<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
<!-- Add Bluetooth permissions only if Phase 0 proves they are required -->

<uses-feature android:name="android.hardware.usb.host" android:required="false" />

<service
    android:name=".vpn.BondVpnService"
    android:permission="android.permission.BIND_VPN_SERVICE"
    android:exported="false">
    <intent-filter>
        <action android:name="android.net.VpnService" />
    </intent-filter>
</service>
<!-- Check current Android docs for the foregroundServiceType required on your target SDK -->
```

### B. VPN builder sketch

```kotlin
val builder = Builder()
    .setSession("NetFuse")
    .addAddress(innerIp, 32)
    .addRoute("0.0.0.0", 0)
    .addRoute("::", 0)               // capture IPv6 too; tunnel or drop, never leak
    .addDnsServer(tunnelDns)
    .setMtu(innerMtu)
    .setBlocking(true)
val tun = builder.establish() ?: throw TunnelException(TunnelError.VpnPermissionDenied)
setUnderlyingNetworks(activeNetworks.toTypedArray())
```

### C. Persisted desired state (survives UI death)
Store `desiredConnected`, `selectedServerId`, link roles and budgets in `DataStore` from the Kotlin side. On service start, process death or boot (if the user opted in), read it and act. Flutter only **observes** and **requests changes**.

### D. Dev environment
- Flutter stable channel, Android Studio with a recent SDK, a physical test phone (emulators cannot test simultaneous real links).
- Go (current stable) and Docker on the server.
- A second device or hotspot for multi-link tests, and a USB OTG Ethernet adapter.
- A lab VPS plus a cheap second region to test failover.

### E. Definition of Done (per feature)
- Unit tests for logic, widget and golden tests for every new UI state.
- Every new failure has a code, a localised message, a presentation and a test.
- No new logs containing payloads or personal data.
- Metrics added for anything that could fail in production.
- Documented in `docs/` and the protocol spec if it changes the wire format.
