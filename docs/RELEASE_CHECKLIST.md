# NetFuse Release Readiness Checklist (`v0.1.0-beta` · Prompt 20 Task 7)

> Every gate below must be checked off before promoting `v0.1.0-beta` to any public or Play Store release track.

---

## 1. Build, Shrinker (R8) & Signing
- [x] `app/android/app/proguard-rules.pro` keeps Pigeon generated codecs (`com.netfuse.netfuse.bridge.**`), Drift/SQLite native bindings, and BouncyCastle provider classes.
- [x] Release signing placeholder documented (current `build.gradle.kts` uses debug signing for local beta APKs; **NO production keystore or passwords committed in Git**).
- [ ] Configure CI/local `key.properties` (gitignored) with release upload keystore before Play Console upload.
- [ ] Run `flutter build apk --flavor device --release` and execute Gate A & `docs/device/15.md`–`19.md` on the minified release APK (`UNVERIFIED`).
- [x] Debug-only network security config (`cleartextTrafficPermitted="true"` for `localhost`/`10.0.2.2`) strictly scoped to `app/android/app/src/debug/`.
- [x] Debug error gallery (`P6`) and debug scenario drawer gated behind `kDebugMode` (tree-shaken out of release builds).

## 2. Privacy, Legal & Google Play Policy (`ARCH` §14, Decision D5)
- [ ] **Legal review of `OB-03` privacy wording (Decision D5):** Current copy transparently states what NetFuse encrypts, never logs, and sends only with opt-in consent. Requires formal privacy counsel sign-off and hosted Privacy Policy URL before store submission.
- [ ] **Google Play `VpnService` Policy Declaration:**
  - App's core user-facing functionality IS multi-link encrypted VPN bonding (`BondVpnService` extending `android.net.VpnService`).
  - Declare `VpnService` usage in Play Console App Content → VPN Service Declaration, providing a screen recording of `OB-05` prominent in-app disclosure + Android system VPN consent dialog.
  - Confirm compliance: all tunneled traffic is encrypted end-to-end (`ChaCha20-Poly1305`) from device to NetFuse bonding server; zero ad-fraud, zero unauthorized traffic redirection, zero unconsented data collection.
- [ ] **Google Play Foreground Service (`specialUse` + `vpn`) Declaration:**
  - `AndroidManifest.xml` declares `FOREGROUND_SERVICE_SPECIAL_USE` with `PROPERTY_SPECIAL_USE_FGS_SUBTYPE = "vpn"` per AOSP ToyVpn guidance (`docs/adr/0002-fgs-and-state-machine.md`).
  - Provide Play Console FGS justification video showing the ongoing notification with one-tap **Disconnect** action.
- [ ] **Independent Security Audit (`ARCH` §13):** Mandatory third-party cryptography & network protocol audit prior to public launch.

## 3. Store Copy & Product Guardrails
- [x] Store & in-app copy NEVER promises `"2x speed"` or guaranteed speed doubling.
- [x] UI copy consistently says **Connection** (never `path`, `multipath`, or `quota` outside `SRV-004`).
- [x] Cellular defaults to **Backup only**, roaming avoided by default, and budget prompt displayed before enabling `Aggregate`.
- [ ] Complete real-device OEM screenshots listed in `docs/OEM_GUIDES_NEEDED.md`.
- [ ] Complete `docs/a11y/talkback_script.md` TalkBack verification on physical handset.
