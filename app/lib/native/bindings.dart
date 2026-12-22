import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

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
}

/// Nanoseconds from a monotonic clock shared by every isolate.
@Native<Uint64 Function()>(symbol: 'jb_now_ns', isLeaf: true)
external int nowNs();

/// Panics inside Rust and returns [statusPanic] when the panic was contained.
@Native<Int32 Function()>(symbol: 'jb_panic_probe')
external int panicProbe();

@Native<Int32 Function(Pointer<Uint8>, Size, Pointer<_JbResult>)>(
  symbol: 'jb_decode',
)
external int _decode(Pointer<Uint8> input, int length, Pointer<_JbResult> out);

@Native<Void Function(Pointer<_JbResult>)>(symbol: 'jb_free')
external void _free(Pointer<_JbResult> result);

/// Parses the JSON text in [bytes] with Rust and passes the encoded document
/// to [read].
///
/// The encoded document is native memory that is released when [read] returns,
/// so [read] must copy whatever it keeps. Throws a [FormatException] when
/// [bytes] are not valid JSON.
T decodeNative<T>(Uint8List bytes, T Function(Uint8List encoded) read) {
  // calloc leaves `data` null, so freeing is safe if the call fails.
  final result = calloc<_JbResult>();
  Pointer<Uint8> input = nullptr;
  try {
    if (bytes.isNotEmpty) {
      input = malloc<Uint8>(bytes.length);
      input.asTypedList(bytes.length).setAll(0, bytes);
    }
    final status = _decode(input, bytes.length, result);
    if (status == statusInvalidJson) {
      throw FormatException('Invalid JSON', null, result.ref.errorOffset);
    }
    if (status != statusOk) throw NativeException(status);
    return read(result.ref.data.asTypedList(result.ref.length));
  } finally {
    _free(result);
    calloc.free(result);
    if (input != nullptr) malloc.free(input);
  }
}

class NativeException implements Exception {
  const NativeException(this.status);

  final int status;

  @override
  String toString() => 'NativeException(status: $status)';
}
