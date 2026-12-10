import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/tts/domain/tts_repo.dart';
import 'package:synapse/core/tts/domain/tts_settings.dart';
import 'package:synapse/core/tts/domain/tts_status.dart';
import 'package:synapse/core/tts/domain/tts_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class TtsState extends Equatable {
  const TtsState({
    this.settings = const TtsSettings(),
    this.status = const TtsStatus(),
    this.corrections = const <String, String>{},
    this.lastSpoken,
    this.failureKey,
    this.saved = 0,
  });

  final TtsSettings settings;
  final TtsStatus status;

  /// Spoken spellings staff saved on this PC.
  final Map<String, String> corrections;

  /// What the last test or preview sent to the voice.
  final SpokenText? lastSpoken;

  /// The last action's failure (translation key), shown once.
  final String? failureKey;

  /// Bumps on every successful save, so a screen can confirm it.
  final int saved;

  TtsState copyWith({
    TtsSettings? settings,
    TtsStatus? status,
    Map<String, String>? corrections,
    SpokenText? lastSpoken,
    String? failureKey,
    bool clearFailure = false,
    int? saved,
  }) => TtsState(
    settings: settings ?? this.settings,
    status: status ?? this.status,
    corrections: corrections ?? this.corrections,
    lastSpoken: lastSpoken ?? this.lastSpoken,
    failureKey: clearFailure ? null : (failureKey ?? this.failureKey),
    saved: saved ?? this.saved,
  );

  @override
  List<Object?> get props => <Object?>[
    settings,
    status,
    corrections,
    lastSpoken,
    failureKey,
    saved,
  ];
}

/// The announcer on this PC: its settings, the voices' state, tests and name corrections. Shared
/// by the calling settings, the pronunciation screen and the gallery's speech test page.
class TtsCubit extends Cubit<TtsState> {
  TtsCubit({
    required this.watchSettingsUsecase,
    required this.saveSettingsUsecase,
    required this.watchStatusUsecase,
    required this.startUsecase,
    required this.downloadUsecase,
    required this.installFromFileUsecase,
    required this.speakUsecase,
    required this.previewUsecase,
    required this.stopUsecase,
    required this.watchCorrectionsUsecase,
    required this.saveCorrectionUsecase,
    required this.removeCorrectionUsecase,
    this.cancelDownloadUsecase,
    this.autoDownloadUsecase,
  }) : super(const TtsState());

  final WatchTtsSettingsUsecase watchSettingsUsecase;
  final SaveTtsSettingsUsecase saveSettingsUsecase;
  final WatchTtsStatusUsecase watchStatusUsecase;
  final StartTtsUsecase startUsecase;
  final DownloadVoicesUsecase downloadUsecase;
  final InstallVoiceFromFileUsecase installFromFileUsecase;
  final SpeakTextUsecase speakUsecase;
  final PreviewSpeechUsecase previewUsecase;
  final StopSpeechUsecase stopUsecase;
  final WatchCorrectionsUsecase watchCorrectionsUsecase;
  final SaveCorrectionUsecase saveCorrectionUsecase;
  final RemoveCorrectionUsecase removeCorrectionUsecase;

  /// Cancel on the download shown in the alerts panel. Null: not offered.
  final CancelVoiceDownloadUsecase? cancelDownloadUsecase;

  /// Starts the voice download when the app opens and the voices are missing. Null: not done.
  final AutoDownloadVoicesUsecase? autoDownloadUsecase;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  /// Watches settings, voices and corrections. [load] also loads the voices (once per app run).
  void watch({bool load = false}) {
    _subs
      ..add(
        watchSettingsUsecase(params: const NoParams()).listen((Either<Failure, TtsSettings> r) {
          r.fold((_) {}, (TtsSettings s) => isClosed ? null : emit(state.copyWith(settings: s)));
        }),
      )
      ..add(
        watchStatusUsecase(params: const NoParams()).listen((TtsStatus s) {
          if (!isClosed) {
            emit(state.copyWith(status: s));
          }
        }),
      )
      ..add(
        watchCorrectionsUsecase(params: const NoParams())
            .listen((Either<Failure, Map<String, String>> r) {
              r.fold(
                (_) {},
                (Map<String, String> m) => isClosed ? null : emit(state.copyWith(corrections: m)),
              );
            }),
      );
    if (load) {
      unawaited(_startThenFetch());
    }
  }

  Future<void> _startThenFetch() async {
    await startUsecase(params: const NoParams());
    final AutoDownloadVoicesUsecase? auto = autoDownloadUsecase;
    if (auto != null && !isClosed) {
      (await auto(params: const NoParams())).fold(_fail, (_) {});
    }
  }

  /// Stops the voice download; it does not start by itself again on this PC.
  Future<void> cancelDownload() async {
    await cancelDownloadUsecase?.call(params: const NoParams());
  }

  bool get canCancelDownload => cancelDownloadUsecase != null;

  void _fail(Failure f) {
    if (!isClosed) {
      emit(state.copyWith(failureKey: f.messageKey));
    }
  }

  Future<void> save(TtsSettings s) async {
    emit(state.copyWith(settings: s, clearFailure: true));
    final Either<Failure, void> r = await saveSettingsUsecase(params: s);
    if (isClosed) {
      return;
    }
    r.fold(_fail, (_) => emit(state.copyWith(saved: state.saved + 1)));
  }

  Future<void> download() async {
    emit(state.copyWith(clearFailure: true));
    (await downloadUsecase(params: const NoParams())).fold(_fail, (_) {});
  }

  Future<void> installFromFile(String path) async {
    emit(state.copyWith(clearFailure: true));
    (await installFromFileUsecase(params: path)).fold(_fail, (_) {});
  }

  Future<void> retry() async {
    emit(state.copyWith(clearFailure: true));
    (await startUsecase(params: const NoParams())).fold(_fail, (_) {});
  }

  Future<void> speak(String text, {SpeakOptions options = const SpeakOptions()}) async {
    if (text.trim().isEmpty) {
      return;
    }
    emit(state.copyWith(clearFailure: true));
    final Either<Failure, SpokenText> r = await speakUsecase(
      params: SpeakTextParams(text, options: options),
    );
    if (isClosed) {
      return;
    }
    r.fold(_fail, (SpokenText s) => emit(state.copyWith(lastSpoken: s)));
  }

  /// What [text] would be said as (no sound); also returns it for the caller.
  Future<SpokenText?> preview(String text) async {
    if (text.trim().isEmpty) {
      return null;
    }
    final Either<Failure, SpokenText> r = await previewUsecase(params: text);
    if (isClosed) {
      return null;
    }
    return r.fold(
      (Failure f) {
        _fail(f);
        return null;
      },
      (SpokenText s) {
        emit(state.copyWith(lastSpoken: s));
        return s;
      },
    );
  }

  Future<void> stop() async {
    await stopUsecase(params: const NoParams());
  }

  Future<void> saveCorrection(String typed, String spoken) async {
    if (typed.trim().isEmpty || spoken.trim().isEmpty) {
      return;
    }
    final Either<Failure, void> r = await saveCorrectionUsecase(
      params: SaveCorrectionParams(typed: typed, spoken: spoken),
    );
    if (isClosed) {
      return;
    }
    r.fold(_fail, (_) => emit(state.copyWith(saved: state.saved + 1)));
  }

  Future<void> removeCorrection(String typed) async {
    (await removeCorrectionUsecase(params: typed)).fold(_fail, (_) {});
  }

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
