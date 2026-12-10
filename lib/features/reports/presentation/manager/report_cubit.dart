import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';

class ReportState extends Equatable {
  const ReportState({
    required this.filter,
    this.table,
    this.failure,
    this.loading = true,
    this.options = const ReportOptions(),
  });

  final ReportFilter filter;
  final ReportTable? table;
  final Failure? failure;

  /// Working the report out for the current filter (the old table stays on screen meanwhile).
  final bool loading;
  final ReportOptions options;

  ReportState copyWith({
    ReportFilter? filter,
    ReportTable? Function()? table,
    Failure? Function()? failure,
    bool? loading,
    ReportOptions? options,
  }) => ReportState(
    filter: filter ?? this.filter,
    table: table == null ? this.table : table(),
    failure: failure == null ? this.failure : failure(),
    loading: loading ?? this.loading,
    options: options ?? this.options,
  );

  @override
  List<Object?> get props => <Object?>[filter, table, failure, loading, options];
}

/// One report page (T053): the filter and the live table of one [ReportSpec].
class ReportCubit extends Cubit<ReportState> {
  ReportCubit({
    required this.spec,
    required this.today,
    required this.watchReport,
    required this.loadOptions,
    this.weekStart = DateTime.saturday,
    ReportFilter? initial,
  }) : super(
         ReportState(
           filter:
               initial ??
               ReportFilter(
                 period: ReportPeriod.of(
                   spec.id == 'daily_summary'
                       ? ReportPeriodPreset.today
                       : ReportPeriodPreset.thisMonth,
                   today(),
                   weekStart: weekStart,
                 ),
               ),
         ),
       );

  final ReportSpec<Object?> spec;
  final DateTime Function() today;
  final int weekStart;
  final WatchReportUsecase watchReport;
  final LoadReportOptionsUsecase loadOptions;

  StreamSubscription<Either<Failure, ReportTable>>? _sub;

  Future<void> start() async {
    _listen();
    final Either<Failure, ReportOptions> o = await loadOptions(params: const NoParams());
    if (!isClosed) {
      o.fold((_) {}, (ReportOptions v) => emit(state.copyWith(options: v)));
    }
  }

  void _listen() {
    unawaited(_sub?.cancel());
    emit(state.copyWith(loading: true, failure: () => null));
    _sub = watchReport(params: ReportParams(spec, state.filter))
        .listen((Either<Failure, ReportTable> r) {
          if (isClosed) {
            return;
          }
          r.fold(
            (Failure f) => emit(state.copyWith(failure: () => f, loading: false)),
            (ReportTable t) =>
                emit(state.copyWith(table: () => t, failure: () => null, loading: false)),
          );
        });
  }

  void _set(ReportFilter f) {
    if (f == state.filter) {
      return;
    }
    emit(state.copyWith(filter: f));
    _listen();
  }

  void setPreset(ReportPeriodPreset p) =>
      _set(state.filter.copyWith(period: ReportPeriod.of(p, today(), weekStart: weekStart)));

  void setRange(DateTime from, DateTime to) =>
      _set(state.filter.copyWith(period: ReportPeriod.custom(from, to)));

  void setBranch(String? id) => _set(state.filter.copyWith(branchId: () => id));

  void setDoctor(String? id) => _set(state.filter.copyWith(doctorId: () => id));

  void setGroupBy(ReportGroupBy? g) => _set(state.filter.copyWith(groupBy: () => g));

  void setMember(String? id) => _set(state.filter.copyWith(memberId: () => id));

  void setAction(String? a) => _set(state.filter.copyWith(action: () => a));

  void retry() => _listen();

  @override
  Future<void> close() {
    unawaited(_sub?.cancel());
    return super.close();
  }
}
