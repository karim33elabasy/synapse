import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expense_filter.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/expenses/domain/rules/month_summary.dart';

class MonthState extends Equatable {
  const MonthState({
    required this.month,
    this.branchId,
    this.rows = const <MonthMoneyRow>[],
    this.shares = const <MonthMoneyRow>[],
    this.categories = const <ExpenseCategory>[],
    this.branches = const <DoctorBranchEntity>[],
    this.recordVat = false,
    this.loaded = false,
    this.failure,
  });

  /// The first day of the month shown.
  final DateTime month;

  /// Null: the whole clinic.
  final String? branchId;

  /// This month's and last month's money rows (the summary is worked out from them, never stored).
  final List<MonthMoneyRow> rows;

  /// Doctors' shares of the same two months (specs/015 T056).
  final List<MonthMoneyRow> shares;
  final List<ExpenseCategory> categories;
  final List<DoctorBranchEntity> branches;
  final bool recordVat;
  final bool loaded;
  final Failure? failure;

  /// Income, expenses by category, net and VAT for [month], with last month beside it (FR-022, FR-024).
  MonthSummary get summary => MonthSummaryBuilder.build(
    month: month,
    rows: <MonthMoneyRow>[...rows, ...shares],
    branchId: branchId,
  );

  /// Categories with money this month or last, largest first this month.
  List<String> get categoryIds {
    final MonthSummary s = summary;
    final Set<String> ids = <String>{...s.byCategory.keys, ...?s.previous?.byCategory.keys};
    return ids.toList()..sort((String a, String b) {
      final int byNow = (s.byCategory[b] ?? 0).compareTo(s.byCategory[a] ?? 0);
      return byNow != 0
          ? byNow
          : (s.previous?.byCategory[b] ?? 0).compareTo(s.previous?.byCategory[a] ?? 0);
    });
  }

  ExpenseCategory? category(String id) {
    for (final ExpenseCategory c in categories) {
      if (c.id == id) {
        return c;
      }
    }
    return null;
  }

  MonthState copyWith({
    DateTime? month,
    String? branchId,
    bool clearBranch = false,
    List<MonthMoneyRow>? rows,
    List<MonthMoneyRow>? shares,
    List<ExpenseCategory>? categories,
    List<DoctorBranchEntity>? branches,
    bool? recordVat,
    bool? loaded,
    Failure? failure,
    bool clearFailure = false,
  }) => MonthState(
    month: month ?? this.month,
    branchId: clearBranch ? null : (branchId ?? this.branchId),
    rows: rows ?? this.rows,
    shares: shares ?? this.shares,
    categories: categories ?? this.categories,
    branches: branches ?? this.branches,
    recordVat: recordVat ?? this.recordVat,
    loaded: loaded ?? this.loaded,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props => <Object?>[
    month,
    branchId,
    rows,
    shares,
    categories,
    branches,
    recordVat,
    loaded,
    failure,
  ];
}

/// The month page (specs/014 US5): live figures from the synced rows on this PC.
class MonthCubit extends Cubit<MonthState> {
  MonthCubit({
    required DateTime today,
    required this.watchMonthRows,
    required this.watchCategories,
    required this.watchRecordVat,
    required this.watchBranches,
    this.watchShares,
  }) : thisMonth = DateTime(today.year, today.month),
       super(MonthState(month: DateTime(today.year, today.month)));

  /// The clinic's current month: the page does not go past it.
  final DateTime thisMonth;

  final WatchMonthRowsUsecase watchMonthRows;
  final WatchExpenseCategoriesUsecase watchCategories;
  final WatchRecordVatUsecase watchRecordVat;
  final WatchBranchesUsecase watchBranches;

  /// Doctors' shares (specs/015); null leaves them at zero.
  final WatchDoctorSharesUsecase? watchShares;
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];
  StreamSubscription<Either<Failure, List<MonthMoneyRow>>>? _rows;
  StreamSubscription<Either<Failure, List<MonthShare>>>? _shares;

  void _emit(MonthState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  void start() {
    _subs
      ..add(
        watchCategories(params: const NoParams())
            .listen((Either<Failure, List<ExpenseCategory>> r) {
              r.fold((_) {}, (List<ExpenseCategory> c) => _emit(state.copyWith(categories: c)));
            }),
      )
      ..add(
        watchRecordVat(params: const NoParams()).listen((Either<Failure, bool> r) {
          r.fold((_) {}, (bool v) => _emit(state.copyWith(recordVat: v)));
        }),
      )
      ..add(
        watchBranches(params: const NoParams())
            .listen((Either<Failure, List<DoctorBranchEntity>> r) {
              r.fold((_) {}, (List<DoctorBranchEntity> b) => _emit(state.copyWith(branches: b)));
            }),
      );
    _watchRows();
  }

  /// Rows from the first day of last month to the last day of the month shown.
  void _watchRows() {
    unawaited(_rows?.cancel());
    final DateTime m = state.month;
    final String from = ExpenseFilter.day(DateTime(m.year, m.month - 1));
    final String to = ExpenseFilter.day(DateTime(m.year, m.month + 1, 0));
    _rows = watchMonthRows(params: (fromDay: from, toDay: to))
        .listen((Either<Failure, List<MonthMoneyRow>> r) {
          r.fold(
            (Failure f) => _emit(state.copyWith(failure: f, loaded: true)),
            (List<MonthMoneyRow> rows) =>
                _emit(state.copyWith(rows: rows, loaded: true, clearFailure: true)),
          );
        });
    unawaited(_shares?.cancel());
    _shares = watchShares?.call(params: (fromDay: from, toDay: to)).listen((
      Either<Failure, List<MonthShare>> r,
    ) {
      r.fold(
        (_) {},
        (List<MonthShare> v) => _emit(
          state.copyWith(
            shares: <MonthMoneyRow>[
              for (final MonthShare s in v)
                MonthMoneyRow(
                  day: s.day,
                  branchId: s.branchId,
                  amountMinor: s.amountMinor,
                  doctorShare: true,
                ),
            ],
          ),
        ),
      );
    });
  }

  bool get atThisMonth => !state.month.isBefore(thisMonth);

  /// Moves [by] months (−1 back, +1 forward), never past this month.
  void shiftMonth(int by) {
    final DateTime m = state.month;
    if (by > 0 && atThisMonth) {
      return;
    }
    _emit(
      state.copyWith(
        month: DateTime(m.year, m.month + by),
        rows: const <MonthMoneyRow>[],
        shares: const <MonthMoneyRow>[],
        loaded: false,
      ),
    );
    _watchRows();
  }

  void retry() => _watchRows();

  void setBranch(String? branchId) =>
      _emit(state.copyWith(branchId: branchId, clearBranch: branchId == null));

  @override
  Future<void> close() {
    unawaited(_rows?.cancel());
    unawaited(_shares?.cancel());
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
