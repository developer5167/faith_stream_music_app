# faith_stream_music_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Building

Flutter **3.44.8** (pinned in CI; using another version changes `pubspec.lock`).

```sh
# Development against a local backend (http is allowed in debug builds only)
flutter run --dart-define=API_BASE_URL=http://192.168.x.x:9000/api

# Release: always obfuscate; keep build/symbols (needed to read crash stack traces)
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
```

Release signing reads `android/key.properties` (not in git). Without it, a
release build is signed with the debug key and can't be uploaded to Play.

Security notes: tokens are kept in `flutter_secure_storage`; release builds
refuse plain http (Android `usesCleartextTraffic=false`, iOS ATS on).
