import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import '../strategies/stages.dart';

const statusOk = 0;
const statusPanic = 2;
const statusInvalidJson = 4;

final class _JbResult extends Struct {
  external Pointer<Uint8> data;

  @Size()
  external int length;

  @Size()
  external int capacity;

  @Size()
  external int errorOffset;

  @Uint64()
  external int parseNs;

  @Uint64()
  external int encodeNs;

  @Uint64()
  external int dropNs;
}

final class _JbMemory extends Struct {
  @Uint64()
  external int current;

  @Uint64()
  external int peak;
}

/// Nanoseconds from a monotonic clock shared by every isolate.
@Native<Uint64 Function()>(symbol: 'jb_now_ns', isLeaf: true)
external int nowNs();

/// Panics inside Rust and returns [statusPanic] when the panic was contained.
@Native<Int32 Function()>(symbol: 'jb_panic_probe')
external int panicProbe();

@Native<Int32 Function(Pointer<Uint8>, Size, Bool, Pointer<_JbResult>)>(
  symbol: 'jb_decode',
)
external int _decode(
  Pointer<Uint8> input,
  int length,
  bool timed,
  Pointer<_JbResult> out,
);

@Native<Void Function(Pointer<_JbResult>)>(symbol: 'jb_free')
external void _free(Pointer<_JbResult> result);

/// Parses the JSON text in [bytes] with Rust and passes the encoded document
/// to [read].
///
/// The encoded document is native memory that is released when [read] returns,
/// so [read] must copy whatever it keeps. The time of each step is added to
/// [stages]. Throws a [FormatException] when
/// [bytes] are not valid JSON.
T decodeNative<T>(
  Uint8List bytes,
  T Function(Uint8List encoded) read, [
  Stages? stages,
]) {
  stages?.begin();
  // calloc leaves `data` null, so freeing is safe if the call fails.
  final result = calloc<_JbResult>();
  Pointer<Uint8> input = nullptr;
  try {
    if (bytes.isNotEmpty) {
      input = malloc<Uint8>(bytes.length);
      input.asTypedList(bytes.length).setAll(0, bytes);
    }
    stages?.end(Stage.copyIn);
    final status = _decode(input, bytes.length, stages != null, result);
    if (status == statusInvalidJson) {
      throw FormatException('Invalid JSON', null, result.ref.errorOffset);
    }
    if (status != statusOk) throw NativeException(status);
    if (stages != null) {
      stages
        ..add(Stage.parse, result.ref.parseNs)
        ..add(Stage.encode, result.ref.encodeNs)
        ..add(Stage.dropTree, result.ref.dropNs)
        ..begin();
    }
    final value = read(result.ref.data.asTypedList(result.ref.length));
    stages?.end(Stage.build);
    return value;
  } finally {
    _free(result);
    calloc.free(result);
    if (input != nullptr) malloc.free(input);
    stages?.end(Stage.free);
  }
}

/// Bytes in use by the process, and the most that was in use.
typedef Memory = ({int current, int peak});

@Native<Int32 Function(Pointer<_JbMemory>, Pointer<_JbMemory>)>(
  symbol: 'jb_memory',
)
external int _memory(Pointer<_JbMemory> process, Pointer<_JbMemory> rust);

/// Memory of the whole process, and the bytes held by Rust when this build
/// counts them.
({Memory process, Memory? rust}) readMemory() {
  final readings = calloc<_JbMemory>(2);
  try {
    final found = _memory(readings, readings + 1);
    if (found == 0) throw StateError('The system reported no memory use');
    Memory read(int index) =>
        (current: readings[index].current, peak: readings[index].peak);
    return (process: read(0), rust: found == 2 ? read(1) : null);
  } finally {
    calloc.free(readings);
  }
}

/// Starts new memory peaks. Returns false when the system keeps the peak of
/// the process since launch, as iOS does.
@Native<Bool Function()>(symbol: 'jb_reset_memory_peaks')
external bool resetMemoryPeaks();

/// Fills and releases [bytes] of Rust memory.
@Native<Int32 Function(Size)>(symbol: 'jb_memory_probe')
external int memoryProbe(int bytes);

/// Heat from 0 (nominal) to 3 (critical), or -1 when unknown.
@Native<Int32 Function()>(symbol: 'jb_thermal_state')
external int thermalState();

/// 1 when the phone saves power, 0 when it does not, or -1 when unknown.
@Native<Int32 Function()>(symbol: 'jb_low_power_mode')
external int lowPowerMode();

class NativeException implements Exception {
  const NativeException(this.status);

  final int status;

  @override
  String toString() => 'NativeException(status: $status)';
}
