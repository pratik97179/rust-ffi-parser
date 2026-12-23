import 'dart:io';

import 'package:json_bench_data/launcher.dart';
import 'package:json_bench_data/phones.dart';

const _usage = '''
Usage: dart run bin/resume.dart <run folder> <phone> <build folder>

Continues a run that stopped. The phone and the build must be the ones it
started with.''';

Future<void> main(List<String> arguments) async {
  if (arguments.length != 3) {
    stderr.writeln(_usage);
    exit(2);
  }
  final [folder, phone, build] = arguments;
  final failures = await Launcher.resume(
    folder: Directory(folder),
    phone: Phone.parse(phone),
    build: Directory(build),
  ).run();
  exit(failures == 0 ? 0 : 1);
}
