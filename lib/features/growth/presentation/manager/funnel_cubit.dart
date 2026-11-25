import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/entities/funnel_result.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';

class FunnelState extends Equatable {
  const FunnelState({
    required this.filter,
    this.funnel = const FunnelFilter(),
    this.result,
    this.campaigns = const <({String id, String name})>[],
    this.failure,
    this.loading = true,
  });

  final GrowthFilter filter;
  final FunnelFilter funnel;
  final FunnelResult? result;

  /// The period's campaigns (reports.money_ads only; empty for everyone else).
  final List<({String id, String name})> campaigns;
  final Failure? failure;
  final bool loading;

  FunnelState copyWith({
    GrowthFilter? filter,
    FunnelFilter? funnel,
    FunnelResult? result,
    List<({String id, String name})>? campaigns,
    Failure? failure,
    bool clearFailure = false,
    bool? loading,
  }) => FunnelState(
    filter: filter ?? this.filter,
    funnel: funnel ?? this.funnel,
    result: result ?? this.result,
    campaigns: campaigns ?? this.campaigns,
    failure: clearFailure ? null : (failure ?? this.failure),
    loading: loading ?? this.loading,
  );

  @override
  List<Object?> get props => <Object?>[filter, funnel, result, campaigns, failure, loading];
}

/// The funnel and the loss table (specs/019 T026) for the period and branch of [filters] and the chosen source and
/// campaign, again whenever their data changes. [getCampaigns] is given only to reports.money_ads holders.
class FunnelCubit extends Cubit<FunnelState> {
  FunnelCubit({required this.watchFunnel, required this.filters, this.getCampaigns})
    : super(FunnelState(filter: filters.state));

  final WatchFunnelUsecase watchFunnel;
  final GetGrowthCampaignsUsecase? getCampaigns;
  final GrowthFilterCubit filters;
  StreamSubscription<GrowthFilter>? _filterSub;
  StreamSubscription<Either<Failure, FunnelResult>>? _sub;

  void start() {
    _filterSub ??= filters.stream.listen((GrowthFilter f) => _load(f, state.funnel));
    _load(filters.state, state.funnel);
  }

  void retry() => _load(state.filter, state.funnel);

  /// Only the people whose first message came from [source] (null = all).
  void source(LeadSource? source) =>
      _load(state.filter, FunnelFilter(source: source, campaignId: state.funnel.campaignId));

  /// Only the people whose first ad is in [campaignId] (null = every campaign).
  void campaign(String? campaignId) =>
      _load(state.filter, FunnelFilter(source: state.funnel.source, campaignId: campaignId));

  Future<void> _campaigns(GrowthFilter f) async {
    final GetGrowthCampaignsUsecase? get = getCampaigns;
    if (get == null) {
      return;
    }
    final Either<Failure, List<({String id, String name})>> r = await get(f.period);
    if (!isClosed) {
      emit(state.copyWith(campaigns: r.getOrElse(() => const <({String id, String name})>[])));
    }
  }

  void _load(GrowthFilter f, FunnelFilter funnel) {
    _sub?.cancel();
    final bool newPeriod = f != state.filter || state.campaigns.isEmpty;
    emit(state.copyWith(filter: f, funnel: funnel, loading: true, clearFailure: true));
    if (newPeriod) {
      unawaited(_campaigns(f));
    }
    _sub = watchFunnel(f.period, funnel, branchId: f.branchId).listen((
      Either<Failure, FunnelResult> r,
    ) {
      if (isClosed) {
        return;
      }
      r.fold(
        (Failure x) => emit(state.copyWith(failure: x, loading: false)),
        (FunnelResult x) => emit(state.copyWith(result: x, loading: false, clearFailure: true)),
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
