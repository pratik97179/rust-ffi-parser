# rust-ffi-parser

A benchmark of JSON decoding strategies in Flutter, run on physical iOS and Android phones. It will compare synchronous Dart, a Dart worker isolate and Rust through FFI.

The project currently contains two parts. Decoding is not implemented yet.

- `app/`: a Flutter app that calls a Rust library in release builds and checks the boundary between them
- `dashboard/`: a website that shows the engineering journal of the project

## Requirements

- Flutter 3.47.9
- Rust through [rustup](https://rustup.rs). The pinned toolchain and targets install on first use
- Xcode for iOS, and the Android SDK and NDK for Android
- An Apple silicon Mac
- Node.js 22 or later, for the journal commands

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

## Journal website

The website reads one generated file, `dashboard/data/site.json`. Journal records are kept outside the repository, so a fresh clone shows an empty journal.

Run from the project root, with the folder that holds the records:

```bash
node dashboard/tool/journal.mjs build <journal-folder>
```

```bash
python3 -m http.server 8000 -d dashboard
```

Then open <http://localhost:8000>.

| Command | What it does |
|---|---|
| `check` | Validates records, links and published history |
| `publish` | Locks finished records. Editing or removing one later stops every command |
| `build` | Runs the check, then writes the website data |

A mistake in a published entry is fixed with a new entry of kind `correction` that names the original. The website shows both.

Run the tests:

```bash
node --test dashboard/test/journal.test.mjs
```

The website uses the Host Grotesk font under the SIL Open Font License. The licence is in `dashboard/fonts/OFL.txt`.
