---
name: nf-journey
description: Turn a NetFuse flow (FLOW F1 to F11, NAV scenarios P1 to P7) into a runnable integration test on the fake bridge, with a screenshot after every step and a PASS or FAIL table. Use when a prompt asks for journeys or when verifying a feature end to end.
---
1. Read the flow in FLOW or NAV and list its steps as: action, expected UI, expected bridge call, expected glow and pill.
2. Write `app/integration_test/journeys/<id>_test.dart` using `NfJourney` (`app/integration_test/support/nf_journey.dart`).
3. Never use `pumpAndSettle` while ambient animations run. Use `pump(Duration)` steps, or start the app with ambient motion off. Motion itself is tested separately in widget tests.
4. Run `flutter test` on the journey suite against the prototype fake host. Save screenshots and write `docs/evidence/<step>/journeys/<id>/results.md`: step, expected, observed, PASS or FAIL.
5. Classify defects as DESIGN, FEATURE or REGRESSION and fix the root cause.
