# FaithStream app

Flutter app for listeners and artists. State: BLoC (`lib/blocs`), with
services and repositories created once in `main.dart` and provided to
screens through `RepositoryProvider`.

## Building

Flutter **3.44.8** (pinned in CI; using another version changes `pubspec.lock`).

Every build takes its environment from a file in `config/`:

| File | `APP_ENV` | API |
|---|---|---|
| `config/dev.json` | dev | `http://10.0.2.2:9000/api/v1` (local backend from the Android emulator) |
| `config/staging.json` | staging | `https://api-staging.faithstream.sotersystems.in/api/v1` |
| `config/prod.json` | prod | `https://api.faithstream.sotersystems.in/api/v1` |

Dev and staging builds show a corner banner with the environment name. A
build without a config file is a production build.

```sh
# Development (emulator). On an iOS simulator or a phone, copy dev.json to
# config/local.json (git-ignored), set your machine's address, and use that.
flutter run --dart-define-from-file=config/dev.json

# Staging build for testers
flutter build apk --release --dart-define-from-file=config/staging.json

# Release: always obfuscate; keep build/symbols (needed to read crash stack traces)
flutter build appbundle --release --dart-define-from-file=config/prod.json \
  --obfuscate --split-debug-info=build/symbols
```

Plain http only works in debug builds; release builds require https.

Staging and production builds share one app id and Firebase project, so they
replace each other on a device. Installing both side by side needs Android
flavors / iOS schemes with their own ids registered in Firebase.

Release signing reads `android/key.properties` (not in git). Without it, a
release build is signed with the debug key and can't be uploaded to Play.

Security notes: tokens are kept in `flutter_secure_storage`; release builds
refuse plain http (Android `usesCleartextTraffic=false`, iOS ATS on).
