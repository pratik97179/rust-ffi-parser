import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'inspector.dart';
import 'spec.dart';

final specFile = File.fromUri(Platform.script.resolve('../datasets.json'));
final lockFile = File.fromUri(Platform.script.resolve('../datasets.lock.json'));

/// Describes one dataset for the lock file. Throws when [bytes] are not valid.
Map<String, Object> lockEntry(Dataset dataset, Uint8List bytes) => {
  'sha256': '${sha256.convert(bytes)}',
  ...inspect(dataset, bytes).toJson(),
  'shape': dataset.shape.toJson(),
};

Map<String, Object?> readLock() => lockFile.existsSync()
    ? jsonDecode(lockFile.readAsStringSync()) as Map<String, Object?>
    : {};

void writeLock(Map<String, Object?> entries) {
  const encoder = JsonEncoder.withIndent('  ');
  lockFile.writeAsStringSync('${encoder.convert(entries)}\n');
}

/// Compares entries by content, because one side was read from a file.
bool sameEntry(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);
