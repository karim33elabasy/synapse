import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/earned_row.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/usecases/growth_usecases.dart';

class EarnedMonthsState extends Equatable {
  const EarnedMonthsState({this.months, this.failure});

  /// Newest first; null while loading.
  final List<EarnedMonth>? months;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[months, failure];
}

/// "Synapse earned you › detail" (specs/019 T018, FR-016): the months since the start, and the people behind a
/// month with their counted payments, refunds and "also".
class EarnedMonthsCubit extends Cubit<EarnedMonthsState> {
  EarnedMonthsCubit({required this.watchMonths, required this.getPeople})
    : super(const EarnedMonthsState());

  final GetEarnedMonthsUsecase watchMonths;
  final GetEarnedPeopleUsecase getPeople;
  StreamSubscription<Either<Failure, List<EarnedMonth>>>? _sub;

  void start() {
    _sub?.cancel();
    _sub = watchMonths().listen((Either<Failure, List<EarnedMonth>> r) {
      if (!isClosed) {
        emit(
          r.fold(
            (Failure f) => EarnedMonthsState(months: state.months, failure: f),
            (List<EarnedMonth> m) => EarnedMonthsState(months: m.reversed.toList()),
          ),
        );
      }
    });
  }

  void retry() => start();

  /// The people of [month] (the whole month, or up to today for the current one).
  Future<Either<Failure, List<EarnedPerson>>> people(GrowthPeriod period) => getPeople(period);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
