import 'dart:io';

import 'package:json_bench_data/generator.dart';
import 'package:json_bench_data/lock.dart';
import 'package:json_bench_data/spec.dart';

const _usage = '''
Usage: dart run bin/generate.dart <output folder> [--update-lock]

Generates every dataset and compares it with datasets.lock.json.
--update-lock replaces the lock instead. Use it only when the spec changes.''';

void main(List<String> arguments) {
  final folders = arguments.where((item) => !item.startsWith('--')).toList();
  final options = arguments.where((item) => item.startsWith('--')).toSet();
  if (folders.length != 1 || options.difference({'--update-lock'}).isNotEmpty) {
    stderr.writeln(_usage);
    exit(2);
  }
  final updateLock = options.contains('--update-lock');
  final folder = Directory(folders.single)..createSync(recursive: true);
  final lock = readLock();
  final entries = <String, Object?>{};
  final changed = <String>[];

  for (final dataset in loadSpec(specFile)) {
    final bytes = generate(dataset);
    final entry = lockEntry(dataset, bytes);
    entries[dataset.id] = entry;
    if (!updateLock && !sameEntry(entry, lock[dataset.id])) {
      changed.add(dataset.id);
      continue;
    }
    File('${folder.path}/${dataset.fileName}').writeAsBytesSync(bytes);
  }

  if (changed.isNotEmpty) {
    stderr.writeln('Not written, because the lock differs:');
    changed.forEach(stderr.writeln);
    exit(1);
  }
  if (updateLock) writeLock(entries);
  stdout.writeln('Generated ${entries.length} datasets in ${folder.path}');
}
