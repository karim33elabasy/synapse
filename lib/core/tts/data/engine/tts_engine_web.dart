import 'package:synapse/core/tts/domain/tts_engine.dart';
import 'package:synapse/core/tts/domain/tts_lang.dart';

TtsEngine createEngine() => const UnsupportedTtsEngine();

/// The web build has no offline voices: every call stays on screen and the page says so.
class UnsupportedTtsEngine implements TtsEngine {
  const UnsupportedTtsEngine();

  @override
  bool get isSupported => false;

  @override
  Future<void> load(EngineFiles files) async {}

  @override
  Future<String> diacritize(String text) async => text;

  @override
  Future<Pcm> synthesize(
    TtsLang lang, {
    required String phonemes,
    required String text,
    double speed = 1,
  }) => Future<Pcm>.error(StateError('speech is not available in this build'));

  @override
  Future<void> dispose() async {}
}
