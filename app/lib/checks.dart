import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'harness/probe_checks.dart';
import 'native/boundary_checks.dart';
import 'strategies/strategy_checks.dart';

const _data = 'packages/json_bench_data';

/// Checks the boundary to Rust, the probes and the output of every strategy.
///
/// Start it on a phone with `flutter run --release -t lib/checks.dart`.
void main() =>
    runApp(const MaterialApp(title: 'JSON Bench checks', home: StatusScreen()));

typedef CheckResult = ({String name, bool passed, String detail});

/// Runs the native and decoding checks once and lists the results.
class StatusScreen extends StatefulWidget {
  const StatusScreen({super.key});

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  final _results = <CheckResult>[];
  bool _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    // The probes watch the whole app, so it must have started and stand still.
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    await Future<void>.delayed(const Duration(seconds: 1));
    final checks = <String, FutureOr<String> Function()>{
      ...probeChecks,
      ...boundaryChecks,
      ...strategyChecks(
        spec: await rootBundle.loadString('$_data/datasets.json'),
        lock: await rootBundle.loadString('$_data/datasets.lock.json'),
      ),
    };
    for (final MapEntry(key: name, value: check) in checks.entries) {
      final result = await _runCheck(name, check);
      debugPrint(
        'json_bench ${result.passed ? 'PASS' : 'FAIL'} '
        '${result.name}: ${result.detail}',
      );
      if (!mounted) return;
      _results.add(result);
      if (probeChecks.containsKey(name)) continue;
      setState(() {});
      await WidgetsBinding.instance.endOfFrame;
    }
    final failed = _results.where((result) => !result.passed).length;
    debugPrint(
      'json_bench DONE mode=${kReleaseMode ? 'release' : 'non-release'} '
      'passed=${_results.length - failed} failed=$failed',
    );
    if (mounted) setState(() => _done = true);
  }

  Future<CheckResult> _runCheck(
    String name,
    FutureOr<String> Function() check,
  ) async {
    try {
      return (name: name, passed: true, detail: await check());
    } catch (error) {
      return (name: name, passed: false, detail: '$error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Decoding checks')),
    body: ListView(
      children: [
        for (final result in _results)
          ListTile(
            leading: Icon(
              result.passed ? Icons.check_circle : Icons.error,
              semanticLabel: result.passed ? 'Passed' : 'Failed',
            ),
            title: Text(result.name),
            subtitle: Text(result.detail),
          ),
        if (!_done) const ListTile(title: Text('Running checks')),
      ],
    ),
  );
}
