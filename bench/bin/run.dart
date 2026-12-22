import 'dart:io';

import 'package:json_bench_data/experiment.dart';
import 'package:json_bench_data/launcher.dart';
import 'package:json_bench_data/phones.dart';

const _usage = '''
Usage: dart run bin/run.dart <experiment file> <phone> <build folder> <results folder>

<phone> is ios:<device id> or android:<serial number>.
<build folder> was made by bin/build.dart.''';

Future<void> main(List<String> arguments) async {
  if (arguments.length != 4) {
    stderr.writeln(_usage);
    exit(2);
  }
  final [experiment, phone, build, results] = arguments;
  final failures = await Launcher(
    experiment: Experiment.parse(File(experiment).readAsStringSync()),
    phone: Phone.parse(phone),
    build: Directory(build),
    results: Directory(results),
  ).run();
  exit(failures == 0 ? 0 : 1);
}
