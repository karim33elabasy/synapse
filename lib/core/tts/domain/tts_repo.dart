import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/tts/domain/rules/announcement_text.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';
import 'package:synapse/core/tts/domain/tts_status.dart';

/// Options for one test sentence (the gallery's speech test page); null fields use the PC's
/// settings.
class SpeakOptions {
  const SpeakOptions({this.speed, this.volume, this.repeat, this.chime});

  final double? speed;
  final double? volume;
  final int? repeat;
  final bool? chime;
}

/// Calling patients aloud on this PC: settings, voices, the names dictionary and the speaker.
abstract class TtsRepo {
  /// Live settings of this PC (defaults when never saved).
  Stream<Either<Failure, TtsSettings>> watchSettings();

  Future<Either<Failure, void>> saveSettings({required TtsSettings settings});

  /// Live state of the voices (installed, downloading, ready…).
  Stream<TtsStatus> watchStatus();

  /// Loads the chosen voices when they are on the PC (call once at start and after a change).
  Future<Either<Failure, void>> start();

  /// Downloads the chosen voices that are missing, then loads them.
  Future<Either<Failure, void>> downloadVoices();

  /// Stops a download under way; it is then not started automatically again on this PC.
  Future<Either<Failure, void>> cancelDownload();

  /// Downloads the chosen voices when they are missing, unless the owner cancelled it before.
  Future<Either<Failure, void>> autoDownload();

  /// Installs a voice from an archive file copied by hand, then loads it.
  Future<Either<Failure, void>> installFromFile({required String path});

  /// Says the call (chime, sentence, repeats) after any call already playing.
  Future<Either<Failure, void>> announceCall({required CallFacts facts});

  /// Says [text] once in the queue, for testing; returns what was sent to the voice.
  Future<Either<Failure, SpokenText>> speak({
    required String text,
    SpeakOptions options = const SpeakOptions(),
  });

  /// What [text] would be sent as, without saying it.
  Future<Either<Failure, SpokenText>> preview({required String text});

  /// Stops what is playing and drops the queue.
  Future<Either<Failure, void>> stop();

  /// Spoken spellings staff saved on this PC (typed → spoken).
  Stream<Either<Failure, Map<String, String>>> watchCorrections();

  Future<Either<Failure, void>> saveCorrection({required String typed, required String spoken});

  Future<Either<Failure, void>> removeCorrection({required String typed});
}
