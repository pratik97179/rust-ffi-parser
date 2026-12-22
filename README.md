# rust-ffi-parser

A benchmark of JSON decoding strategies in Flutter, run on physical iOS and Android phones. It will compare synchronous Dart, a Dart worker isolate and Rust through FFI.

The project currently contains three parts. Decoding is not implemented yet.

- `app/`: a Flutter app that calls a Rust library in release builds and checks the boundary between them
- `bench/`: a generator for the JSON documents used by the benchmark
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

## Check the code

Run from `app/`:

```bash
flutter analyze
```

Run from `app/native/`:

```bash
cargo clippy --target aarch64-apple-ios -- -D warnings
```

## Benchmark documents

`bench/datasets.json` describes 44 documents: one shape at eight sizes from 1 KB to 16 MB, and 12 variations of that shape at three sizes. They take about 73 MB and are not committed.

Run from `bench/`:

```bash
dart run bin/generate.dart <output-folder>
```

```bash
dart run bin/verify.dart <output-folder>
```

`datasets.lock.json` holds the SHA-256 hash and measured content of every document. Both commands fail if a document differs from it. After an intended change to the spec, run `generate` with `--update-lock`.

Each record is a chain of nested objects that ends in one array. Depth counts the levels inside a record, not the array that holds the records. `stringShare` in the lock is the percentage of bytes inside string values.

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

The website uses the Host Grotesk font under the SIL Open Font License. The licence is in `dashboard/fonts/OFL.txt`.
