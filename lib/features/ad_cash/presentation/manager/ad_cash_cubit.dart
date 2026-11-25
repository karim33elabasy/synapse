import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/usecases/ad_cash_usecases.dart';

class AdCashState extends Equatable {
  const AdCashState({
    required this.filter,
    this.connection,
    this.report,
    this.loading = true,
    this.failure,
  });

  final AdReportFilter filter;

  /// Null until the clinic's ad rows have been read.
  final AdConnection? connection;
  final AdReport? report;

  /// The report of [filter] is being worked out (the last one stays on screen meanwhile).
  final bool loading;
  final Failure? failure;

  AdCashState copyWith({
    AdReportFilter? filter,
    AdConnection? connection,
    AdReport? Function()? report,
    bool? loading,
    Failure? Function()? failure,
  }) => AdCashState(
    filter: filter ?? this.filter,
    connection: connection ?? this.connection,
    report: report == null ? this.report : report(),
    loading: loading ?? this.loading,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[filter, connection, report, loading, failure];
}

/// Reports › From ad to cash (specs/018 T028): the period, who is counted, and the report worked out on this PC
/// (offline, FR-026). [today] is the clinic's day.
class AdCashCubit extends Cubit<AdCashState> {
  AdCashCubit({required this.today, required this.watchReport, required this.watchConnection})
    : super(AdCashState(filter: AdReportFilter.lastMonth(today)));

  final DateTime today;
  final WatchAdReportUsecase watchReport;
  final WatchAdConnectionUsecase watchConnection;

  StreamSubscription<Either<Failure, AdConnection>>? _conn;
  StreamSubscription<Either<Failure, AdReport>>? _report;

  void start() {
    _conn ??= watchConnection(params: const NoParams()).listen(
      (Either<Failure, AdConnection> r) => r.fold(
        (Failure f) => _emit(state.copyWith(failure: () => f, loading: false)),
        (AdConnection c) => _emit(state.copyWith(connection: c)),
      ),
    );
    _watch();
  }

  void _watch() {
    unawaited(_report?.cancel());
    if (!state.filter.isValid) {
      _emit(state.copyWith(loading: false));
      return;
    }
    _emit(state.copyWith(loading: true, failure: () => null));
    _report = watchReport(params: state.filter).listen(
      (Either<Failure, AdReport> r) => r.fold(
        (Failure f) => _emit(state.copyWith(loading: false, failure: () => f)),
        (AdReport x) => _emit(state.copyWith(loading: false, report: () => x, failure: () => null)),
      ),
    );
  }

  void setFilter(AdReportFilter f) {
    if (f == state.filter) {
      return;
    }
    _emit(state.copyWith(filter: f));
    _watch();
  }

  void setWithReturning(bool on) => setFilter(state.filter.copyWith(withReturning: on));

  void retry() => _watch();

  void _emit(AdCashState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  @override
  Future<void> close() async {
    await _conn?.cancel();
    await _report?.cancel();
    return super.close();
  }
}
