# rust-ffi-parser

A benchmark of JSON decoding strategies in Flutter, run on physical iOS and Android phones. It will compare synchronous Dart, a Dart worker isolate and Rust through FFI.

The project currently contains the foundation: a Flutter app that calls a Rust library in release builds and checks the boundary between them. Decoding is not implemented yet.

## Requirements

- Flutter 3.47.9
- Rust through [rustup](https://rustup.rs). The pinned toolchain and targets install on first use
- Xcode for iOS, and the Android SDK and NDK for Android
- An Apple silicon Mac

## Build

Run from `app/`. Cargo runs as part of the Flutter build.

```bash
flutter build ios --release
```

```bash
flutter build apk --release --target-platform android-arm,android-arm64
```

iOS signing needs a development team. Create `app/ios/Flutter/Local.xcconfig`, which should not be committed:

```text
DEVELOPMENT_TEAM = YOUR_TEAM_ID
```

Add `--no-codesign` to check the iOS build without signing. The iOS Simulator and x86 Android emulators are not supported.

## Run on a phone

```bash
flutter run --release -d <device-id>
```

The app runs the boundary checks, lists them on screen and prints them to the console.

## Test

Run from `app/`:

```bash
flutter analyze
flutter test
```

Run from `app/native/`:

```bash
cargo clippy --all-targets -- -D warnings
cargo test
```
