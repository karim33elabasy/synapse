import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/tags/domain/entities/engagement_settings.dart';
import 'package:synapse/features/tags/domain/usecases/temperature_settings_usecases.dart';

class TemperatureSettingsState extends Equatable {
  const TemperatureSettingsState({
    this.loaded = false,
    this.saved = EngagementSettings.defaults,
    this.counts,
    this.invalid = const <EngagementField>{},
    this.busy = false,
    this.failure,
    this.savedCount = 0,
  });

  final bool loaded;

  /// The clinic's thresholds as stored on this PC.
  final EngagementSettings saved;

  /// Hot, warm and cold with the numbers on screen; null until worked out.
  final TemperatureCounts? counts;

  /// Fields whose text is not a whole number in range.
  final Set<EngagementField> invalid;
  final bool busy;
  final Failure? failure;

  /// Changes with each save, so the screen confirms each one.
  final int savedCount;

  TemperatureSettingsState copyWith({
    bool? loaded,
    EngagementSettings? saved,
    TemperatureCounts? counts,
    Set<EngagementField>? invalid,
    bool? busy,
    Failure? Function()? failure,
    int? savedCount,
  }) => TemperatureSettingsState(
    loaded: loaded ?? this.loaded,
    saved: saved ?? this.saved,
    counts: counts ?? this.counts,
    invalid: invalid ?? this.invalid,
    busy: busy ?? this.busy,
    failure: failure == null ? this.failure : failure(),
    savedCount: savedCount ?? this.savedCount,
  );

  @override
  List<Object?> get props => <Object?>[loaded, saved, counts, invalid, busy, failure, savedCount];
}

/// Settings › Temperature (specs/016 T042): the five thresholds, a live count of hot, warm and
/// cold for the numbers being typed, Back to defaults and Save (`tags.manage`).
class TemperatureSettingsCubit extends Cubit<TemperatureSettingsState> {
  TemperatureSettingsCubit({
    required this.canEdit,
    required this.watchUsecase,
    required this.previewUsecase,
    required this.saveUsecase,
    this.debounce = const Duration(milliseconds: 250),
  }) : super(const TemperatureSettingsState());

  final bool canEdit;
  final WatchEngagementSettingsUsecase watchUsecase;
  final PreviewTemperatureCountsUsecase previewUsecase;
  final SaveEngagementSettingsUsecase saveUsecase;
  final Duration debounce;

  StreamSubscription<Either<Failure, EngagementSettings>>? _sub;
  Timer? _timer;
  int _asked = 0;

  void start() {
    _sub ??= watchUsecase(params: const NoParams()).listen((Either<Failure, EngagementSettings> r) {
      r.fold((Failure f) => _emit(state.copyWith(loaded: true, failure: () => f)), (
        EngagementSettings s,
      ) {
        final bool first = !state.loaded;
        _emit(state.copyWith(loaded: true, saved: s));
        if (first) {
          unawaited(_preview(s));
        }
      });
    });
  }

  void _emit(TemperatureSettingsState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  Future<void> _preview(EngagementSettings s) async {
    final int ask = ++_asked;
    final Either<Failure, TemperatureCounts> r = await previewUsecase(params: s);
    if (ask == _asked) {
      r.fold((_) {}, (TemperatureCounts c) => _emit(state.copyWith(counts: c)));
    }
  }

  /// The typed numbers changed: check them, and recount once typing pauses.
  void edited(Map<EngagementField, String> text) {
    final Set<EngagementField> bad = EngagementSettings.invalid(text);
    _emit(state.copyWith(invalid: bad, failure: () => null));
    _timer?.cancel();
    final EngagementSettings? s = EngagementSettings.parse(text);
    if (s != null) {
      _timer = Timer(debounce, () => unawaited(_preview(s)));
    }
  }

  /// Saves the typed numbers; false when one is out of range or saving failed.
  Future<bool> save(Map<EngagementField, String> text) async {
    final EngagementSettings? s = EngagementSettings.parse(text);
    if (s == null) {
      _emit(state.copyWith(invalid: EngagementSettings.invalid(text)));
      return false;
    }
    _emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, Unit> r = await saveUsecase(params: s);
    return r.fold(
      (Failure f) {
        _emit(state.copyWith(busy: false, failure: () => f));
        return false;
      },
      (_) {
        _emit(state.copyWith(busy: false, savedCount: state.savedCount + 1));
        return true;
      },
    );
  }

  @override
  Future<void> close() async {
    _timer?.cancel();
    await _sub?.cancel();
    return super.close();
  }
}
