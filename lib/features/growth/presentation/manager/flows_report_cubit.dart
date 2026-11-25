import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/flow_report_row.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';

/// How the messages table is sorted.
enum MessagesSort { flow, stops, read, replied }

class FlowsReportState extends Equatable {
  const FlowsReportState({
    required this.filter,
    this.report,
    this.sort = MessagesSort.flow,
    this.failure,
    this.loading = true,
  });

  final GrowthFilter filter;
  final FlowsReport? report;
  final MessagesSort sort;
  final Failure? failure;
  final bool loading;

  /// The messages in the chosen order (stops, read and replied by their rate, highest first).
  List<MessageReportRow> get messages {
    final List<MessageReportRow> l = <MessageReportRow>[...?report?.messages];
    final int Function(MessageReportRow) key = switch (sort) {
      MessagesSort.flow => (_) => 0,
      MessagesSort.stops => (MessageReportRow m) => m.permille(m.stopped),
      MessagesSort.read => (MessageReportRow m) => m.permille(m.read),
      MessagesSort.replied => (MessageReportRow m) => m.permille(m.replied),
    };
    if (sort != MessagesSort.flow) {
      l.sort((MessageReportRow a, MessageReportRow b) => key(b).compareTo(key(a)));
    }
    return l;
  }

  FlowsReportState copyWith({
    GrowthFilter? filter,
    FlowsReport? report,
    MessagesSort? sort,
    Failure? failure,
    bool clearFailure = false,
    bool? loading,
  }) => FlowsReportState(
    filter: filter ?? this.filter,
    report: report ?? this.report,
    sort: sort ?? this.sort,
    failure: clearFailure ? null : (failure ?? this.failure),
    loading: loading ?? this.loading,
  );

  @override
  List<Object?> get props => <Object?>[filter, report, sort, failure, loading];
}

/// The flows and messages page (specs/019 T029) for the period and branch of [filters], again whenever its data
/// changes. [sortBy] opens the messages sorted (the quality alert's button sorts by stops).
class FlowsReportCubit extends Cubit<FlowsReportState> {
  FlowsReportCubit({
    required this.watch,
    required this.filters,
    MessagesSort sortBy = MessagesSort.flow,
  }) : super(FlowsReportState(filter: filters.state, sort: sortBy));

  final WatchFlowsReportUsecase watch;
  final GrowthFilterCubit filters;
  StreamSubscription<GrowthFilter>? _filterSub;
  StreamSubscription<Either<Failure, FlowsReport>>? _sub;

  void start() {
    _filterSub ??= filters.stream.listen(_load);
    _load(filters.state);
  }

  void retry() => _load(state.filter);

  void sort(MessagesSort s) => emit(state.copyWith(sort: s));

  void _load(GrowthFilter f) {
    _sub?.cancel();
    emit(state.copyWith(filter: f, loading: true, clearFailure: true));
    _sub = watch(f.period, branchId: f.branchId).listen((Either<Failure, FlowsReport> r) {
      if (isClosed) {
        return;
      }
      r.fold(
        (Failure x) => emit(state.copyWith(failure: x, loading: false)),
        (FlowsReport x) => emit(state.copyWith(report: x, loading: false, clearFailure: true)),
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
