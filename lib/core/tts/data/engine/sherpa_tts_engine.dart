import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import 'package:synapse/core/tts/data/engine/ort_tashkeel.dart';
import 'package:synapse/core/tts/domain/tts_engine.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// [TtsEngine] on sherpa-onnx Piper voices and libtashkeel, in one background isolate that keeps
/// the models loaded. Every call is a message to that isolate, so synthesis never blocks the UI.
class SherpaTtsEngine implements TtsEngine {
  SherpaTtsEngine({this.threads = 2, this.ortLibrary});

  /// CPU threads per voice.
  final int threads;

  /// The onnxruntime library to open for libtashkeel; null finds the one the app ships.
  final String? ortLibrary;

  Isolate? _isolate;
  SendPort? _port;
  Future<SendPort>? _starting;

  @override
  bool get isSupported => true;

  Future<SendPort> _ensure() {
    if (_port != null) {
      return Future<SendPort>.value(_port);
    }
    return _starting ??= () async {
      final ReceivePort ready = ReceivePort();
      _isolate = await Isolate.spawn<SendPort>(_main, ready.sendPort, debugName: 'tts');
      final SendPort p = await ready.first as SendPort;
      _port = p;
      return p;
    }();
  }

  Future<Object?> _call(Map<String, Object?> msg) async {
    final SendPort p = await _ensure();
    final ReceivePort reply = ReceivePort();
    p.send(<String, Object?>{...msg, 'reply': reply.sendPort});
    final Object? r = await reply.first;
    if (r is Map && r['error'] != null) {
      throw StateError(r['error'] as String);
    }
    return r;
  }

  @override
  Future<void> load(EngineFiles files) async {
    final Object? r = await _call(<String, Object?>{
      'op': 'load',
      'arModel': files.arabic?.model,
      'arTokens': files.arabic?.tokens,
      'enModel': files.english?.model,
      'enTokens': files.english?.tokens,
      'tashkeel': files.tashkeelModel == null
          ? null
          : TransferableTypedData.fromList(<Uint8List>[files.tashkeelModel!]),
      'maps': files.tashkeelMaps,
      'threads': threads,
      'ort': ortLibrary,
    });
    if (r is Map && r['tashkeel'] == false) {
      AppLogger.warn('tts: automatic tashkeel is off on this device (${r['tashkeelError']})');
    }
  }

  @override
  Future<String> diacritize(String text) async {
    final Object? r = await _call(<String, Object?>{'op': 'diacritize', 'text': text});
    return (r as Map)['text'] as String;
  }

  @override
  Future<Pcm> synthesize(TtsLang lang, List<String> phonemes, {double speed = 1}) async {
    final Object? r = await _call(<String, Object?>{
      'op': 'synth',
      'lang': lang.value,
      'phonemes': phonemes,
      'speed': speed,
    });
    final Map<dynamic, dynamic> m = r! as Map<dynamic, dynamic>;
    final TransferableTypedData data = m['samples'] as TransferableTypedData;
    return Pcm(data.materialize().asFloat32List(), m['rate'] as int);
  }

  @override
  Future<void> dispose() async {
    if (_port != null) {
      try {
        await _call(<String, Object?>{'op': 'dispose'});
      } on Object {
        // The isolate is killed below anyway.
      }
    }
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _port = null;
    _starting = null;
  }
}

// ---- the isolate -------------------------------------------------------------------------------

void _main(SendPort ready) {
  final ReceivePort inbox = ReceivePort();
  ready.send(inbox.sendPort);
  final _Worker w = _Worker();
  inbox.listen((Object? raw) {
    final Map<dynamic, dynamic> msg = raw! as Map<dynamic, dynamic>;
    final SendPort reply = msg['reply'] as SendPort;
    try {
      reply.send(w.handle(msg));
    } on Object catch (e) {
      reply.send(<String, Object?>{'error': '$e'});
    }
  });
}

class _Worker {
  bool _bound = false;
  final Map<String, sherpa.OfflineTts> _voices = <String, sherpa.OfflineTts>{};
  OrtTashkeel? _tashkeel;

  Object? handle(Map<dynamic, dynamic> m) {
    switch (m['op']) {
      case 'load':
        return _load(m);
      case 'diacritize':
        final String text = m['text'] as String;
        return <String, Object?>{'text': _tashkeel?.diacritize(text) ?? text};
      case 'synth':
        final sherpa.OfflineTts? tts = _voices[m['lang']];
        if (tts == null) {
          throw StateError('no voice for ${m['lang']}');
        }
        final List<String> ph = (m['phonemes'] as List<dynamic>).cast<String>();
        final sherpa.GeneratedAudio a = tts.generateWithConfig(
          text: '',
          config: sherpa.OfflineTtsGenerationConfig(
            speed: (m['speed'] as num).toDouble(),
            phonemeCodepoints: <List<int>>[
              for (final String p in ph)
                if (p.isNotEmpty) p.runes.toList(),
            ],
          ),
        );
        return <String, Object?>{
          'samples': TransferableTypedData.fromList(<Float32List>[a.samples]),
          'rate': a.sampleRate,
        };
      case 'dispose':
        _free();
        return const <String, Object?>{};
    }
    throw StateError('unknown op ${m['op']}');
  }

  Map<String, Object?> _load(Map<dynamic, dynamic> m) {
    if (!_bound) {
      sherpa.initBindings();
      _bound = true;
    }
    _free();
    final int threads = m['threads'] as int;
    for (final String lang in <String>['ar', 'en']) {
      final String? model = m['${lang}Model'] as String?;
      final String? tokens = m['${lang}Tokens'] as String?;
      if (model == null || tokens == null) {
        continue;
      }
      final sherpa.OfflineTts tts = sherpa.OfflineTts(
        sherpa.OfflineTtsConfig(
          model: sherpa.OfflineTtsModelConfig(
            vits: sherpa.OfflineTtsVitsModelConfig(model: model, tokens: tokens),
            numThreads: threads,
          ),
        ),
      );
      if (tts.sampleRate <= 0) {
        tts.free();
        throw StateError('cannot open the $lang voice');
      }
      _voices[lang] = tts;
    }
    final TransferableTypedData? t = m['tashkeel'] as TransferableTypedData?;
    final String? maps = m['maps'] as String?;
    if (t != null && maps != null) {
      try {
        _tashkeel = OrtTashkeel.load(
          model: t.materialize().asUint8List(),
          maps: maps,
          ortLibrary: m['ort'] as String?,
        );
      } on Object catch (e) {
        // Automatic tashkeel needs onnxruntime's C API. Where it cannot be opened (an iOS build, or
        // a Mac older than 13.3 for the bundled dylib) the voices still speak: names and call
        // words come fully marked from the names dictionary, and other words are read as written.
        _tashkeel = null;
        return <String, Object?>{'tashkeel': false, 'tashkeelError': '$e'};
      }
    }
    return <String, Object?>{'tashkeel': _tashkeel != null};
  }

  void _free() {
    for (final sherpa.OfflineTts v in _voices.values) {
      v.free();
    }
    _voices.clear();
    _tashkeel?.dispose();
    _tashkeel = null;
  }
}
