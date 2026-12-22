import 'dart:io';

import 'package:json_bench_data/schema.dart';

/// Set by the launcher on iOS. Android receives the same text as a route,
/// because its activities have no environment.
const _variable = 'JSON_BENCH_JOB';
const _routePrefix = '/job/';

/// The commit this app was built from, as given by the launcher.
const buildCommit = String.fromEnvironment('JSON_BENCH_COMMIT');

const isReleaseBuild = bool.fromEnvironment('dart.vm.product');

/// The job for this launch, or null when a person opened the app.
Job? readJob(String initialRoute) {
  final text = initialRoute.startsWith(_routePrefix)
      ? initialRoute.substring(_routePrefix.length)
      : Platform.environment[_variable];
  return text == null ? null : Job.fromText(text);
}
