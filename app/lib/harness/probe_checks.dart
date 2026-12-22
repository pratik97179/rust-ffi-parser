import '../native/bindings.dart';
import '../native/boundary_checks.dart';
import 'probes.dart';

const _mebibyte = 1024 * 1024;

/// Checks that the probes report things of a known size. Runs before the other
/// checks, because iOS only reports the highest memory use since launch.
final Map<String, Future<String> Function()> probeChecks = {
  'Memory probe': () async {
    const size = 64 * _mebibyte;
    resetMemoryPeaks();
    final before = readMemory();
    memoryProbe(size);
    final after = readMemory();

    String compare(String name, Memory before, Memory after) {
      final error = 100 * (after.peak - before.current - size) / size;
      final detail = '$name off by ${error.toStringAsFixed(2)}%';
      expect(error.abs() <= 1, detail);
      return detail;
    }

    final (:process, :rust) = after;
    return [
      compare('process', before.process, process),
      if (rust != null) compare('Rust', before.rust!, rust),
    ].join(', ');
  },
  'Blocking probe': () async {
    final heartbeat = Heartbeat()..start();
    var worst = 0;
    for (var i = 0; i < 10; i++) {
      heartbeat.reset();
      stall(const Duration(milliseconds: 50));
      final error = await heartbeat.takeLongest() - 50 * 1000 * 1000;
      if (error.abs() > worst) worst = error.abs();
    }
    await heartbeat.pause();
    heartbeat.close();
    final detail = '50 ms stall found within ${worst / 1e6} ms';
    expect(worst <= 2 * 1000 * 1000, detail);
    return detail;
  },
};
