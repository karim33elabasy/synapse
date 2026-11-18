import 'package:synapse/core/tts/data/engine/sherpa_tts_engine.dart';
import 'package:synapse/core/tts/domain/tts_engine.dart';
import 'package:synapse/core/utils/app_logger.dart';

TtsEngine createEngine() => SherpaTtsEngine(warn: AppLogger.warn);
