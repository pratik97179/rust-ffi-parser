import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'schema.dart';

/// A connected phone that can run the benchmark app.
abstract class Phone {
  /// Reads `ios:<device id>` or `android:<serial number>`.
  factory Phone.parse(String text) => switch (text.split(':')) {
    ['ios', final id] => IPhone(id),
    ['android', final serial] => AndroidPhone(serial),
    _ => throw FormatException('Expected ios:<id> or android:<serial>', text),
  };

  String get platform;

  /// Where the app keeps its files. See [Job.folder].
  String get folder;

  /// Whether the phone is connected by cable and unlocked. Without the cable it
  /// has no power, and while locked it cannot show the app.
  Future<bool> isReady();

  /// Model and system version. Never includes an id or a name.
  Future<Map<String, Object?>> describe();

  /// Installs the app found in [build], which `bin/build.dart` made.
  Future<void> install(Directory build);

  /// Conditions that the app cannot read itself.
  Future<Map<String, Object?>> conditions();

  /// Starts the app and passes on each line it writes, until the app ends or
  /// [isDone] returns true. Throws a [TimeoutException] after [timeout].
  Future<void> launch(
    Job job, {
    required void Function(String line) onLine,
    required bool Function() isDone,
    required Duration timeout,
  });

  /// Copies the results of one run into [destination].
  Future<void> collect(String runId, Directory destination);
}

class IPhone implements Phone {
  IPhone(this._id);

  static const _bundle = 'dev.jsonbench.jsonBench';

  final String _id;

  @override
  String get platform => 'ios';

  @override
  String get folder => 'Documents/bench';

  Future<String> _device(List<String> arguments) =>
      runTool('xcrun', ['devicectl', 'device', ...arguments, '--device', _id]);

  @override
  Future<bool> isReady() async {
    try {
      // Without its cable, an iPhone stays reachable over Wi-Fi.
      final cables = await runTool('ioreg', ['-p', 'IOUSB', '-l', '-w0']);
      if (!cables.contains(_id.replaceAll('-', ''))) return false;
      final state = await _device(['info', 'lockState']);
      return state.contains('passcodeRequired: false');
    } on ProcessException {
      return false;
    }
  }

  @override
  Future<Map<String, Object?>> describe() async {
    final folder = Directory.systemTemp.createTempSync('json_bench');
    try {
      final file = File('${folder.path}/details.json');
      await _device(['info', 'details', '--json-output', file.path]);
      final details = jsonDecode(file.readAsStringSync()) as Map;
      final result = details['result'] as Map;
      final hardware = result['hardwareProperties'] as Map;
      final system = result['deviceProperties'] as Map;
      return {
        'model': hardware['marketingName'],
        'chip': (hardware['cpuType'] as Map?)?['name'],
        'os': 'iOS ${system['osVersionNumber']}',
      };
    } finally {
      folder.deleteSync(recursive: true);
    }
  }

  @override
  Future<void> install(Directory build) =>
      _device(['install', 'app', '${build.path}/Runner.app']);

  @override
  Future<Map<String, Object?>> conditions() async => const {};

  @override
  Future<void> launch(
    Job job, {
    required void Function(String line) onLine,
    required bool Function() isDone,
    required Duration timeout,
  }) async {
    final process = await Process.start('xcrun', [
      ...['devicectl', 'device', 'process', 'launch', '--device', _id],
      ...['--console', '--terminate-existing', '--environment-variables'],
      jsonEncode({'JSON_BENCH_JOB': job.toText()}),
      _bundle,
    ]);
    // The command ends when the app does.
    await _follow(process, onLine: onLine, timeout: timeout);
  }

  @override
  Future<void> collect(String runId, Directory destination) => _device([
    ...['copy', 'from', '--domain-type', 'appDataContainer'],
    ...['--domain-identifier', _bundle],
    ...['--source', '$folder/results/$runId'],
    ...['--destination', destination.path],
  ]);
}

class AndroidPhone implements Phone {
  AndroidPhone(this._serial);

  static const _package = 'dev.jsonbench.json_bench';

  final String _serial;

  @override
  String get platform => 'android';

  @override
  String get folder => '/sdcard/Android/data/$_package/files';

  static final String _adb = () {
    final sdk =
        Platform.environment['ANDROID_HOME'] ??
        '${Platform.environment['HOME']}/Library/Android/sdk';
    final bundled = '$sdk/platform-tools/adb';
    return File(bundled).existsSync() ? bundled : 'adb';
  }();

  Future<String> _run(List<String> arguments) =>
      runTool(_adb, ['-s', _serial, ...arguments]);

  Future<String> _shell(String command) async =>
      (await _run(['shell', command])).trim();

  @override
  Future<bool> isReady() async {
    try {
      final state = await _shell('dumpsys activity activities');
      return state.contains('mKeyguardShowing=false');
    } on ProcessException {
      return false;
    }
  }

  @override
  Future<Map<String, Object?>> describe() async => {
    'model': await _shell('getprop ro.product.model'),
    'chip': await _shell('getprop ro.board.platform'),
    'os': 'Android ${await _shell('getprop ro.build.version.release')}',
  };

  @override
  Future<void> install(Directory build) async {
    await _run(['install', '-r', '${build.path}/app.apk']);
    await _shell('mkdir -p $folder');
    await _run(['logcat', '-c']);
  }

  @override
  Future<Map<String, Object?>> conditions() async {
    final battery = await _shell('dumpsys battery');
    final heat = await _shell('dumpsys thermalservice');
    int? read(String text, String name) => int.tryParse(
      RegExp('^\\s*$name: (-?\\d+)', multiLine: true).firstMatch(text)?[1] ??
          '',
    );
    return {
      'thermal': read(heat, 'Thermal Status'),
      'batteryPercent': read(battery, 'level'),
      'batteryTenthsCelsius': read(battery, 'temperature'),
      'lowPower': int.tryParse(await _shell('settings get global low_power')),
    };
  }

  @override
  Future<void> launch(
    Job job, {
    required void Function(String line) onLine,
    required bool Function() isDone,
    required Duration timeout,
  }) async {
    // Wakes the screen. It does nothing when the screen is already on.
    await _shell('input keyevent KEYCODE_WAKEUP; am force-stop $_package');
    final log = await Process.start(_adb, [
      ...['-s', _serial, 'logcat', '-v', 'raw', '-T', '1'],
      ...['-s', 'flutter:I', 'ActivityManager:I'],
    ]);
    final died = RegExp('Process ${RegExp.escape(_package)} .*has died');
    // The log never ends by itself.
    final followed = _follow(
      log,
      timeout: timeout,
      onLine: (line) {
        onLine(line);
        if (isDone() || died.hasMatch(line)) log.kill();
      },
    );
    await _shell(
      'am start -n $_package/.MainActivity --es route /job/${job.toText()}',
    );
    try {
      await followed;
    } finally {
      await _shell('am force-stop $_package');
    }
  }

  @override
  Future<void> collect(String runId, Directory destination) =>
      _run(['pull', '$folder/results/$runId/.', destination.path]);
}

/// Passes on the output of [process] until it ends.
Future<void> _follow(
  Process process, {
  required void Function(String line) onLine,
  required Duration timeout,
}) async {
  Future<void> read(Stream<List<int>> stream) => stream
      .transform(const Utf8Decoder(allowMalformed: true))
      .transform(const LineSplitter())
      .forEach(onLine);
  try {
    await Future.wait([
      read(process.stdout),
      read(process.stderr),
      process.exitCode,
    ]).timeout(timeout);
  } on TimeoutException {
    process.kill();
    rethrow;
  }
}

/// Runs a command and returns what it printed. Throws when it fails.
Future<String> runTool(
  String command,
  List<String> arguments, {
  String? folder,
}) async {
  final result = await Process.run(
    command,
    arguments,
    workingDirectory: folder,
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      command,
      arguments,
      '${result.stdout}${result.stderr}'.trim(),
      result.exitCode,
    );
  }
  return result.stdout as String;
}
