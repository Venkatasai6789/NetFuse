---
name: nf-verify
description: Run the NetFuse verification gate (static, behaviour, visual, feature, accessibility) for the current step, save evidence and loop fixes until it passes. Use at the end of every NetFuse prompt or when asked to verify, test or QA.
---
Input: the step's acceptance criteria. If the step has no code, run only its own mechanical checks.
1. Static: `flutter analyze` with 0 issues; `dart format --set-exit-if-changed`; the no-raw-colours test. Kotlin: `gradlew lint` and unit tests. Go: `go vet` and `go test -race ./...`
2. Behaviour: `flutter test` (unit and widget); run the step's journey or driver script if it exists.
3. Visual: run goldens as they are; only create goldens for new states of this step. Capture dark and light screenshots at text scale 1.0 and 2.0 on 393x852 and 360x640 profiles. Save to `docs/evidence/<step>/`.
4. Feature: execute each acceptance criterion as a tap-by-tap journey; write PASS or FAIL with the observed result to `docs/evidence/<step>/results.md`.
5. Accessibility: widget tests with the tap-target, labelled-target and contrast guidelines; text scale 2.0 overflow check; reduce-motion path.
6. Fix loop: classify each failure as DESIGN, FEATURE or REGRESSION, fix the root cause, then re-run the WHOLE gate. Maximum 3 loops, then stop and report remaining failures with evidence. Never loosen a test, delete a golden or change a threshold to pass.
7. Report: results table, screenshots, commit hash, UNVERIFIED items and why.
