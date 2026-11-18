import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';

/// Mono audio, samples in [-1, 1].
class Pcm {
  const Pcm(this.samples, this.sampleRate);

  final Float32List samples;
  final int sampleRate;

  Duration get duration => sampleRate == 0
      ? Duration.zero
      : Duration(microseconds: samples.length * 1000000 ~/ sampleRate);
}

/// Where one installed voice lives on disk.
class VoiceFiles extends Equatable {
  const VoiceFiles({required this.model, required this.tokens});

  final String model;
  final String tokens;

  @override
  List<Object?> get props => <Object?>[model, tokens];
}

/// What the engine should load: a voice per language and the diacritizer, each optional.
class EngineFiles extends Equatable {
  const EngineFiles({this.arabic, this.english, this.tashkeelModel, this.tashkeelMaps});

  final VoiceFiles? arabic;
  final VoiceFiles? english;

  /// libtashkeel's ONNX model (shipped with the app) and its JSON maps.
  final Uint8List? tashkeelModel;
  final String? tashkeelMaps;

  VoiceFiles? voiceFor(TtsLang lang) => lang == TtsLang.ar ? arabic : english;

  bool get hasTashkeel => tashkeelModel != null && tashkeelMaps != null;

  @override
  List<Object?> get props => <Object?>[arabic, english, tashkeelModel?.length, tashkeelMaps];
}

/// The offline speech engine: the voices and the diacritizer, run away from the UI thread.
abstract class TtsEngine {
  /// False where the platform cannot run the models (the web build).
  bool get isSupported;

  /// Loads (or reloads) the models. Throws when a file cannot be opened.
  Future<void> load(EngineFiles files);

  /// Fills the tashkeel of Arabic [text], keeping marks already written. Returns [text] when no
  /// diacritizer is loaded.
  Future<String> diacritize(String text);

  /// Says [phonemes] (one string per sentence) with the voice of [lang].
  Future<Pcm> synthesize(TtsLang lang, List<String> phonemes, {double speed = 1});

  Future<void> dispose();
}
