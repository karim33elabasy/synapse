import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';
import 'package:synapse/features/reports/domain/specs/daily_summary.dart';

class ReportsHomeState extends Equatable {
  const ReportsHomeState({
    required this.day,
    this.branchId,
    this.summary,
    this.failure,
    this.options = const ReportOptions(),
  });

  /// The summary's day, `yyyy-MM-dd`.
  final String day;
  final String? branchId;
  final DailySummaryData? summary;
  final Failure? failure;
  final ReportOptions options;

  ReportsHomeState copyWith({
    String? day,
    String? Function()? branchId,
    DailySummaryData? Function()? summary,
    Failure? Function()? failure,
    ReportOptions? options,
  }) => ReportsHomeState(
    day: day ?? this.day,
    branchId: branchId == null ? this.branchId : branchId(),
    summary: summary == null ? this.summary : summary(),
    failure: failure == null ? this.failure : failure(),
    options: options ?? this.options,
  );

  @override
  List<Object?> get props => <Object?>[day, branchId, summary, failure, options];
}

/// The Reports tab (T054): today's summary, live, for the whole clinic or one branch.
class ReportsHomeCubit extends Cubit<ReportsHomeState> {
  ReportsHomeCubit({
    required String day,
    required this.watchSummary,
    required this.loadOptions,
    String? branchId,
  }) : super(ReportsHomeState(day: day, branchId: branchId));

  final WatchDailySummaryUsecase watchSummary;
  final LoadReportOptionsUsecase loadOptions;

  StreamSubscription<Either<Failure, DailySummaryData>>? _sub;

  ReportFilter get filter => ReportFilter(
    period: ReportPeriod(preset: ReportPeriodPreset.today, fromDay: state.day, toDay: state.day),
    branchId: state.branchId,
  );

  Future<void> start() async {
    _listen();
    final Either<Failure, ReportOptions> o = await loadOptions(params: const NoParams());
    if (!isClosed) {
      o.fold((_) {}, (ReportOptions v) => emit(state.copyWith(options: v)));
    }
  }

  void _listen() {
    unawaited(_sub?.cancel());
    _sub = watchSummary(params: filter).listen((Either<Failure, DailySummaryData> r) {
      if (isClosed) {
        return;
      }
      r.fold(
        (Failure f) => emit(state.copyWith(failure: () => f)),
        (DailySummaryData d) => emit(state.copyWith(summary: () => d, failure: () => null)),
      );
    });
  }

  void setBranch(String? id) {
    if (id == state.branchId) {
      return;
    }
    emit(state.copyWith(branchId: () => id, summary: () => null));
    _listen();
  }

  void retry() => _listen();

  @override
  Future<void> close() {
    unawaited(_sub?.cancel());
    return super.close();
  }
}
