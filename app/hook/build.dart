import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

/// Builds the Rust crate for the requested target and bundles the library.
Future<void> main(List<String> args) => build(args, (input, output) async {
  if (!input.config.buildCodeAssets) return;

  final code = input.config.code;
  final crate = input.packageRoot.resolve('native/');
  final targetDir = input.outputDirectoryShared.resolve('cargo/');
  final triple = _rustTarget(code);
  // Made by bench/bin/build.dart while it builds the app for memory runs.
  final countAllocations = crate.resolve('count-allocations');

  final result = await Process.run(
    'cargo',
    [
      'build',
      '--release',
      '--locked',
      '--target',
      triple,
      '--target-dir',
      targetDir.toFilePath(),
      if (File.fromUri(countAllocations).existsSync())
        '--features=count-allocations',
    ],
    workingDirectory: crate.toFilePath(),
    environment: _cargoEnvironment(code, triple),
  );
  if (result.exitCode != 0) {
    throw BuildError(
      message: 'Cargo failed for $triple:\n${result.stdout}${result.stderr}',
    );
  }

  output.assets.code.add(
    CodeAsset(
      package: input.packageName,
      name: 'native/bindings.dart',
      linkMode: DynamicLoadingBundled(),
      file: targetDir.resolve(
        '$triple/release/${code.targetOS.dylibFileName('json_bench_native')}',
      ),
    ),
  );
  output.dependencies.addAll([
    countAllocations,
    for (final file in [
      'Cargo.toml',
      'Cargo.lock',
      'rust-toolchain.toml',
      'src/device.rs',
      'src/encode.rs',
      'src/lib.rs',
      'src/memory.rs',
    ])
      crate.resolve(file),
  ]);
});

String _rustTarget(CodeConfig code) =>
    switch ((code.targetOS, code.targetArchitecture)) {
      (OS.iOS, Architecture.arm64) when code.iOS.targetSdk == IOSSdk.iPhoneOS =>
        'aarch64-apple-ios',
      (OS.android, Architecture.arm64) => 'aarch64-linux-android',
      (OS.android, Architecture.arm) => 'armv7-linux-androideabi',
      (final os, final architecture) => throw BuildError(
        message: 'Unsupported target: $os $architecture',
      ),
    };

Map<String, String> _cargoEnvironment(CodeConfig code, String triple) {
  final variable = triple.toUpperCase().replaceAll('-', '_');
  switch (code.targetOS) {
    case OS.android:
      final compiler = code.cCompiler?.compiler;
      if (compiler == null) {
        throw BuildError(message: 'The Android NDK compiler was not found.');
      }
      final clangTarget = triple.replaceFirst('armv7-', 'armv7a-');
      final api = code.android.targetNdkApi;
      return {
        'CARGO_TARGET_${variable}_LINKER': compiler.toFilePath(),
        'CARGO_TARGET_${variable}_RUSTFLAGS':
            '-Clink-arg=--target=$clangTarget$api',
      };
    case OS.iOS:
      final version = code.iOS.deploymentVersion;
      return {
        'IPHONEOS_DEPLOYMENT_TARGET': '${version.major}.${version.minor}',
        // Leaves room for Flutter to rewrite the library's install name.
        'CARGO_TARGET_${variable}_RUSTFLAGS':
            '-Clink-arg=-Wl,-headerpad_max_install_names',
      };
    default:
      return const {};
  }
}
