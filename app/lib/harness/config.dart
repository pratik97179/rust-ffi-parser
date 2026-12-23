import 'dart:ffi';

import 'package:ffi/ffi.dart';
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
      : readVariable(_variable);
  return text == null ? null : Job.fromText(text);
}

/// An environment variable of this process, or null when it is not set.
///
/// Dart leaves `Platform.environment` empty on iOS, so this asks the system.
String? readVariable(String name) => using((arena) {
  final value = _getenv(name.toNativeUtf8(allocator: arena));
  return value == nullptr ? null : value.toDartString();
});

final _getenv = DynamicLibrary.process()
    .lookupFunction<
      Pointer<Utf8> Function(Pointer<Utf8>),
      Pointer<Utf8> Function(Pointer<Utf8>)
    >('getenv');
