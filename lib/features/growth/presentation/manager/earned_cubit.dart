import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/usecases/growth_usecases.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';

class EarnedState extends Equatable {
  const EarnedState({required this.filter, this.card, this.failure, this.loading = true});

  final GrowthFilter filter;

  /// The last figures worked out; kept while a new period is counted.
  final EarnedCard? card;
  final Failure? failure;
  final bool loading;

  EarnedState copyWith({
    GrowthFilter? filter,
    EarnedCard? card,
    Failure? failure,
    bool clearFailure = false,
    bool? loading,
  }) => EarnedState(
    filter: filter ?? this.filter,
    card: card ?? this.card,
    failure: clearFailure ? null : (failure ?? this.failure),
    loading: loading ?? this.loading,
  );

  @override
  List<Object?> get props => <Object?>[filter, card, failure, loading];
}

/// "Synapse earned you" on the Growth dashboard (specs/019 T018): the period and branch of [filters], and since
/// the start, again whenever their data changes. Only built for `reports.money_ads` (the use case refuses others).
class EarnedCubit extends Cubit<EarnedState> {
  EarnedCubit({required this.watchEarned, required this.filters})
    : super(EarnedState(filter: filters.state));

  final WatchEarnedUsecase watchEarned;
  final GrowthFilterCubit filters;
  StreamSubscription<GrowthFilter>? _filterSub;
  StreamSubscription<Either<Failure, EarnedCard>>? _sub;

  void start() {
    _filterSub ??= filters.stream.listen(_load);
    _load(filters.state);
  }

  void retry() => _load(state.filter);

  void _load(GrowthFilter f) {
    _sub?.cancel();
    emit(state.copyWith(filter: f, loading: true, clearFailure: true));
    final GrowthPeriod p = f.period;
    _sub = watchEarned(p, branchId: f.branchId).listen((Either<Failure, EarnedCard> r) {
      if (isClosed) {
        return;
      }
      r.fold(
        (Failure x) => emit(state.copyWith(failure: x, loading: false)),
        (EarnedCard c) => emit(EarnedState(filter: state.filter, card: c, loading: false)),
      );
    });
  }

  @override
  Future<void> close() async {
    await _filterSub?.cancel();
    await _sub?.cancel();
    return super.close();
  }
}
