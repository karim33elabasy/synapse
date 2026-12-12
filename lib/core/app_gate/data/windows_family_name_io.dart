import 'dart:ffi';

import 'package:ffi/ffi.dart';

/// Windows package family name (null: no package identity). Native only; the web build uses the stub.
const int _noPackage = 15700; // APPMODEL_ERROR_NO_PACKAGE
const int _insufficientBuffer = 122;

String? windowsFamilyName() {
  final DynamicLibrary k32 = DynamicLibrary.open('kernel32.dll');
  final int Function(Pointer<Uint32>, Pointer<Uint16>) get = k32
      .lookupFunction<
        Int32 Function(Pointer<Uint32>, Pointer<Uint16>),
        int Function(Pointer<Uint32>, Pointer<Uint16>)
      >('GetCurrentPackageFamilyName');
  final Pointer<Uint32> len = calloc<Uint32>();
  try {
    final int first = get(len, nullptr);
    if (first == _noPackage) {
      return null;
    }
    if (first != _insufficientBuffer || len.value == 0) {
      return null;
    }
    final Pointer<Uint16> buf = calloc<Uint16>(len.value);
    try {
      if (get(len, buf) != 0) {
        return null;
      }
      return buf.cast<Utf16>().toDartString();
    } finally {
      calloc.free(buf);
    }
  } finally {
    calloc.free(len);
  }
}
