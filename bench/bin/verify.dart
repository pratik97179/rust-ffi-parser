import 'dart:io';

import 'package:json_bench_data/lock.dart';
import 'package:json_bench_data/spec.dart';

/// Checks files on disk against the spec and the lock.
void main(List<String> arguments) {
  if (arguments.length != 1) {
    stderr.writeln('Usage: dart run bin/verify.dart <dataset folder>');
    exit(2);
  }
  final lock = readLock();
  final datasets = loadSpec(specFile);
  final problems = <String>[
    for (final id in lock.keys)
      if (!datasets.any((dataset) => dataset.id == id))
        '$id: in the lock but not in the spec',
  ];

  for (final dataset in datasets) {
    final file = File('${arguments.single}/${dataset.fileName}');
    if (!file.existsSync()) {
      problems.add('${dataset.id}: file is missing');
      continue;
    }
    try {
      final entry = lockEntry(dataset, file.readAsBytesSync());
      if (!sameEntry(entry, lock[dataset.id])) {
        problems.add('${dataset.id}: does not match the lock');
      }
    } on FormatException catch (error) {
      problems.add('${dataset.id}: ${error.message}');
    }
  }

  if (problems.isNotEmpty) {
    problems.forEach(stderr.writeln);
    exit(1);
  }
  stdout.writeln('All ${datasets.length} datasets match the lock.');
}
