import 'package:flutter_test/flutter_test.dart';
import 'package:json_bench/native/boundary_checks.dart';

void main() {
  for (final name in boundaryChecks.keys) {
    test(name, () {
      final result = runCheck(name);
      expect(result.passed, isTrue, reason: result.detail);
    });
  }
}
