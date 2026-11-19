import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;
import 'package:synapse/core/tts/data/engine/ort_tashkeel.dart';
import 'package:synapse/core/tts/domain/tts_engine.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';
import 'package:synapse/core/tts/domain/tts_voice.dart';

/// [TtsEngine] on sherpa-onnx voices (Piper, Supertonic) and libtashkeel, in one background isolate that keeps
/// the models loaded. Every call is a message to that isolate, so synthesis never blocks the UI.
class SherpaTtsEngine implements TtsEngine {
  SherpaTtsEngine({this.threads = 2, this.ortLibrary, this.warn});

  /// CPU threads per voice.
  final int threads;

  /// The onnxruntime library to open for libtashkeel; null finds the one the app ships.
  final String? ortLibrary;

  /// Where a non-fatal problem is reported (the app's logger; the samples tool prints it).
  final void Function(String message)? warn;

  Isolate? _isolate;
  SendPort? _port;
  Future<SendPort>? _starting;

  @override
  bool get isSupported => true;

  /// Replies still awaited; failed at once when the worker dies (a native crash or an uncaught
  /// error), so a call never waits forever with no sound and no log.
  final Set<Completer<Object?>> _pending = <Completer<Object?>>{};
  ReceivePort? _deaths;

  Future<SendPort> _ensure() {
    if (_port != null) {
      return Future<SendPort>.value(_port);
    }
    return _starting ??= () async {
      final ReceivePort ready = ReceivePort();
      final ReceivePort deaths = ReceivePort();
      _deaths = deaths;
      deaths.listen(
        (Object? why) => _died(why is List && why.isNotEmpty ? '${why.first}' : 'exited'),
      );
      _isolate = await Isolate.spawn<SendPort>(
        _main,
        ready.sendPort,
        debugName: 'tts',
        onError: deaths.sendPort,
        onExit: deaths.sendPort,
      );
      final SendPort p = await ready.first as SendPort;
      _port = p;
      return p;
    }();
  }

  void _died(String why) {
    warn?.call('tts: the voice worker stopped ($why)');
    _isolate = null;
    _port = null;
    _starting = null;
    _deaths?.close();
    _deaths = null;
    for (final Completer<Object?> c in _pending.toList()) {
      if (!c.isCompleted) {
        c.completeError(TtsEngineException('the voice worker stopped: $why'));
      }
    }
    _pending.clear();
  }

  /// How long one request may take before it is treated as failed.
  static Duration _limitOf(Object? op) => switch (op) {
    'load' => const Duration(minutes: 3),
    'synth' => const Duration(seconds: 60),
    _ => const Duration(seconds: 20),
  };

  Future<Object?> _call(Map<String, Object?> msg) async {
    final SendPort p = await _ensure();
    final ReceivePort reply = ReceivePort();
    final Completer<Object?> done = Completer<Object?>();
    _pending.add(done);
    reply.listen((Object? v) {
      if (!done.isCompleted) {
        done.complete(v);
      }
    });
    p.send(<String, Object?>{...msg, 'reply': reply.sendPort});
    final Object? r;
    try {
      r = await done.future.timeout(
        _limitOf(msg['op']),
        onTimeout: () => throw TtsEngineException('the voice took too long (${msg['op']})'),
      );
    } finally {
      _pending.remove(done);
      reply.close();
    }
    if (r is Map && r['error'] != null) {
      // Only a missing voice or empty text is a skip (StateError); anything else is a real
      // failure that must reach the screen and the log, not be skipped silently.
      if (r['skip'] == true) {
        throw StateError(r['error'] as String);
      }
      throw TtsEngineException(r['error'] as String);
    }
    return r;
  }

  @override
  Future<void> load(EngineFiles files) async {
    final Object? r = await _call(<String, Object?>{
      'op': 'load',
      'ar': _voiceMessage(files.arabic),
      'en': _voiceMessage(files.english),
      'tashkeel': files.tashkeelModel == null
          ? null
          : TransferableTypedData.fromList(<Uint8List>[files.tashkeelModel!]),
      'maps': files.tashkeelMaps,
      'threads': threads,
      'ort': ortLibrary,
    });
    if (r is Map && r['tashkeel'] == false) {
      warn?.call('tts: automatic tashkeel is off on this device (${r['tashkeelError']})');
    }
  }

  @override
  Future<String> diacritize(String text) async {
    final Object? r = await _call(<String, Object?>{'op': 'diacritize', 'text': text});
    return (r as Map)['text'] as String;
  }

  static Map<String, Object?>? _voiceMessage(VoiceFiles? v) => v == null
      ? null
      : <String, Object?>{
          'key': v.modelKey,
          'kind': v.kind.name,
          'files': v.files,
          'speaker': v.speaker,
          'noiseScale': v.tuning.noiseScale,
          'noiseScaleW': v.tuning.noiseScaleW,
          'lengthScale': v.tuning.lengthScale,
          'steps': v.tuning.steps,
          'speed': v.tuning.speed,
        };

  @override
  Future<Pcm> synthesize(
    TtsLang lang, {
    required String phonemes,
    required String text,
    double speed = 1,
  }) async {
    final Object? r = await _call(<String, Object?>{
      'op': 'synth',
      'lang': lang.value,
      'phonemes': phonemes,
      'text': text,
      'speed': speed,
    });
    final Map<dynamic, dynamic> m = r! as Map<dynamic, dynamic>;
    final TransferableTypedData data = m['samples'] as TransferableTypedData;
    final Pcm pcm = Pcm(data.materialize().asFloat32List(), m['rate'] as int);
    warn?.call(
      'tts: ${lang.value} synth ${pcm.samples.length} samples at ${pcm.sampleRate} Hz '
      'in ${m['ms']} ms',
    );
    return pcm;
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
    _deaths?.close();
    _deaths = null;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _port = null;
    _starting = null;
  }
}

/// The voice failed to make sound (not a missing voice, which is skipped).
class TtsEngineException implements Exception {
  const TtsEngineException(this.message);

  final String message;

  @override
  String toString() => message;
}

// ---- the isolate -------------------------------------------------------------------------------

class _Skip implements Exception {
  const _Skip(this.message);

  final String message;
}

void _main(SendPort ready) {
  final ReceivePort inbox = ReceivePort();
  ready.send(inbox.sendPort);
  final _Worker w = _Worker();
  inbox.listen((Object? raw) {
    final Map<dynamic, dynamic> msg = raw! as Map<dynamic, dynamic>;
    final SendPort reply = msg['reply'] as SendPort;
    try {
      reply.send(w.handle(msg));
    } on _Skip catch (e) {
      reply.send(<String, Object?>{'error': e.message, 'skip': true});
    } on Object catch (e) {
      reply.send(<String, Object?>{'error': '${e.runtimeType}: $e'});
    }
  });
}

/// A loaded voice of one language: the model (shared when both languages use the same package)
/// and how to call it.
class _Voice {
  _Voice(this.tts, this.kind, this.speaker, this.steps, this.speed);

  final sherpa.OfflineTts tts;
  final String kind;
  final int speaker;
  final int steps;
  final double speed;
}

class _Worker {
  bool _bound = false;
  final Map<String, sherpa.OfflineTts> _models = <String, sherpa.OfflineTts>{};
  final Map<String, _Voice> _voices = <String, _Voice>{};
  OrtTashkeel? _tashkeel;

  Object? handle(Map<dynamic, dynamic> m) {
    switch (m['op']) {
      case 'load':
        return _load(m);
      case 'diacritize':
        final String text = m['text'] as String;
        return <String, Object?>{'text': _tashkeel?.diacritize(text) ?? text};
      case 'synth':
        final String lang = m['lang'] as String;
        final _Voice? v = _voices[lang];
        if (v == null) {
          throw _Skip('no voice for $lang');
        }
        final Stopwatch watch = Stopwatch()..start();
        final double speed = (m['speed'] as num).toDouble() * v.speed;
        final sherpa.GeneratedAudio a;
        if (v.kind == VoiceKind.supertonic.name) {
          // Supertonic learnt Arabic from plain text: with tashkeel it stretches shadda and
          // long vowels ("اتفاضل"); the plain letters of the spoken text (dictionary spellings
          // included) are clearer (docs/tts-research.md §10).
          final String text = (m['text'] as String).replaceAll(RegExp('[ً-ْٰـ]'), '').trim();
          if (text.isEmpty) {
            throw const _Skip('nothing to say');
          }
          a = v.tts.generateWithConfig(
            text: text,
            config: sherpa.OfflineTtsGenerationConfig(
              speed: speed,
              sid: v.speaker,
              numSteps: v.steps,
              extra: <String, Object>{'lang': lang},
            ),
          );
        } else {
          final String ph = m['phonemes'] as String;
          if (ph.isEmpty) {
            throw const _Skip('nothing to say');
          }
          a = v.tts.generateWithConfig(
            text: '',
            config: sherpa.OfflineTtsGenerationConfig(
              speed: speed,
              sid: v.speaker,
              phonemeCodepoints: <List<int>>[ph.runes.toList()],
            ),
          );
        }
        if (a.samples.isEmpty || a.sampleRate <= 0) {
          // sherpa-onnx returns empty audio instead of throwing when the model fails; its
          // reason is in the device log under the tag "sherpa-onnx".
          throw StateError('the $lang ${v.kind} voice returned no sound');
        }
        return <String, Object?>{
          'samples': TransferableTypedData.fromList(<Float32List>[a.samples]),
          'rate': a.sampleRate,
          'ms': watch.elapsedMilliseconds,
        };
      case 'dispose':
        _free();
        return const <String, Object?>{};
    }
    throw StateError('unknown op ${m['op']}');
  }

  sherpa.OfflineTts _open(Map<dynamic, dynamic> v, int threads) {
    final Map<dynamic, dynamic> f = v['files'] as Map<dynamic, dynamic>;
    String file(String name) => (f[name] as String?) ?? '';
    final sherpa.OfflineTtsModelConfig model = v['kind'] == VoiceKind.supertonic.name
        ? sherpa.OfflineTtsModelConfig(
            supertonic: sherpa.OfflineTtsSupertonicModelConfig(
              durationPredictor: file('duration_predictor.onnx'),
              textEncoder: file('text_encoder.onnx'),
              vectorEstimator: file('vector_estimator.onnx'),
              vocoder: file('vocoder.onnx'),
              ttsJson: file('tts.json'),
              unicodeIndexer: file('unicode_indexer.bin'),
              voiceStyle: file('voice.bin'),
            ),
            numThreads: threads,
          )
        : sherpa.OfflineTtsModelConfig(
            vits: sherpa.OfflineTtsVitsModelConfig(
              model: file('model.onnx'),
              tokens: file('tokens.txt'),
              noiseScale: (v['noiseScale'] as num).toDouble(),
              noiseScaleW: (v['noiseScaleW'] as num).toDouble(),
              lengthScale: (v['lengthScale'] as num).toDouble(),
            ),
            numThreads: threads,
          );
    return sherpa.OfflineTts(sherpa.OfflineTtsConfig(model: model));
  }

  Map<String, Object?> _load(Map<dynamic, dynamic> m) {
    if (!_bound) {
      sherpa.initBindings();
      _bound = true;
    }
    _free();
    final int threads = m['threads'] as int;
    for (final String lang in <String>['ar', 'en']) {
      final Map<dynamic, dynamic>? v = m[lang] as Map<dynamic, dynamic>?;
      if (v == null) {
        continue;
      }
      final String key = v['key'] as String;
      sherpa.OfflineTts? tts = _models[key];
      if (tts == null) {
        tts = _open(v, threads);
        if (tts.sampleRate <= 0) {
          tts.free();
          throw StateError('cannot open the $lang voice');
        }
        _models[key] = tts;
      }
      _voices[lang] = _Voice(
        tts,
        v['kind'] as String,
        v['speaker'] as int,
        v['steps'] as int,
        (v['speed'] as num).toDouble(),
      );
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
    for (final sherpa.OfflineTts v in _models.values) {
      v.free();
    }
    _models.clear();
    _voices.clear();
    _tashkeel?.dispose();
    _tashkeel = null;
  }
}
