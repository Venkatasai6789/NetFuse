---
name: nf-bridge
description: Add or change one Flutter-Kotlin bridge method end to end through Pigeon.
---
1. Edit `app/pigeons/bond_api.dart`.
2. Regenerate Dart and Kotlin.
3. Implement the Kotlin side.
4. Implement the fake and the real Flutter adapter.
5. Add a Riverpod provider and a contract test.
6. Record the decision in `docs/adr/`.
7. Run `/nf-verify`.
