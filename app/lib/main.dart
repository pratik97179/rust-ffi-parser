import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'harness/config.dart';
import 'harness/events.dart';
import 'harness/runner.dart';
import 'ui/features/shell/bench_shell.dart';

const _data = 'packages/json_bench_data';

/// Opens the app, or runs the job that the launcher asked for.
Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final job = readJob(binding.platformDispatcher.defaultRouteName);
  if (job == null) {
    runApp(const BenchApp());
    return;
  }

  // One still frame, so nothing is drawn while something is measured.
  runApp(const ColoredBox(color: Color(0xFF042B59)));
  // Until that frame is on screen, starting the app can block for seconds.
  await binding.waitUntilFirstFrameRasterized;
  while (binding.lifecycleState != AppLifecycleState.resumed) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  var leftScreen = false;
  AppLifecycleListener(onStateChange: (_) => leftScreen = true);
  final log = EventLog(job);
  try {
    await runJob(
      job,
      log,
      spec: await rootBundle.loadString('$_data/datasets.json'),
      lock: await rootBundle.loadString('$_data/datasets.lock.json'),
    );
    // Lets the system report a change that a busy main isolate held back.
    await Future<void>.delayed(const Duration(milliseconds: 100));
    // The phone slows down or freezes an app that is not on screen.
    log.end(leftScreen ? 'interrupted' : 'finished');
    exit(0);
  } catch (error) {
    log.end('failed', {'reason': '$error'});
    exit(1);
  }
}

class BenchApp extends StatelessWidget {
  const BenchApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'JSON Bench',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'Schibsted Grotesk'),
    home: const Scaffold(resizeToAvoidBottomInset: false, body: BenchShell()),
  );
}
