import 'dart:io';

import 'package:flutter/foundation.dart';

import 'bindings.dart';

typedef CheckResult = ({String name, bool passed, String detail});

const _mebibyte = 1024 * 1024;

/// Checks the Dart to Rust boundary. The app runs these in release builds,
/// where `flutter test` cannot.
final Map<String, String Function()> boundaryChecks = {
  'Clock': () {
    final start = nowNs();
    var previous = start;
    for (var i = 0; i < 10000; i++) {
      final now = nowNs();
      _expect(now >= previous, 'clock went backwards');
      previous = now;
    }
    _expect(previous > start, 'clock did not advance');
    return 'monotonic over 10,000 reads';
  },
  'Empty buffer': () {
    _expect(echo(Uint8List(0)).isEmpty, 'expected no bytes');
    return 'returned empty';
  },
  '16 MB buffer': () {
    final input = Uint8List(16 * _mebibyte);
    for (var i = 0; i < input.length; i++) {
      input[i] = i % 251;
    }
    _expect(listEquals(echo(input), input), 'bytes changed');
    return 'returned unchanged';
  },
  'Memory': () {
    final input = Uint8List(64 * 1024);
    void cycle(int count) {
      for (var i = 0; i < count; i++) {
        echo(input);
      }
    }

    // The first half settles the allocators. Leaking either native buffer
    // would add more than 300 MB during the second half.
    cycle(5000);
    final before = ProcessInfo.currentRss;
    cycle(5000);
    final growth = (ProcessInfo.currentRss - before) / _mebibyte;
    final detail =
        '${growth.toStringAsFixed(1)} MB change over the last 5,000 of '
        '10,000 cycles';
    _expect(growth < 32, detail);
    return detail;
  },
  'Rust panic': () {
    _expect(panicProbe() == statusPanic, 'panic was not reported');
    return 'contained and reported';
  },
};

CheckResult runCheck(String name) {
  try {
    return (name: name, passed: true, detail: boundaryChecks[name]!());
  } catch (error) {
    return (name: name, passed: false, detail: '$error');
  }
}

void _expect(bool condition, String message) {
  if (!condition) throw StateError(message);
}
