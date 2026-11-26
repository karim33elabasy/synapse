import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/roas_card.dart';
import 'package:synapse/features/growth/domain/usecases/roas_usecases.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';

class RoasState extends Equatable {
  const RoasState({required this.filter, this.card, this.failure});

  final GrowthFilter filter;

  /// The last card worked out; kept while a new period is counted.
  final RoasCard? card;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[filter, card, failure];
}

/// The plain ROAS card on the Growth dashboard (specs/023 US4): the period of [filters] (the card is for the whole
/// clinic, like spend), again whenever its data changes. Only built for `reports.money_ads`.
class RoasCubit extends Cubit<RoasState> {
  RoasCubit({required this.watchRoas, required this.filters})
    : super(RoasState(filter: filters.state));

  final WatchRoasCardUsecase watchRoas;
  final GrowthFilterCubit filters;
  StreamSubscription<GrowthFilter>? _filterSub;
  StreamSubscription<Either<Failure, RoasCard>>? _sub;

  void start() {
    _filterSub ??= filters.stream.listen(_load);
    _load(filters.state);
  }

  void retry() => _load(state.filter);

  void _load(GrowthFilter f) {
    unawaited(_sub?.cancel());
    emit(RoasState(filter: f, card: state.card));
    _sub = watchRoas(f.period).listen((Either<Failure, RoasCard> r) {
      if (isClosed) {
        return;
      }
      r.fold(
        (Failure x) => emit(RoasState(filter: state.filter, card: state.card, failure: x)),
        (RoasCard c) => emit(RoasState(filter: state.filter, card: c)),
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
