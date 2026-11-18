import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';

/// Where the announcer stands on this PC.
enum TtsPhase {
  /// This build cannot run the voices (the web build): calls stay on screen only.
  unsupported,

  /// No voice is installed yet.
  missing,
  downloading,
  installing,
  loading,
  ready,

  /// The voices could not be loaded; calls show on screen and ring the chime.
  failed,
}

class TtsStatus extends Equatable {
  const TtsStatus({
    this.phase = TtsPhase.missing,
    this.progress = 0,
    this.installed = const <String>{},
    this.messageKey,
    this.speaking = false,
  });

  final TtsPhase phase;

  /// Download progress 0–1 while [phase] is downloading.
  final double progress;

  /// Ids of the voices on this PC.
  final Set<String> installed;

  /// Why the last step failed (translation key).
  final String? messageKey;
  final bool speaking;

  bool get isReady => phase == TtsPhase.ready;
  bool get isBusy =>
      phase == TtsPhase.downloading || phase == TtsPhase.installing || phase == TtsPhase.loading;

  TtsStatus copyWith({
    TtsPhase? phase,
    double? progress,
    Set<String>? installed,
    String? messageKey,
    bool clearMessage = false,
    bool? speaking,
  }) => TtsStatus(
    phase: phase ?? this.phase,
    progress: progress ?? this.progress,
    installed: installed ?? this.installed,
    messageKey: clearMessage ? null : (messageKey ?? this.messageKey),
    speaking: speaking ?? this.speaking,
  );

  @override
  List<Object?> get props => <Object?>[phase, progress, installed, messageKey, speaking];
}

/// A speech step failed; [messageKey] says why in words for the screen.
class TtsFailure extends Failure {
  const TtsFailure(String key, {String detail = 'tts'})
    : super(errorMessage: detail, messageKey: key);
}

/// What a test or preview said: the text as sent to the voice (diacritized) and its phonemes.
class SpokenText extends Equatable {
  const SpokenText({required this.spoken, required this.phonemes});

  final String spoken;
  final String phonemes;

  @override
  List<Object?> get props => <Object?>[spoken, phonemes];
}
