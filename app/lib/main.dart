import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'native/boundary_checks.dart';

void main() => runApp(const BenchApp());

class BenchApp extends StatelessWidget {
  const BenchApp({super.key});

  @override
  Widget build(BuildContext context) =>
      const MaterialApp(title: 'JSON Bench', home: StatusScreen());
}

/// Runs the native boundary checks once and lists the results.
class StatusScreen extends StatefulWidget {
  const StatusScreen({super.key});

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  final _results = <CheckResult>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    for (final name in boundaryChecks.keys) {
      final result = runCheck(name);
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
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Native checks')),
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
        if (_results.length < boundaryChecks.length)
          const ListTile(title: Text('Running checks')),
      ],
    ),
  );
}
