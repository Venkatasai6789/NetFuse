# NetFuse Multipath Tunnel Wire Protocol (v1)

> Source of truth for both Kotlin (`app/android/.../tunnel/`) and Go (`server/internal/proto/`).
> All multi-byte integers are **big-endian** (network byte order).

## 1. Outer UDP Frame Layout

```text
 0                   1                   2                   3
 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|   Ver (1 B)   |   Type (1 B)  |  PathID (1 B) | Reserved (1 B)|
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                        SessionID (8 B)                        |
|                                                               |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                 PacketNumber (8 B, monotonic)                 |
|                                                               |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|       AEAD Ciphertext (inner IP packet or control frame)      |
|                           ...                                 |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
|                   Poly1305 Auth Tag (16 B)                    |
|                                                               |
+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
```

- **Header length:** `20 bytes` fixed (`HEADER_LEN = 20`).
- **Ver:** `0x01` (v1). Packets with unknown version are silently dropped.
- **Type:**
  - `0x01` `DATA` — Encrypted inner IPv4/IPv6 packet.
  - `0x02` `PROBE` — Encrypted health probe payload (`clientSendTsMs: uint64`, `mtuPadLen: uint16`, `keyEpoch: uint8`, optional padding for MTU discovery).
  - `0x03` `PROBE_ACK` — Encrypted echo (`echoClientTsMs: uint64`, `serverRecvTsMs: uint64`, `pathRxPackets: uint64`, `pathRxBytes: uint64`, `rateHintBps: uint64`).
  - `0x04` `CONTROL` — Encrypted control frame (`op: uint8` — `0x01 ADD_PATH`, `0x02 REMOVE_PATH`, `0x03 REKEY_NOTICE`, `keyEpoch: uint8`).
  - `0x05` `CLOSE` — Graceful session termination notice.
- **PathID:** `0..255` logical link identifier within the session (`0=wifi`, `1=cellular`, `2=ethernet`, `3=bluetooth`, etc.).
- **Reserved:** `0x00` (flags / key-epoch bit `0x01` toggles between epoch A/B during zero-drop rekey window).
- **SessionID:** `uint64` assigned by `POST /v1/sessions`. Session lookup uses `SessionID` (never source IP), enabling seamless Wi-Fi roam and CGNAT rebinding.
- **PacketNumber:** `uint64` starting at `1`, strictly monotonic per sender across all paths in a session. Never wraps or repeats within a key epoch.

## 2. Key Agreement & AEAD Encryption

1. **Key Agreement:** Ephemeral X25519 keypair generated per session inside authenticated HTTPS `POST /v1/sessions` (and rotated via `POST /v1/sessions/{id}/rekey`).
2. **Key Derivation (HKDF-SHA256):**
   - `shared = X25519(priv, peerPub)` (32 bytes)
   - `salt = clientPublicKey (32 B) || serverPublicKey (32 B)` (64 bytes)
   - `info = "netfuse v1 keys"` (ASCII)
   - `okm = HKDF-SHA256(ikm=shared, salt=salt, info=info, len=64)`
   - `c2sKey = okm[0..32)` (client → server)
   - `s2cKey = okm[32..64)` (server → client)
3. **AEAD Cipher:** `ChaCha20-Poly1305` (RFC 8439, 32-byte key, 12-byte nonce, 16-byte tag).
4. **Nonce:** `0x00000000 (4 B) || PacketNumber (8 B big-endian)`. Because client and server use distinct directional keys (`c2sKey` vs `s2cKey`) and `PacketNumber` is strictly monotonic per sender, `(key, nonce)` is never reused.
5. **Associated Data (AAD):** Exact 20-byte outer header. Any single-bit tamper of Ver, Type, PathID, Reserved, SessionID, or PacketNumber fails tag authentication and causes silent drop.

## 3. Replay Protection & Reordering

- **Replay window:** Sliding bitmap per session (`>=64` packets, 2048-packet ring in production), shared across all paths so duplicated latency-critical packets are dropped automatically. Checked read-only before decrypt; marked **only** after Poly1305 tag verification succeeds.
- **Reorder buffer:** Holds out-of-order decrypted `DATA` packets keyed by `PacketNumber`. Adaptive release timeout `min(150 ms, maxPathRttDiff + 2 * jitter)` with a `10 ms` drain tick. Missed packets increment `lateDrops`.

## 4. TCP/443 Compatibility Fallback Framing

When UDP is blocked on a network, the exact same encrypted frame is sent over TLS/TCP port 443 prefixed by a 2-byte big-endian uint16 length header:

```text
+-----------------+----------------------------------------+
| FrameLen (2 B)  | Standard NetFuse Outer Packet (20+N B) |
+-----------------+----------------------------------------+
```

## 5. Cross-Implementation Test Vectors

Canonical deterministic test vectors live in [`proto/vectors.json`](vectors.json) and are executed by both Go (`server/internal/proto/proto_test.go`) and Kotlin (`app/android/app/src/test/kotlin/com/netfuse/netfuse/ProtocolVectorsTest.kt`).
