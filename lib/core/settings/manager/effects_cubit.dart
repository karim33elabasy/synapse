import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/settings/domain/effects_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// What this PC chose for visual effects and motion, and what Automatic found out.
class EffectsState {
  const EffectsState({
    this.setting = EffectsSetting.auto,
    this.autoLevel = EffectsLevel.full,
    this.reduceMotion = false,
  });

  /// The hand choice, or [EffectsSetting.auto].
  final EffectsSetting setting;

  /// The level Automatic runs at (the stored one at start, lower after a step down).
  final EffectsLevel autoLevel;

  /// The "Reduce motion" switch of this PC (the system setting is read separately).
  final bool reduceMotion;

  /// The level the interface is drawn at: a hand choice wins, else [autoLevel].
  EffectsLevel get level => switch (setting) {
    EffectsSetting.auto => autoLevel,
    EffectsSetting.full => EffectsLevel.full,
    EffectsSetting.light => EffectsLevel.light,
    EffectsSetting.off => EffectsLevel.off,
  };

  EffectsState copyWith({EffectsSetting? setting, EffectsLevel? autoLevel, bool? reduceMotion}) {
    return EffectsState(
      setting: setting ?? this.setting,
      autoLevel: autoLevel ?? this.autoLevel,
      reduceMotion: reduceMotion ?? this.reduceMotion,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EffectsState &&
      other.setting == setting &&
      other.autoLevel == autoLevel &&
      other.reduceMotion == reduceMotion;

  @override
  int get hashCode => Object.hash(setting, autoLevel, reduceMotion);
}

/// App-wide visual effects and motion of this PC (specs/020). Starts at Automatic, Full,
/// motion on, until the stored values arrive.
class EffectsCubit extends Cubit<EffectsState> {
  EffectsCubit({
    required this.watchEffectsSettingUsecase,
    required this.setEffectsSettingUsecase,
    required this.watchReduceMotionUsecase,
    required this.setReduceMotionUsecase,
    required this.watchAutoEffectsUsecase,
    required this.saveAutoEffectsUsecase,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now,
       super(const EffectsState());

  final WatchEffectsSettingUsecase watchEffectsSettingUsecase;
  final SetEffectsSettingUsecase setEffectsSettingUsecase;
  final WatchReduceMotionUsecase watchReduceMotionUsecase;
  final SetReduceMotionUsecase setReduceMotionUsecase;
  final WatchAutoEffectsUsecase watchAutoEffectsUsecase;
  final SaveAutoEffectsUsecase saveAutoEffectsUsecase;
  final DateTime Function() _now;

  /// A step-down older than this is tried again one level higher at the next start.
  static const Duration recheckAfter = Duration(days: 7);

  final List<StreamSubscription<Object?>> _subscriptions = <StreamSubscription<Object?>>[];
  bool _autoSeen = false;

  void watch() {
    _cancel();
    _autoSeen = false;
    _subscriptions
      ..add(
        watchEffectsSettingUsecase(params: const NoParams()).listen((
          Either<Failure, EffectsSetting> r,
        ) {
          r.fold((Failure _) {}, (EffectsSetting v) => emit(state.copyWith(setting: v)));
        }),
      )
      ..add(
        watchReduceMotionUsecase(params: const NoParams()).listen((Either<Failure, bool> r) {
          r.fold((Failure _) {}, (bool v) => emit(state.copyWith(reduceMotion: v)));
        }),
      )
      ..add(
        watchAutoEffectsUsecase(params: const NoParams()).listen((Either<Failure, AutoEffects?> r) {
          r.fold((Failure _) {}, _onAuto);
        }),
      );
  }

  void _onAuto(AutoEffects? stored) {
    if (!_autoSeen) {
      // The first value is what the last session learned; an old step-down is tried one level higher.
      _autoSeen = true;
      EffectsLevel level = stored?.level ?? EffectsLevel.full;
      if (stored != null &&
          stored.reason != AutoEffectsReason.none &&
          _now().difference(stored.at) > recheckAfter) {
        level = level.higher;
      }
      emit(state.copyWith(autoLevel: level));
      return;
    }
    // During a session the level never goes up: later values are our own writes.
    final EffectsLevel level = stored?.level ?? state.autoLevel;
    if (level.index >= state.autoLevel.index) {
      emit(state.copyWith(autoLevel: level));
    }
  }

  /// Shows [setting] at once and keeps it on this PC.
  Future<void> setSetting(EffectsSetting setting) async {
    emit(state.copyWith(setting: setting));
    await setEffectsSettingUsecase(params: setting);
  }

  Future<void> setReduceMotion(bool value) async {
    emit(state.copyWith(reduceMotion: value));
    await setReduceMotionUsecase(params: value);
  }

  /// The governor stepped down to [level]. Saved only while the setting is Automatic: a hand
  /// choice is never replaced and never learns.
  Future<void> recordAuto(EffectsLevel level, AutoEffectsReason reason) async {
    if (state.setting != EffectsSetting.auto) {
      return;
    }
    emit(state.copyWith(autoLevel: level));
    await saveAutoEffectsUsecase(
      params: AutoEffects(level: level, reason: reason, at: _now()),
    );
  }

  void _cancel() {
    for (final StreamSubscription<Object?> s in _subscriptions) {
      unawaited(s.cancel());
    }
    _subscriptions.clear();
  }

  @override
  Future<void> close() {
    _cancel();
    return super.close();
  }
}
