import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/money_glance/domain/money_glance.dart';
import 'package:synapse/features/money_glance/domain/money_glance_repo.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';

class GlanceState<T> extends Equatable {
  const GlanceState({
    required this.period,
    this.branchId,
    this.data,
    this.failure,
    this.options = const ReportOptions(),
  });

  final ReportPeriod period;
  final String? branchId;
  final T? data;
  final Failure? failure;
  final ReportOptions options;

  GlanceState<T> copyWith({
    ReportPeriod? period,
    String? Function()? branchId,
    T? Function()? data,
    Failure? Function()? failure,
    ReportOptions? options,
  }) => GlanceState<T>(
    period: period ?? this.period,
    branchId: branchId == null ? this.branchId : branchId(),
    data: data == null ? this.data : data(),
    failure: failure == null ? this.failure : failure(),
    options: options ?? this.options,
  );

  @override
  List<Object?> get props => <Object?>[period, branchId, data, failure, options];
}

/// A live view over a period and a branch: the owner's money view or the "Visits not invoiced" list.
class GlanceCubit<T> extends Cubit<GlanceState<T>> {
  GlanceCubit({
    required ReportPeriod period,
    required this.watch,
    required this.loadOptions,
    required this.today,
    this.weekStart = DateTime.saturday,
    String? branchId,
  }) : super(GlanceState<T>(period: period, branchId: branchId));

  final Stream<Either<Failure, T>> Function(GlanceRange range) watch;
  final LoadReportOptionsUsecase loadOptions;
  final DateTime Function() today;
  final int weekStart;
  StreamSubscription<Either<Failure, T>>? _sub;

  Future<void> start() async {
    _listen();
    final Either<Failure, ReportOptions> o = await loadOptions(params: const NoParams());
    if (!isClosed) {
      o.fold((_) {}, (ReportOptions v) => emit(state.copyWith(options: v)));
    }
  }

  void _listen() {
    unawaited(_sub?.cancel());
    _sub =
        watch(
          GlanceRange(
            fromDay: state.period.fromDay,
            toDay: state.period.toDay,
            branchId: state.branchId,
          ),
        ).listen((Either<Failure, T> r) {
          if (isClosed) {
            return;
          }
          r.fold(
            (Failure f) => emit(state.copyWith(failure: () => f)),
            (T d) => emit(state.copyWith(data: () => d, failure: () => null)),
          );
        });
  }

  void setPreset(ReportPeriodPreset p) =>
      setPeriod(ReportPeriod.of(p, today(), weekStart: weekStart));

  void setPeriod(ReportPeriod p) {
    if (p == state.period) {
      return;
    }
    emit(state.copyWith(period: p, data: () => null));
    _listen();
  }

  void setBranch(String? id) {
    if (id == state.branchId) {
      return;
    }
    emit(state.copyWith(branchId: () => id, data: () => null));
    _listen();
  }

  void retry() => _listen();

  @override
  Future<void> close() {
    unawaited(_sub?.cancel());
    return super.close();
  }
}

typedef MoneyGlanceCubit = GlanceCubit<MoneyGlance>;
typedef NotInvoicedCubit = GlanceCubit<List<NotInvoicedVisit>>;
