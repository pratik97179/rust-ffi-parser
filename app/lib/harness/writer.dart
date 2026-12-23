import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:json_bench_data/generator.dart';
import 'package:json_bench_data/schema.dart';
import 'package:json_bench_data/spec.dart';

import 'config.dart';

/// Documents and results on the phone.
class Storage {
  Storage(this._job)
    : _root = _job.folder.startsWith('/')
          ? _job.folder
          : '${readVariable('HOME')}/${_job.folder}';

  final Job _job;
  final String _root;

  File get _document => File('$_root/documents/${_job.dataset}.json');

  /// Generates the document, unless a correct copy is already there.
  void prepareDocument({required String spec, required String hash}) {
    if (_document.existsSync() &&
        _hashOf(_document.readAsBytesSync()) == hash) {
      return;
    }
    final dataset = parseSpec(spec).singleWhere((d) => d.id == _job.dataset);
    final bytes = generate(dataset);
    _checkHash(bytes, hash);
    _document.parent.createSync(recursive: true);
    _document.writeAsBytesSync(bytes, flush: true);
  }

  Uint8List readDocument({required String hash}) {
    final bytes = _document.readAsBytesSync();
    _checkHash(bytes, hash);
    return bytes;
  }

  /// Saves the result of this launch and removes those of earlier runs.
  void saveResult(Map<String, Object?> result) {
    final results = Directory('$_root/results')..createSync(recursive: true);
    for (final run in results.listSync()) {
      if (!run.path.endsWith('/${_job.runId}')) run.deleteSync(recursive: true);
    }
    final folder = Directory('${results.path}/${_job.runId}')..createSync();
    // Renaming keeps a half-written file from looking finished.
    File('${folder.path}/${_job.launch}.part')
      ..writeAsStringSync(jsonEncode(result), flush: true)
      ..renameSync('${folder.path}/${_job.launch}.json');
  }

  void _checkHash(Uint8List bytes, String hash) {
    if (_hashOf(bytes) != hash) {
      throw StateError('${_job.dataset} differs from the lock');
    }
  }

  static String _hashOf(Uint8List bytes) => '${sha256.convert(bytes)}';
}
