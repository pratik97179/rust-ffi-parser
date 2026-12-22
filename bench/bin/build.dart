import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:json_bench_data/lock.dart';
import 'package:json_bench_data/phones.dart';

const _usage = '''
Usage: dart run bin/build.dart <output folder>

Builds the app for both phones, twice: once for timings and once with a count
of Rust allocations. Results from uncommitted changes are marked, and cannot
support a finding.''';

Future<void> main(List<String> arguments) async {
  if (arguments.length != 1) {
    stderr.writeln(_usage);
    exit(2);
  }
  final app = Directory.fromUri(Platform.script.resolve('../../app/'));
  Future<String> tool(String command, List<String> arguments) async =>
      (await runTool(command, arguments, folder: app.path)).trim();

  final commit = await tool('git', ['rev-parse', 'HEAD']);
  final changes = await tool('git', ['status', '--porcelain']);
  final isClean = changes.isEmpty;
  final output = Directory(
    '${Directory(arguments.single).absolute.path}/'
    '${commit.substring(0, 7)}${isClean ? '' : '-changed'}',
  );
  if (output.existsSync()) output.deleteSync(recursive: true);

  // The build hook looks for this file.
  final marker = File('${app.path}native/count-allocations');
  try {
    for (final variant in ['timing', 'counting']) {
      stdout.writeln('Building for $variant');
      if (variant == 'counting') marker.createSync();
      final folder = Directory('${output.path}/$variant')
        ..createSync(recursive: true);
      final define = '--dart-define=JSON_BENCH_COMMIT=$commit';
      await tool('flutter', [
        ...['build', 'apk', '--release', define],
        ...['--target-platform', 'android-arm,android-arm64'],
      ]);
      await tool('cp', [
        'build/app/outputs/flutter-apk/app-release.apk',
        '${folder.path}/app.apk',
      ]);
      await tool('flutter', ['build', 'ios', '--release', define]);
      await tool('cp', ['-R', 'build/ios/iphoneos/Runner.app', folder.path]);
    }
  } finally {
    if (marker.existsSync()) marker.deleteSync();
  }

  final flutter =
      jsonDecode(await tool('flutter', ['--version', '--machine'])) as Map;
  final rust = await runTool('rustc', [
    '--version',
  ], folder: '${app.path}native');
  final crates = File('${app.path}native/Cargo.lock').readAsStringSync();
  const encoder = JsonEncoder.withIndent('  ');
  File('${output.path}/build.json').writeAsStringSync(
    '${encoder.convert({
      'commit': commit,
      'cleanTree': isClean,
      'datasetLockSha256': '${sha256.convert(lockFile.readAsBytesSync())}',
      'toolchain': {'flutter': flutter['frameworkVersion'], 'dart': flutter['dartSdkVersion'], 'rustc': rust.trim(), 'serde_json': RegExp('name = "serde_json"\nversion = "(.*)"').firstMatch(crates)?[1]},
    })}\n',
  );
  stdout.writeln('Built ${output.path}');
}
