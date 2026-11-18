import 'package:synapse/core/tts/data/engine/tts_engine_native.dart'
    if (dart.library.js_interop) 'package:synapse/core/tts/data/engine/tts_engine_web.dart'
    as impl;
import 'package:synapse/core/tts/domain/tts_engine.dart';

/// The speech engine of this build: sherpa-onnx on Windows, macOS, Linux, Android and iOS; none
/// on the web (calls stay on screen there).
TtsEngine createTtsEngine() => impl.createEngine();
