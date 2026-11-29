---
name: nf-device-gate
description: Write exact on-device test steps for behaviour an emulator cannot prove (VPN, simultaneous networks, foreground service, failover), wait for the user's results, and record them. Use at the end of every prompt that touches Kotlin networking or the Go data plane.
---
1. Write `docs/device/<step>.md` with: preconditions (build, flavour, phone state), numbered steps with exact PowerShell and `adb` commands, expected result per step, a results table the user fills in, and a log-capture command.
2. Never mark device-only behaviours verified from emulator evidence; record them as `UNVERIFIED (awaiting physical device)` until user-pasted results arrive.
3. A step that fails becomes an Open issue with the log lines that show it. Never rewrite the expected result to match a failure.
