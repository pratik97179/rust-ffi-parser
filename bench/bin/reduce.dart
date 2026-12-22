import 'dart:convert';
import 'dart:io';

import 'package:json_bench_data/reducer.dart';

const _usage = '''
Usage: dart run bin/reduce.dart <run folder> <summary file>
         [--baseline=<run folder>] [--calibration=<summary file>]

Checks the raw files of a run and writes its summary.
--baseline looks for regressions against an earlier run.
--calibration gives the summary that holds the noise floor.''';

void main(List<String> arguments) {
  final paths = arguments.where((item) => !item.startsWith('--')).toList();
  final options = {
    for (final item in arguments)
      if (item.startsWith('--') && item.contains('='))
        item.substring(2, item.indexOf('=')): item.substring(
          item.indexOf('=') + 1,
        ),
  };
  if (paths.length != 2 ||
      paths.length + options.length != arguments.length ||
      options.keys.any((name) => name != 'baseline' && name != 'calibration')) {
    stderr.writeln(_usage);
    exit(2);
  }

  final calibration = options['calibration'];
  final baseline = options['baseline'];
  final Map<String, Object?> summary;
  try {
    summary = reduceRun(
      Directory(paths.first),
      baseline: baseline == null ? null : Directory(baseline),
      calibration: calibration == null
          ? null
          : jsonDecode(File(calibration).readAsStringSync())
                as Map<String, dynamic>,
    );
  } on FormatException catch (error) {
    stderr.writeln('Rejected: ${error.message}');
    exit(1);
  }

  const encoder = JsonEncoder.withIndent('  ');
  File(paths.last)
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('${encoder.convert(summary)}\n');
  for (final name in ['comparisons', 'crossovers', 'regressions']) {
    for (final item in summary[name] as List<Object?>? ?? const []) {
      stdout.writeln('$name ${jsonEncode(item)}');
    }
  }
  stdout.writeln('Noise floor: ${summary['noiseFloor']}');
  stdout.writeln('Flags: ${jsonEncode(summary['flags'])}');
}
