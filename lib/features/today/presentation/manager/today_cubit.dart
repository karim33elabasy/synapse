import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/today/domain/entities/today_entities.dart';
import 'package:synapse/features/today/domain/usecases/today_usecases.dart';

class TodayScreenState extends Equatable {
  const TodayScreenState({
    this.loaded = false,
    this.data = const TodayData(),
    this.ticked = const <String>{},
    this.failure,
  });

  final bool loaded;
  final TodayData data;

  /// Steps of the colleague panel ticked or skipped on this PC.
  final Set<String> ticked;
  final Failure? failure;

  TodayScreenState copyWith({
    bool? loaded,
    TodayData? data,
    Set<String>? ticked,
    Failure? failure,
    bool clearFailure = false,
  }) => TodayScreenState(
    loaded: loaded ?? this.loaded,
    data: data ?? this.data,
    ticked: ticked ?? this.ticked,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props => <Object?>[loaded, data, ticked, failure];
}

/// The Today screen's live data and the colleague's ticks.
class TodayScreenCubit extends Cubit<TodayScreenState> {
  TodayScreenCubit({
    required WatchTodayScreenUsecase watchToday,
    required WatchTickedStepsUsecase watchSteps,
    required this.tickUsecase,
  }) : super(const TodayScreenState()) {
    _subs
      ..add(
        watchToday(params: const NoParams()).listen((Either<Failure, TodayData> r) {
          r.fold(
            (Failure f) => _emit(state.copyWith(failure: f, loaded: true)),
            (TodayData d) => _emit(state.copyWith(data: d, loaded: true, clearFailure: true)),
          );
        }),
      )
      ..add(
        watchSteps(params: const NoParams()).listen((Either<Failure, Set<String>> r) {
          r.fold((_) {}, (Set<String> s) => _emit(state.copyWith(ticked: s)));
        }),
      );
  }

  final TickStepUsecase tickUsecase;
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void _emit(TodayScreenState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  Future<void> tick(String id, {bool skipped = false}) async {
    await tickUsecase(params: (id: id, skipped: skipped));
  }

  @override
  Future<void> close() {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
