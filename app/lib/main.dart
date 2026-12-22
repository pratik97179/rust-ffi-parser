import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'harness/config.dart';
import 'harness/events.dart';
import 'harness/probe_checks.dart';
import 'harness/runner.dart';
import 'native/boundary_checks.dart';
import 'strategies/strategy_checks.dart';

const _data = 'packages/json_bench_data';

/// Shows the checks, or runs the job that the launcher asked for.
Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final job = readJob(binding.platformDispatcher.defaultRouteName);
  if (job == null) {
    runApp(const BenchApp());
    return;
  }

  // One still frame, so nothing is drawn while something is measured.
  runApp(const ColoredBox(color: Color(0xFF042B59)));
  await binding.endOfFrame;
  final log = EventLog(job);
  try {
    await runJob(
      job,
      log,
      spec: await rootBundle.loadString('$_data/datasets.json'),
      lock: await rootBundle.loadString('$_data/datasets.lock.json'),
    );
    log.end('finished');
    exit(0);
  } catch (error) {
    log.end('failed', {'reason': '$error'});
    exit(1);
  }
}

class BenchApp extends StatelessWidget {
  const BenchApp({super.key});

  @override
  Widget build(BuildContext context) =>
      const MaterialApp(title: 'JSON Bench', home: StatusScreen());
}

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
      setState(() => _results.add(result));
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
