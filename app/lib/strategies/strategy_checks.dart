import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:json_bench_data/generator.dart';
import 'package:json_bench_data/spec.dart';

import '../native/boundary_checks.dart';
import 'dart_sync.dart';
import 'dart_worker.dart';
import 'equality.dart';
import 'rust_ffi.dart';
import 'stages.dart';

/// Checks that every strategy decodes the same documents to the same objects.
///
/// [spec] and [lock] are the contents of the dataset files in `bench/`.
Map<String, Future<String> Function()> strategyChecks({
  required String spec,
  required String lock,
}) {
  final locked = jsonDecode(lock) as Map<String, dynamic>;
  return {
    'Number and text rules': _sharedRules,
    'Known differences': _knownDifferences,
    'Malformed documents': _malformedDocuments,
    'Worker': _workerLifecycle,
    for (final dataset in parseSpec(spec))
      dataset.id: () => _sameOutput(
        dataset,
        (locked[dataset.id] as Map<String, dynamic>)['sha256'] as String,
      ),
  };
}

Future<String> _sameOutput(Dataset dataset, String hash) async {
  final bytes = generate(dataset);
  expect('${sha256.convert(bytes)}' == hash, 'document differs from the lock');

  final expected = decodeWithDart(bytes);
  void compare(String name, Object? actual) {
    final difference = firstDifference(expected, actual);
    expect(difference == null, '$name: $difference');
  }

  compare('rust_ffi', decodeWithRust(bytes));
  compare('dart_worker', await _onWorker(decodeWithDart, bytes));
  // The control runs on the reference shape only.
  if (!dataset.id.startsWith('size-')) return 'three strategies match';
  compare('rust_worker', await _onWorker(decodeWithRust, bytes));
  return 'three strategies and the control match';
}

Future<Object?> _onWorker(Decoder decoder, Uint8List bytes) async {
  final worker = await DecodeWorker.start(decoder);
  try {
    return await worker.decode(bytes);
  } finally {
    await worker.close();
  }
}

/// Unusual input that both parsers must read in the same way.
Future<String> _sharedRules() async {
  const documents = [
    'null',
    ' [ ] ',
    '{}',
    '""',
    '{"":0}',
    // Repeated keys keep the first position and the last value.
    '{"a":1,"b":2,"a":{"c":3}}',
    // Both ends of the signed 64-bit range, then one step past each.
    '[9223372036854775807,-9223372036854775808]',
    '[9223372036854775808,-9223372036854775809]',
    '[18446744073709551615,18446744073709551616]',
    '[1234567890123456789012345678901234567890]',
    '[0,0.0,-0.0,0e5,1.0,1e2,1E+2,1e-2]',
    // Doubles that are hard to round, and the ends of their range.
    '[0.1,0.30000000000000004,9007199254740993.0,1.7976931348623157e308]',
    '[5e-324,2.2250738585072011e-308,2.2250738585072014e-308,1e-400]',
    '[7.2057594037927933e16,8.5e-5,123456789.123456789e-10]',
    r'["\u0000","\/\b\f\n\r\t\"\\","\ud83d\ude80","\u00e9","é","東京","🙂"]',
    // Dart text decoding drops a byte order mark at the start of its input.
    r'["\ufeff","\ufeffa","\ufeff\ufeffa","a\ufeff",{"\ufeffkey":1}]',
    '["\ufeff","\ufeffa","\ufeff\ufeffa"]',
    '["\u007f\u2028\u2029"]',
  ];
  for (final document in [...documents, _nested(127)]) {
    final bytes = utf8.encode(document);
    final difference = firstDifference(
      decodeWithDart(bytes),
      decodeWithRust(bytes),
    );
    expect(difference == null, '$document: $difference');
  }
  return '${documents.length + 1} unusual documents match';
}

/// Input that the two parsers are known to read differently. It never appears
/// in a benchmark document.
Future<String> _knownDifferences() async {
  void check(String name, List<int> document, Object? dart, Object? rust) {
    final bytes = Uint8List.fromList(document);
    for (final (parser, decoder, expected) in [
      ('Dart', decodeWithDart, dart),
      ('Rust', decodeWithRust, rust),
    ]) {
      final actual = _outcome(() => decoder(bytes));
      final difference = firstDifference(expected, actual);
      expect(difference == null, '$name, $parser: $difference');
    }
  }

  check('negative zero', utf8.encode('-0'), 0, -0.0);
  check('1e400', utf8.encode('1e400'), double.infinity, _rejected);
  check(
    'lone surrogate',
    utf8.encode(r'"\ud800"'),
    String.fromCharCode(0xD800),
    _rejected,
  );
  check('byte order mark', [0xEF, 0xBB, 0xBF, 0x31], 1, _rejected);
  final deep = utf8.encode(_nested(128));
  check('128 levels', deep, decodeWithDart(deep), _rejected);
  return '5 differences are as documented';
}

Future<String> _malformedDocuments() async {
  final documents = [
    for (final text in [
      '', ' ', '{', '[1,', '[1,]', '[1 2]', '{"a"}', '{"a":}', '{"a":1,}',
      '{a:1}', "'a'", '1 2', '[] x', 'nul', 'NaN', 'Infinity', '01', '+1',
      '.5', '1.', '1e', '-', '0x10', '"a', '"\n"', r'"\x"', r'"\u12"',
      '[1]//', '\u00a01', //
    ])
      utf8.encode(text),
    // Bytes that are not UTF-8: a stray byte, an overlong form, a surrogate
    // and a character that is cut off.
    [0x22, 0xFF, 0x22],
    [0x22, 0xC0, 0xAF, 0x22],
    [0x22, 0xED, 0xA0, 0x80, 0x22],
    [0x22, 0xE2, 0x82, 0x22],
  ].map(Uint8List.fromList).toList();

  final dartWorker = await DecodeWorker.start(decodeWithDart);
  final rustWorker = await DecodeWorker.start(decodeWithRust);
  final strategies = <String, FutureOr<Object?> Function(Uint8List)>{
    'dart_sync': decodeWithDart,
    'rust_ffi': decodeWithRust,
    'dart_worker': dartWorker.decode,
    'rust_worker': rustWorker.decode,
  };
  for (final MapEntry(key: name, value: decode) in strategies.entries) {
    for (final document in documents) {
      Object? outcome;
      try {
        outcome = await decode(document);
      } on FormatException {
        outcome = _rejected;
      }
      expect(outcome == _rejected, '$name accepted $document');
    }
  }
  await dartWorker.close();
  await rustWorker.close();
  return '${documents.length} documents rejected by every strategy';
}

Future<String> _workerLifecycle() async {
  final worker = await DecodeWorker.start(decodeWithDart);
  final invalid = worker.decode(utf8.encode('[1,'));
  final answers = [
    for (var i = 0; i < 100; i++) worker.decode(utf8.encode('[$i]')),
  ];
  // Closing now must still finish everything that was sent.
  final closed = worker.close();
  expect(await _fails<FormatException>(invalid), 'the error was lost');
  for (final (i, answer) in answers.indexed) {
    final difference = firstDifference([i], await answer);
    expect(difference == null, 'request $i: $difference');
  }
  await closed;
  expect(
    await _fails<StateError>(worker.decode(utf8.encode('1'))),
    'a closed worker accepted a request',
  );

  final stopping = await DecodeWorker.start(_stopIsolate);
  expect(
    await _fails<StateError>(stopping.decode(Uint8List(0))),
    'a lost request was not reported',
  );
  await stopping.close();
  return '100 answers after an error, and clean stops';
}

Object? _stopIsolate(Uint8List _, [Stages? _]) => Isolate.exit();

Future<bool> _fails<E extends Object>(Future<Object?> future) async {
  try {
    await future;
    return false;
  } on E {
    return true;
  }
}

const _rejected = 'rejected as invalid JSON';

Object? _outcome(Object? Function() decode) {
  try {
    return decode();
  } on FormatException {
    return _rejected;
  }
}

String _nested(int levels) => '[' * levels + ']' * levels;
