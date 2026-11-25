import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';

class DashboardState extends Equatable {
  const DashboardState({required this.filter, this.tiles, this.failure, this.loading = true});

  final GrowthFilter filter;

  /// The last tiles worked out; kept while a new period is counted.
  final DashboardTiles? tiles;
  final Failure? failure;
  final bool loading;

  @override
  List<Object?> get props => <Object?>[filter, tiles, failure, loading];
}

/// The dashboard's tiles (specs/019 T021, T022) for the period and branch of [filters], again whenever their data
/// changes. Built for reports.growth; spend and ROAS are only worked out for reports.money_ads (the use case).
class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit({required this.watchDashboard, required this.filters})
    : super(DashboardState(filter: filters.state));

  final WatchDashboardUsecase watchDashboard;
  final GrowthFilterCubit filters;
  StreamSubscription<GrowthFilter>? _filterSub;
  StreamSubscription<Either<Failure, DashboardTiles>>? _sub;

  void start() {
    _filterSub ??= filters.stream.listen(_load);
    _load(filters.state);
  }

  void retry() => _load(state.filter);

  void _load(GrowthFilter f) {
    _sub?.cancel();
    emit(DashboardState(filter: f, tiles: state.tiles));
    _sub = watchDashboard(f.period, branchId: f.branchId).listen((
      Either<Failure, DashboardTiles> r,
    ) {
      if (isClosed) {
        return;
      }
      r.fold(
        (Failure x) => emit(
          DashboardState(filter: state.filter, tiles: state.tiles, failure: x, loading: false),
        ),
        (DashboardTiles t) => emit(DashboardState(filter: state.filter, tiles: t, loading: false)),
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
