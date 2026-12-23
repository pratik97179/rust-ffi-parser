# rust-ffi-parser

A benchmark of JSON decoding strategies in Flutter, run on physical iOS and Android phones. It compares synchronous Dart, a Dart worker isolate and Rust through FFI.

The project currently contains three parts. All three strategies decode to the same Dart objects, and they can be measured on a phone. No results are published yet.

- `app/`: a Flutter app that shows and compares the three strategies, a Rust library and checks that their output matches
- `bench/`: the JSON documents used by the benchmark, and the commands that run it and reduce its results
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

The app has five tabs around one 3D room. "Start run" decodes the chosen document with every strategy on this phone, and then plays the measured times back. These quick runs show how decoding works. They are not used as results, because everything runs in one busy process.

Two more entry points help with development:

```bash
flutter run --release -t lib/checks.dart
```

This checks the boundary to Rust and compares the output of every strategy for all 44 benchmark documents. It lists the results on screen and prints them to the console. It generates each document itself and compares the hash with the lock file, so nothing needs to be copied to the phone.

```bash
flutter run -t lib/gallery.dart
```

This shows every widget of the design system. Its colors, sizes and text styles come from `lib/ui/system/foundations/tokens/tokens.json`. After a change there, run `dart tool/tokens.dart` from `app/`.

## Strategies

| Strategy | How it decodes |
|---|---|
| `dart_sync` | `utf8.decode` and `jsonDecode` on the main isolate |
| `dart_worker` | The same code on one long-lived isolate, which sends the objects back |
| `rust_ffi` | `serde_json` parses and writes a flat buffer, then Dart builds the objects on the main isolate |

A fourth combination, `rust_worker`, runs the Rust strategy on the worker isolate. It is a control that separates the effect of the parser from the effect of the thread, and it is only used with the reference shape.

Output must match exactly: the same types, key order, text and double bits. The two parsers differ on a few unusual inputs, which never appear in the benchmark documents:

| Input | Dart | Rust |
|---|---|---|
| `-0` | Integer 0 | Double -0.0 |
| Number too large for a double, such as `1e400` | Infinity | Error |
| Half of a surrogate pair, such as `"\ud800"` | Accepted | Error |
| Byte order mark before the document | Accepted | Error |
| 128 or more nested levels | Accepted | Error |

The buffer format is described in `app/native/src/encode.rs`.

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

## Measure on a phone

Run from `bench/`. Build the app first. This takes a clean working tree, because results from uncommitted changes are marked as exploratory.

```bash
dart run bin/build.dart <builds-folder>
```

The command prints the folder it made. It holds two builds: one for timings, and one that counts Rust allocations and is only used for native memory.

```bash
dart run bin/run.dart experiments/x0.json <phone> <build-folder> <results-folder>
```

`<phone>` is `ios:<device-id>` or `android:<serial-number>`. Keep the phone unlocked, connected to power and out of low power mode. Every reading uses a fresh app process, in a random order that the seed in the experiment file repeats. Progress and provisional medians appear while it runs.

If the phone is disconnected or locked, or the app leaves the screen, the command waits for the phone and repeats the launch that was cut off. An iPhone must be connected by cable, not only over Wi-Fi. If the command itself stops, continue the run after its last recorded launch:

```bash
dart run bin/resume.dart <run-folder> <phone> <build-folder>
```

Use the same phone and build. Do not measure anything else on the phone before that, because a new run removes the results of earlier runs from it.

```bash
dart run bin/reduce.dart <run-folder> <summary-file>
```

This checks the raw files and writes medians, 95% intervals, comparisons and crossovers. It rejects debug builds, unknown file versions and files that changed after the run. Add `--baseline=<run-folder>` with `--calibration=<summary-file>` to look for regressions.

| Experiment | Purpose |
|---|---|
| `x0.json` | Compares plain Dart with itself, and live logging on with off, to find the noise floor |
| `trial.json` | Measures every size once in every way, to see what a phone can finish and how long it takes |
| `x1.json` | Compares plain Dart, a worker isolate and Rust on speed, blocking and memory, for sizes up to 1 MB and shapes at 256 KB. Takes under 15 minutes on each phone |

| Mode | What it measures |
|---|---|
| `latency` | Time from bytes to finished objects. Stages are timed separately |
| `blocking` | Longest time the main isolate could not do other work |
| `memory` | Peak memory of the process while decoding one document |
| `native` | Peak bytes held by Rust while decoding one document |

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

The app uses the Schibsted Grotesk font under the same license. The licence is in `app/fonts/OFL.txt`.
