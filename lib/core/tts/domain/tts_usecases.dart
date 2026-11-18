import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/tts/domain/rules/announcement_text.dart';
import 'package:synapse/core/tts/domain/tts_repo.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';
import 'package:synapse/core/tts/domain/tts_status.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class WatchTtsSettingsUsecase extends StreamUsecase<TtsSettings, NoParams> {
  const WatchTtsSettingsUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Stream<Either<Failure, TtsSettings>> call({required NoParams params}) => repo.watchSettings();
}

class SaveTtsSettingsUsecase extends MainUsecase<void, TtsSettings> {
  const SaveTtsSettingsUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, void>> call({required TtsSettings params}) =>
      repo.saveSettings(settings: params);
}

/// Live state of the voices. Not an Either: the state itself carries what went wrong.
class WatchTtsStatusUsecase {
  const WatchTtsStatusUsecase({required this.repo});
  final TtsRepo repo;

  Stream<TtsStatus> call({required NoParams params}) => repo.watchStatus();
}

class StartTtsUsecase extends MainUsecase<void, NoParams> {
  const StartTtsUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, void>> call({required NoParams params}) => repo.start();
}

class DownloadVoicesUsecase extends MainUsecase<void, NoParams> {
  const DownloadVoicesUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, void>> call({required NoParams params}) => repo.downloadVoices();
}

class CancelVoiceDownloadUsecase extends MainUsecase<void, NoParams> {
  const CancelVoiceDownloadUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, void>> call({required NoParams params}) => repo.cancelDownload();
}

class AutoDownloadVoicesUsecase extends MainUsecase<void, NoParams> {
  const AutoDownloadVoicesUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, void>> call({required NoParams params}) => repo.autoDownload();
}

class InstallVoiceFromFileUsecase extends MainUsecase<void, String> {
  const InstallVoiceFromFileUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, void>> call({required String params}) =>
      repo.installFromFile(path: params);
}

/// Says a patient call over the speaker (after any call already playing).
class AnnounceCallUsecase extends MainUsecase<void, CallFacts> {
  const AnnounceCallUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, void>> call({required CallFacts params}) =>
      repo.announceCall(facts: params);
}

class SpeakTextParams {
  const SpeakTextParams(this.text, {this.options = const SpeakOptions()});
  final String text;
  final SpeakOptions options;
}

class SpeakTextUsecase extends MainUsecase<SpokenText, SpeakTextParams> {
  const SpeakTextUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, SpokenText>> call({required SpeakTextParams params}) =>
      repo.speak(text: params.text, options: params.options);
}

class PreviewSpeechUsecase extends MainUsecase<SpokenText, String> {
  const PreviewSpeechUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, SpokenText>> call({required String params}) => repo.preview(text: params);
}

class StopSpeechUsecase extends MainUsecase<void, NoParams> {
  const StopSpeechUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, void>> call({required NoParams params}) => repo.stop();
}

class WatchCorrectionsUsecase extends StreamUsecase<Map<String, String>, NoParams> {
  const WatchCorrectionsUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Stream<Either<Failure, Map<String, String>>> call({required NoParams params}) =>
      repo.watchCorrections();
}

class SaveCorrectionParams {
  const SaveCorrectionParams({required this.typed, required this.spoken});
  final String typed;
  final String spoken;
}

class SaveCorrectionUsecase extends MainUsecase<void, SaveCorrectionParams> {
  const SaveCorrectionUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, void>> call({required SaveCorrectionParams params}) =>
      repo.saveCorrection(typed: params.typed, spoken: params.spoken);
}

class RemoveCorrectionUsecase extends MainUsecase<void, String> {
  const RemoveCorrectionUsecase({required this.repo});
  final TtsRepo repo;

  @override
  Future<Either<Failure, void>> call({required String params}) =>
      repo.removeCorrection(typed: params);
}
