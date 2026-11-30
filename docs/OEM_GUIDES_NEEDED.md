# OEM Battery Guide Screenshots Needed (`OB-06` & `S-53` · Prompt 20 Task 6)

> **Policy (`FLOW` §4 & Prompt 20):** NetFuse must never ship invented or generic OEM battery steps that do not match the actual system menus on a user's phone. Each brand in `OemGuideRepository` requires verified screenshots captured on real hardware running the target ROM before public release.

| Brand / ROM | Minimum Android / ROM Version | Exact Real-Device Screenshots Required | Current Status |
|---|---|---|---|
| **vivo / iQOO** (Funtouch OS / OriginOS) | Android 14–17 (e.g. `vivo I2508`) | 1. App Info → Battery → **Unrestricted / High background power consumption**<br>2. iManager → App management → **Autostart** toggle<br>3. Recents → **Lock app** gesture | `UNVERIFIED` (capture on `vivo I2508` test handset) |
| **Samsung** (One UI) | One UI 6 / 7 (Android 14–15) | 1. Settings → Apps → NetFuse → Battery → **Unrestricted**<br>2. Battery → Background usage limits → **Never auto sleeping apps** → add NetFuse | `UNVERIFIED` (requires Samsung handset) |
| **Xiaomi / Redmi / POCO** (MIUI / HyperOS) | HyperOS 1 / 2 | 1. App Info → **Autostart** ON<br>2. Battery saver → **No restrictions**<br>3. Recents → **Lock** icon | `UNVERIFIED` (requires Xiaomi handset) |
| **Oppo / OnePlus / Realme** (ColorOS / OxygenOS) | ColorOS / OxygenOS 14–15 | 1. App Info → Battery usage → **Allow background activity** & **Allow auto-launch**<br>2. Recents → **Lock** | `UNVERIFIED` (requires Oppo/OnePlus handset) |
| **Google Pixel / Stock AOSP** | Android 14–16 | 1. App Info → App battery usage → **Allow background usage** → **Unrestricted** | `UNVERIFIED` (capture on Pixel / AOSP emulator) |
