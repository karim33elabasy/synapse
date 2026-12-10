import 'dart:convert';
import 'dart:ffi';
import 'dart:io' show File, Platform;
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

/// libtashkeel (mush42/libtashkeel, MIT) run on the onnxruntime that sherpa-onnx already ships,
/// through the onnxruntime C API, so no second copy of onnxruntime is bundled.
///
/// The model takes the letters (`char_inputs`), the marks already written on each letter as hints
/// (`diac_inputs`) and the length, and returns one mark class per letter (`predictions`). Hints
/// are kept: a mark the user or the names dictionary wrote is never replaced.
class OrtTashkeel {
  OrtTashkeel._(this._ort, this._session, this._maps);

  /// Loads the model bytes and its JSON maps. [ortLibrary] overrides the onnxruntime library to
  /// open (the sample tool passes the path inside the pub cache).
  static OrtTashkeel load({required Uint8List model, required String maps, String? ortLibrary}) {
    final _Ort ort = _Ort(_open(ortLibrary));
    return OrtTashkeel._(ort, ort.createSession(model), _Maps.parse(maps));
  }

  static DynamicLibrary _open(String? path) {
    if (path != null) {
      return DynamicLibrary.open(path);
    }
    if (Platform.isAndroid || Platform.isLinux) {
      return DynamicLibrary.open('libonnxruntime.so');
    }
    if (Platform.isWindows) {
      return DynamicLibrary.open('onnxruntime.dll');
    }
    if (Platform.isMacOS) {
      // The official onnxruntime dylib that the onnxruntime_mac pod embeds (macos/Podfile);
      // the copy inside the sherpa-onnx library is private.
      final String frameworks = File(Platform.resolvedExecutable).parent.parent.path;
      return DynamicLibrary.open('$frameworks/Frameworks/libonnxruntime.dylib');
    }
    // iOS links the official onnxruntime into the app (ios/Podfile, AppDelegate.swift).
    return DynamicLibrary.process();
  }

  final _Ort _ort;
  final Pointer<Void> _session;
  final _Maps _maps;

  static const Set<int> _marks = <int>{
    0x064B,
    0x064C,
    0x064D,
    0x064E,
    0x064F,
    0x0650,
    0x0651,
    0x0652,
  };

  /// [text] with tashkeel on every Arabic letter the model knows.
  String diacritize(String text) {
    final List<String> bases = <String>[];
    final List<String> hints = <String>[];
    for (final int r in text.runes) {
      if (_marks.contains(r)) {
        if (bases.isNotEmpty) {
          hints[hints.length - 1] = hints.last + String.fromCharCode(r);
        }
      } else {
        bases.add(String.fromCharCode(r));
        hints.add('');
      }
    }
    final List<int> index = <int>[];
    final List<int> chars = <int>[];
    final List<int> diacs = <int>[];
    for (int i = 0; i < bases.length; i++) {
      final String c = bases[i];
      final int? id = _maps.input[c] ?? (RegExp(r'[0-9٠-٩]').hasMatch(c) ? _maps.input['#'] : null);
      if (id == null) {
        continue;
      }
      index.add(i);
      chars.add(id);
      diacs.add(_maps.hint[_canonical(hints[i])] ?? _maps.hint['']!);
    }
    if (chars.isEmpty) {
      return text;
    }
    final Uint8List predicted = _ort.run(_session, chars, diacs);
    final List<String> marks = List<String>.filled(bases.length, '');
    for (int k = 0; k < index.length && k < predicted.length; k++) {
      marks[index[k]] = _maps.target[predicted[k]] ?? '';
    }
    final StringBuffer b = StringBuffer();
    for (int i = 0; i < bases.length; i++) {
      final String c = bases[i];
      final bool letter = c.codeUnitAt(0) >= 0x0621 && c.codeUnitAt(0) <= 0x064A;
      b
        ..write(c)
        ..write(hints[i].isNotEmpty ? hints[i] : (letter ? marks[i] : ''));
    }
    return b.toString();
  }

  /// The hint key for a mark cluster: shadda after the vowel, as the maps write it.
  static String _canonical(String h) {
    if (h.length == 2 && h.contains('ّ')) {
      final String other = h.replaceAll('ّ', '');
      return '$otherّ';
    }
    return h;
  }

  void dispose() => _ort.releaseSession(_session);
}

class _Maps {
  _Maps(this.input, this.hint, this.target);

  factory _Maps.parse(String json) {
    final Map<String, dynamic> m = jsonDecode(json) as Map<String, dynamic>;
    Map<String, int> ids(String k) => (m[k] as Map<String, dynamic>).map(
      (String a, dynamic b) => MapEntry<String, int>(a, (b as num).toInt()),
    );
    final Map<String, int> t = ids('target');
    return _Maps(ids('input'), ids('hint'), <int, String>{
      for (final MapEntry<String, int> e in t.entries)
        if (e.key != '_') e.value: e.key,
    });
  }

  final Map<String, int> input;
  final Map<String, int> hint;
  final Map<int, String> target;
}

// --- onnxruntime C API (only what libtashkeel needs) -------------------------------------------

typedef _GetApiBaseN = Pointer<_OrtApiBase> Function();
typedef _GetApiN = Pointer<Pointer<Void>> Function(Uint32);
typedef _GetApi = Pointer<Pointer<Void>> Function(int);

final class _OrtApiBase extends Struct {
  external Pointer<NativeFunction<_GetApiN>> getApi;
  external Pointer<NativeFunction<Pointer<Utf8> Function()>> getVersionString;
}

typedef _StatusFn1N = Pointer<Void> Function(Pointer<Pointer<Void>>);
typedef _StatusFn1 = Pointer<Void> Function(Pointer<Pointer<Void>>);
typedef _CreateEnvN = Pointer<Void> Function(Int32, Pointer<Utf8>, Pointer<Pointer<Void>>);
typedef _CreateEnv = Pointer<Void> Function(int, Pointer<Utf8>, Pointer<Pointer<Void>>);
typedef _SetThreadsN = Pointer<Void> Function(Pointer<Void>, Int32);
typedef _SetThreads = Pointer<Void> Function(Pointer<Void>, int);
typedef _FromArrayN =
    Pointer<Void> Function(
      Pointer<Void>,
      Pointer<Void>,
      Size,
      Pointer<Void>,
      Pointer<Pointer<Void>>,
    );
typedef _FromArray =
    Pointer<Void> Function(
      Pointer<Void>,
      Pointer<Void>,
      int,
      Pointer<Void>,
      Pointer<Pointer<Void>>,
    );
typedef _CpuInfoN = Pointer<Void> Function(Int32, Int32, Pointer<Pointer<Void>>);
typedef _CpuInfo = Pointer<Void> Function(int, int, Pointer<Pointer<Void>>);
typedef _TensorN =
    Pointer<Void> Function(
      Pointer<Void>,
      Pointer<Void>,
      Size,
      Pointer<Int64>,
      Size,
      Int32,
      Pointer<Pointer<Void>>,
    );
typedef _Tensor =
    Pointer<Void> Function(
      Pointer<Void>,
      Pointer<Void>,
      int,
      Pointer<Int64>,
      int,
      int,
      Pointer<Pointer<Void>>,
    );
typedef _RunN =
    Pointer<Void> Function(
      Pointer<Void>,
      Pointer<Void>,
      Pointer<Pointer<Utf8>>,
      Pointer<Pointer<Void>>,
      Size,
      Pointer<Pointer<Utf8>>,
      Size,
      Pointer<Pointer<Void>>,
    );
typedef _Run =
    Pointer<Void> Function(
      Pointer<Void>,
      Pointer<Void>,
      Pointer<Pointer<Utf8>>,
      Pointer<Pointer<Void>>,
      int,
      Pointer<Pointer<Utf8>>,
      int,
      Pointer<Pointer<Void>>,
    );
typedef _DataN = Pointer<Void> Function(Pointer<Void>, Pointer<Pointer<Void>>);
typedef _ErrorMessageN = Pointer<Utf8> Function(Pointer<Void>);
typedef _ReleaseN = Void Function(Pointer<Void>);
typedef _Release = void Function(Pointer<Void>);

/// Function-table offsets in `OrtApi` (stable: the table only grows). API version 15 is served
/// by every onnxruntime since 1.15; sherpa-onnx 2.x ships 1.28.
abstract class _Slot {
  static const int getErrorMessage = 2;
  static const int createEnv = 3;
  static const int createSessionFromArray = 8;
  static const int run = 9;
  static const int createSessionOptions = 10;
  static const int setIntraOpNumThreads = 24;
  static const int createTensorWithDataAsOrtValue = 49;
  static const int getTensorMutableData = 51;
  static const int createCpuMemoryInfo = 69;
  static const int releaseStatus = 93;
  static const int releaseMemoryInfo = 94;
  static const int releaseSession = 95;
  static const int releaseValue = 96;
  static const int releaseSessionOptions = 100;
}

class _Ort {
  _Ort(DynamicLibrary lib) {
    final Pointer<_OrtApiBase> base = lib.lookupFunction<_GetApiBaseN, _GetApiBaseN>(
      'OrtGetApiBase',
    )();
    final _GetApi getApi = base.ref.getApi.asFunction<_GetApi>();
    final Pointer<Pointer<Void>> api = getApi(15);
    if (api == nullptr) {
      throw StateError('onnxruntime API 15 not available');
    }
    Pointer<NativeFunction<T>> at<T extends Function>(int slot) =>
        (api + slot).value.cast<NativeFunction<T>>();
    _errorMessage = at<_ErrorMessageN>(_Slot.getErrorMessage).asFunction<_ErrorMessageN>();
    _createEnv = at<_CreateEnvN>(_Slot.createEnv).asFunction<_CreateEnv>();
    _fromArray = at<_FromArrayN>(_Slot.createSessionFromArray).asFunction<_FromArray>();
    _run = at<_RunN>(_Slot.run).asFunction<_Run>();
    _createOptions = at<_StatusFn1N>(_Slot.createSessionOptions).asFunction<_StatusFn1>();
    _setThreads = at<_SetThreadsN>(_Slot.setIntraOpNumThreads).asFunction<_SetThreads>();
    _tensor = at<_TensorN>(_Slot.createTensorWithDataAsOrtValue).asFunction<_Tensor>();
    _data = at<_DataN>(_Slot.getTensorMutableData).asFunction<_DataN>();
    _cpuInfo = at<_CpuInfoN>(_Slot.createCpuMemoryInfo).asFunction<_CpuInfo>();
    _releaseStatus = at<_ReleaseN>(_Slot.releaseStatus).asFunction<_Release>();
    _releaseInfo = at<_ReleaseN>(_Slot.releaseMemoryInfo).asFunction<_Release>();
    _releaseSession = at<_ReleaseN>(_Slot.releaseSession).asFunction<_Release>();
    _releaseValue = at<_ReleaseN>(_Slot.releaseValue).asFunction<_Release>();
    _releaseOptions = at<_ReleaseN>(_Slot.releaseSessionOptions).asFunction<_Release>();
    final Pointer<Pointer<Void>> env = calloc<Pointer<Void>>();
    final Pointer<Utf8> name = 'synapse-tashkeel'.toNativeUtf8();
    try {
      // Logging level 3: errors only.
      _check(_createEnv(3, name, env));
      _env = env.value;
    } finally {
      calloc
        ..free(name)
        ..free(env);
    }
  }

  late final Pointer<Void> _env;
  late final _ErrorMessageN _errorMessage;
  late final _CreateEnv _createEnv;
  late final _FromArray _fromArray;
  late final _Run _run;
  late final _StatusFn1 _createOptions;
  late final _SetThreads _setThreads;
  late final _Tensor _tensor;
  late final _DataN _data;
  late final _CpuInfo _cpuInfo;
  late final _Release _releaseStatus;
  late final _Release _releaseInfo;
  late final _Release _releaseSession;
  late final _Release _releaseValue;
  late final _Release _releaseOptions;

  void _check(Pointer<Void> status) {
    if (status == nullptr) {
      return;
    }
    final String msg = _errorMessage(status).toDartString();
    _releaseStatus(status);
    throw StateError('onnxruntime: $msg');
  }

  Pointer<Void> createSession(Uint8List model) {
    final Pointer<Pointer<Void>> opts = calloc<Pointer<Void>>();
    final Pointer<Pointer<Void>> session = calloc<Pointer<Void>>();
    final Pointer<Uint8> bytes = calloc<Uint8>(model.length);
    try {
      bytes.asTypedList(model.length).setAll(0, model);
      _check(_createOptions(opts));
      _check(_setThreads(opts.value, 1));
      _check(_fromArray(_env, bytes.cast(), model.length, opts.value, session));
      return session.value;
    } finally {
      if (opts.value != nullptr) {
        _releaseOptions(opts.value);
      }
      calloc
        ..free(bytes)
        ..free(opts)
        ..free(session);
    }
  }

  /// Runs libtashkeel on one sentence; returns the predicted class per letter.
  Uint8List run(Pointer<Void> session, List<int> chars, List<int> diacs) {
    final int n = chars.length;
    final Pointer<Pointer<Void>> info = calloc<Pointer<Void>>();
    final Pointer<Int64> c = calloc<Int64>(n);
    final Pointer<Int64> d = calloc<Int64>(n);
    final Pointer<Int64> len = calloc<Int64>(1);
    final Pointer<Int64> shape2 = calloc<Int64>(2);
    final Pointer<Int64> shape1 = calloc<Int64>(1);
    final Pointer<Pointer<Void>> inputs = calloc<Pointer<Void>>(3);
    final Pointer<Pointer<Void>> outputs = calloc<Pointer<Void>>(1);
    final List<Pointer<Utf8>> names = <Pointer<Utf8>>[
      'char_inputs'.toNativeUtf8(),
      'diac_inputs'.toNativeUtf8(),
      'input_lengths'.toNativeUtf8(),
      'predictions'.toNativeUtf8(),
    ];
    final Pointer<Pointer<Utf8>> inNames = calloc<Pointer<Utf8>>(3);
    final Pointer<Pointer<Utf8>> outNames = calloc<Pointer<Utf8>>(1);
    final Pointer<Pointer<Void>> data = calloc<Pointer<Void>>();
    try {
      c.asTypedList(n).setAll(0, chars);
      d.asTypedList(n).setAll(0, diacs);
      len.value = n;
      shape2[0] = 1;
      shape2[1] = n;
      shape1[0] = 1;
      for (int i = 0; i < 3; i++) {
        inNames[i] = names[i];
      }
      outNames[0] = names[3];
      // OrtArenaAllocator, OrtMemTypeDefault.
      _check(_cpuInfo(1, 0, info));
      const int int64 = 7;
      _check(_tensor(info.value, c.cast(), n * 8, shape2, 2, int64, inputs + 0));
      _check(_tensor(info.value, d.cast(), n * 8, shape2, 2, int64, inputs + 1));
      _check(_tensor(info.value, len.cast(), 8, shape1, 1, int64, inputs + 2));
      _check(_run(session, nullptr, inNames, inputs, 3, outNames, 1, outputs));
      _check(_data(outputs.value, data));
      return Uint8List.fromList(data.value.cast<Uint8>().asTypedList(n));
    } finally {
      for (int i = 0; i < 3; i++) {
        if (inputs[i] != nullptr) {
          _releaseValue(inputs[i]);
        }
      }
      if (outputs.value != nullptr) {
        _releaseValue(outputs.value);
      }
      if (info.value != nullptr) {
        _releaseInfo(info.value);
      }
      names.forEach(calloc.free);
      calloc
        ..free(info)
        ..free(c)
        ..free(d)
        ..free(len)
        ..free(shape2)
        ..free(shape1)
        ..free(inputs)
        ..free(outputs)
        ..free(inNames)
        ..free(outNames)
        ..free(data);
    }
  }

  void releaseSession(Pointer<Void> s) => _releaseSession(s);
}
