# NetFuse Developer Guide

## Running the App
- **Prototype flavour (fake bridge, full UI + debug scenarios P2–P7):**
  ```powershell
  cd app
  flutter run --flavor prototype --dart-define=NF_FLAVOR=prototype
  ```
- **Device flavour (real Kotlin `BondVpnService` + Go server):**
  ```powershell
  cd app
  flutter run --flavor device --dart-define=NF_FLAVOR=device -t lib/main_device.dart
  ```

## Code Generation
- **Pigeon bridge (Dart + Kotlin):**
  ```powershell
  cd app
  dart run pigeon --input pigeons/bond_api.dart
  ```
- **Localizations (ARB → Dart):**
  ```powershell
  cd app
  flutter gen-l10n
  ```
- **Drift SQLite database:**
  ```powershell
  cd app
  dart run build_runner build --delete-conflicting-outputs
  ```

## Verification Suite
```powershell
cd app
flutter analyze
flutter test
```

## Pinned Key Dependencies
- Flutter 3.50.1 / Dart 3.14.0
- `flutter_riverpod: ^2.6.1`
- `go_router: ^14.6.2`
- `fl_chart: ^0.70.2`
- `drift: ^2.24.0` + `sqlite3_flutter_libs: ^0.5.28`
- `dio: ^5.7.0`
- `pigeon: ^22.7.2`
- `shared_preferences: ^2.3.5`
- `flutter_svg: ^2.0.17`
- `share_plus: ^10.1.4`
- `permission_handler: ^11.3.1`
