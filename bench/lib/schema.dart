import 'dart:convert';

/// Version of the raw files. The reducer rejects any other.
const schemaVersion = 1;

/// Starts every line that the app writes for the launcher.
const eventPrefix = 'json_bench_event ';

/// What one launch of the app measures. A launch never mixes two of them.
enum Mode {
  /// Writes the document to the phone. Nothing is measured.
  prepare,

  /// Time from bytes to finished objects, and the time in each stage.
  latency,

  /// The longest time that the main isolate could not do other work.
  blocking,

  /// Peak memory of the whole process.
  memory,

  /// Peak bytes held by Rust. Needs the build that counts allocations.
  native,
}

/// One launch of the app.
class Job {
  const Job({
    required this.runId,
    required this.launch,
    required this.mode,
    required this.dataset,
    required this.strategy,
    required this.arm,
    required this.logSteps,
    required this.folder,
  });

  /// Reads the text made by [toText].
  factory Job.fromText(String text) {
    final json =
        jsonDecode(utf8.decode(base64Url.decode(text))) as Map<String, dynamic>;
    return Job(
      runId: json['runId'] as String,
      launch: json['launch'] as int,
      mode: Mode.values.byName(json['mode'] as String),
      dataset: json['dataset'] as String,
      strategy: json['strategy'] as String,
      arm: json['arm'] as String,
      logSteps: json['logSteps'] as bool,
      folder: json['folder'] as String,
    );
  }

  final String runId;

  /// Position in the run, starting at 1.
  final int launch;

  final Mode mode;
  final String dataset;
  final String strategy;

  /// Separates cells that use the same strategy, such as an A/A comparison.
  final String arm;

  /// Sends an event after each step instead of one at the end.
  final bool logSteps;

  /// Where the app keeps documents and results. A relative path starts at the
  /// home folder of the app.
  final String folder;

  Map<String, Object> toJson() => {
    'runId': runId,
    'launch': launch,
    'mode': mode.name,
    'dataset': dataset,
    'strategy': strategy,
    'arm': arm,
    'logSteps': logSteps,
    'folder': folder,
  };

  /// Safe to pass through a shell and a URL.
  String toText() => base64Url.encode(utf8.encode(jsonEncode(toJson())));
}
