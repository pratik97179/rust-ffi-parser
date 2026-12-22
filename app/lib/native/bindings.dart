import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

const statusOk = 0;
const statusPanic = 2;

final class _JbResult extends Struct {
  external Pointer<Uint8> data;

  @Size()
  external int length;

  @Size()
  external int capacity;
}

/// Nanoseconds from a monotonic clock shared by every isolate.
@Native<Uint64 Function()>(symbol: 'jb_now_ns', isLeaf: true)
external int nowNs();

/// Panics inside Rust and returns [statusPanic] when the panic was contained.
@Native<Int32 Function()>(symbol: 'jb_panic_probe')
external int panicProbe();

@Native<Int32 Function(Pointer<Uint8>, Size, Pointer<_JbResult>)>(
  symbol: 'jb_echo',
)
external int _echo(Pointer<Uint8> input, int length, Pointer<_JbResult> out);

@Native<Void Function(Pointer<_JbResult>)>(symbol: 'jb_free')
external void _free(Pointer<_JbResult> result);

/// Sends [bytes] to Rust and returns the copy that comes back.
Uint8List echo(Uint8List bytes) {
  // calloc leaves `data` null, so freeing is safe if the call fails.
  final result = calloc<_JbResult>();
  Pointer<Uint8> input = nullptr;
  try {
    if (bytes.isNotEmpty) {
      input = malloc<Uint8>(bytes.length);
      input.asTypedList(bytes.length).setAll(0, bytes);
    }
    final status = _echo(input, bytes.length, result);
    if (status != statusOk) throw NativeException(status);
    final length = result.ref.length;
    if (length == 0) return Uint8List(0);
    return Uint8List.fromList(result.ref.data.asTypedList(length));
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
