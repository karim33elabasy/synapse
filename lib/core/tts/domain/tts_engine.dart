import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';
import 'package:synapse/core/tts/domain/tts_voice.dart';

/// Mono audio, samples in [-1, 1].
class Pcm {
  const Pcm(this.samples, this.sampleRate);

  final Float32List samples;
  final int sampleRate;

  Duration get duration => sampleRate == 0
      ? Duration.zero
      : Duration(microseconds: samples.length * 1000000 ~/ sampleRate);
}

/// One installed voice as the engine loads it: the package's files on disk, the kind of model,
/// the speaker and its tuning.
class VoiceFiles extends Equatable {
  const VoiceFiles({
    required this.files,
    this.kind = VoiceKind.piper,
    this.speaker = 0,
    this.tuning = const VoiceTuning(),
  });

  /// A Piper voice from its model and token list (the samples tool, tests).
  VoiceFiles.piper({
    required String model,
    required String tokens,
    VoiceTuning tuning = const VoiceTuning(),
  }) : this(files: <String, String>{'model.onnx': model, 'tokens.txt': tokens}, tuning: tuning);

  /// Local file name (as in [TtsVoicePack.files]) → path.
  final Map<String, String> files;
  final VoiceKind kind;
  final int speaker;
  final VoiceTuning tuning;

  /// Same model files and model settings: one loaded model serves both languages.
  String get modelKey {
    final String scales = kind == VoiceKind.piper
        ? '${tuning.noiseScale},${tuning.noiseScaleW},${tuning.lengthScale}'
        : '';
    return '${kind.name}|${files.values.join('|')}|$scales';
  }

  @override
  List<Object?> get props => <Object?>[files, kind, speaker, tuning];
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

  /// Says one phrase with the voice of [lang]: Piper voices read [phonemes], Supertonic reads
  /// [text] (the spoken, diacritized text).
  Future<Pcm> synthesize(
    TtsLang lang, {
    required String phonemes,
    required String text,
    double speed = 1,
  });

  Future<void> dispose();
}
