import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../strategies/rust_ffi.dart';
import 'bindings.dart';
import 'result_reader.dart';

const _mebibyte = 1024 * 1024;

/// Checks the Dart to Rust boundary inside the running app. Each check returns
/// what it found, or throws.
final Map<String, String Function()> boundaryChecks = {
  'Clock': () {
    final start = nowNs();
    var previous = start;
    for (var i = 0; i < 10000; i++) {
      final now = nowNs();
      expect(now >= previous, 'clock went backwards');
      previous = now;
    }
    expect(previous > start, 'clock did not advance');
    return 'monotonic over 10,000 reads';
  },
  '16 MB string': () {
    final document = _stringDocument(16 * _mebibyte);
    final text = decodeWithRust(document);
    expect(
      text == utf8.decode(document.sublist(1, document.length - 1)),
      'text changed',
    );
    return 'returned unchanged';
  },
  'Memory': () {
    final valid = _stringDocument(64 * 1024);
    final invalid = Uint8List.sublistView(valid, 0, valid.length - 1);
    void cycle(int count) {
      for (var i = 0; i < count; i++) {
        decodeWithRust(valid);
        expect(_isRejected(() => decodeWithRust(invalid)), 'was accepted');
      }
    }

    // The first half settles the allocators. Leaking any native buffer would
    // add more than 300 MB during the second half.
    cycle(5000);
    final before = ProcessInfo.currentRss;
    cycle(5000);
    final growth = (ProcessInfo.currentRss - before) / _mebibyte;
    final detail =
        '${growth.toStringAsFixed(1)} MB change over the last 5,000 of '
        '10,000 valid and invalid documents';
    expect(growth < 32, detail);
    return detail;
  },
  'Rust panic': () {
    expect(panicProbe() == statusPanic, 'panic was not reported');
    return 'contained and reported';
  },
  'Corrupt result': () {
    final document = utf8.encode(
      '{"a":[null,true,false,-7,2.5,"caf\u00e9"],"b":{"c":[[],{}]}}',
    );
    final encoded = decodeNative(document, Uint8List.fromList);
    for (var length = 0; length < encoded.length; length++) {
      final cut = Uint8List.sublistView(encoded, 0, length);
      expect(_isRejected(() => readResult(cut)), 'accepted $length bytes');
    }
    expect(
      _isRejected(() => readResult(Uint8List.fromList([...encoded, 0]))),
      'accepted an extra byte',
    );

    // A changed byte can still describe a valid document. Anything other than
    // a value or a FormatException escapes and fails the check.
    var rejected = 0;
    for (var i = 0; i < encoded.length; i++) {
      final original = encoded[i];
      for (var value = 0; value < 256; value++) {
        encoded[i] = value;
        if (_isRejected(() => readResult(encoded))) rejected++;
      }
      encoded[i] = original;
    }

    // Arrays with one item each, far deeper than a stack could follow.
    final nested = Uint8List(5 * 200000);
    for (var i = 0; i < nested.length; i += 5) {
      nested[i] = 6;
      nested[i + 1] = 1;
    }
    expect(_isRejected(() => readResult(nested)), 'accepted endless nesting');
    return '${encoded.length} cut-off and $rejected changed buffers rejected';
  },
};

void expect(bool condition, String message) {
  if (!condition) throw StateError(message);
}

/// A JSON document of [size] bytes that holds one string.
Uint8List _stringDocument(int size) {
  final document = Uint8List(size);
  for (var i = 0; i < size; i++) {
    document[i] = 0x61 + i % 26;
  }
  document[0] = document[size - 1] = 0x22;
  return document;
}

bool _isRejected(void Function() action) {
  try {
    action();
    return false;
  } on FormatException {
    return true;
  }
}
