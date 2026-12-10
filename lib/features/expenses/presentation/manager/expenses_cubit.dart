import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expense_filter.dart';
import 'package:synapse/features/expenses/domain/expenses_repo.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';

/// The date ranges the list offers; [custom] is a range picked by hand.
enum ExpensePeriod { today, week, month, custom }

class ExpensesState extends Equatable {
  const ExpensesState({
    required this.filter,
    this.period = ExpensePeriod.today,
    this.expenses = const <Expense>[],
    this.categories = const <ExpenseCategory>[],
    this.accounts = const <ExpenseAccount>[],
    this.branches = const <DoctorBranchEntity>[],
    this.people = const <String, String>{},
    this.openDayId,
    this.selectedId,
    this.loaded = false,
    this.busy = false,
    this.failure,
  });

  final ExpenseFilter filter;
  final ExpensePeriod period;

  /// Newest first, as the filter finds them.
  final List<Expense> expenses;
  final List<ExpenseCategory> categories;
  final List<ExpenseAccount> accounts;
  final List<DoctorBranchEntity> branches;

  /// Everyone seen recording an expense (member id → name), for the "Recorded by" filter.
  final Map<String, String> people;

  /// This PC's open cash day; null when it is closed.
  final String? openDayId;
  final String? selectedId;
  final bool loaded;
  final bool busy;
  final Failure? failure;

  /// The total of what is listed; reversals are negative, so they take their original off.
  int get totalMinor => expenses.fold<int>(0, (int a, Expense e) => a + e.amountMinor);

  Expense? byId(String? id) {
    for (final Expense e in expenses) {
      if (e.id == id) {
        return e;
      }
    }
    return null;
  }

  Expense? get selected => byId(selectedId);

  ExpenseCategory? category(String id) {
    for (final ExpenseCategory c in categories) {
      if (c.id == id) {
        return c;
      }
    }
    return null;
  }

  ExpenseAccount? account(String id) {
    for (final ExpenseAccount a in accounts) {
      if (a.id == id) {
        return a;
      }
    }
    return null;
  }

  String branchName(String id) {
    for (final DoctorBranchEntity b in branches) {
      if (b.id == id) {
        return b.name;
      }
    }
    return '';
  }

  ExpensesState copyWith({
    ExpenseFilter? filter,
    ExpensePeriod? period,
    List<Expense>? expenses,
    List<ExpenseCategory>? categories,
    List<ExpenseAccount>? accounts,
    List<DoctorBranchEntity>? branches,
    Map<String, String>? people,
    String? openDayId,
    bool clearOpenDay = false,
    String? selectedId,
    bool clearSelected = false,
    bool? loaded,
    bool? busy,
    Failure? failure,
    bool clearFailure = false,
  }) => ExpensesState(
    filter: filter ?? this.filter,
    period: period ?? this.period,
    expenses: expenses ?? this.expenses,
    categories: categories ?? this.categories,
    accounts: accounts ?? this.accounts,
    branches: branches ?? this.branches,
    people: people ?? this.people,
    openDayId: clearOpenDay ? null : (openDayId ?? this.openDayId),
    selectedId: clearSelected ? null : (selectedId ?? this.selectedId),
    loaded: loaded ?? this.loaded,
    busy: busy ?? this.busy,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props => <Object?>[
    filter,
    period,
    expenses,
    categories,
    accounts,
    branches,
    people,
    openDayId,
    selectedId,
    loaded,
    busy,
    failure,
  ];
}

/// The expenses list (specs/014 FR-025): live rows for a filter, the details of one, and reversal.
class ExpensesCubit extends Cubit<ExpensesState> {
  ExpensesCubit({
    required this.member,
    required this.today,
    required this.weekStart,
    required this.watchExpenses,
    required this.watchCategories,
    required this.watchAccounts,
    required this.watchOpenDay,
    required this.watchBranches,
    required this.reverseUsecase,
    ExpenseFilter? initial,
    ExpensePeriod initialPeriod = ExpensePeriod.today,
  }) : super(
         ExpensesState(
           filter:
               initial ??
               ExpenseFilter(
                 fromDay: ExpenseFilter.day(today()),
                 toDay: ExpenseFilter.day(today()),
               ),
           period: initial == null ? ExpensePeriod.today : initialPeriod,
         ),
       );

  final CurrentMember? member;

  /// The clinic's calendar date now.
  final DateTime Function() today;

  /// The clinic's first day of the week (ISO: 1 Monday … 7 Sunday).
  final int weekStart;
  final WatchExpensesUsecase watchExpenses;
  final WatchExpenseCategoriesUsecase watchCategories;
  final WatchExpenseAccountsUsecase watchAccounts;
  final WatchOpenExpenseDayUsecase watchOpenDay;
  final WatchBranchesUsecase watchBranches;
  final ReverseExpenseUsecase reverseUsecase;
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];
  StreamSubscription<Either<Failure, List<Expense>>>? _list;

  void _emit(ExpensesState s) {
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
        watchAccounts(params: const NoParams()).listen((Either<Failure, List<ExpenseAccount>> r) {
          r.fold((_) {}, (List<ExpenseAccount> a) => _emit(state.copyWith(accounts: a)));
        }),
      )
      ..add(
        watchOpenDay(params: const NoParams())
            .listen((Either<Failure, ({String dayId, String accountId})?> r) {
              r.fold((_) {}, (({String dayId, String accountId})? d) {
                _emit(state.copyWith(openDayId: d?.dayId, clearOpenDay: d == null));
              });
            }),
      )
      ..add(
        watchBranches(params: const NoParams())
            .listen((Either<Failure, List<DoctorBranchEntity>> r) {
              r.fold((_) {}, (List<DoctorBranchEntity> b) => _emit(state.copyWith(branches: b)));
            }),
      );
    _watch();
  }

  void _watch() {
    unawaited(_list?.cancel());
    _list = watchExpenses(params: state.filter).listen((Either<Failure, List<Expense>> r) {
      r.fold((Failure f) => _emit(state.copyWith(failure: f, loaded: true)), (List<Expense> list) {
        final Map<String, String> people = <String, String>{...state.people};
        for (final Expense e in list) {
          if (e.recordedByName.isNotEmpty) {
            people[e.recordedBy] = memberNameLabel(e.recordedByName);
          }
        }
        _emit(state.copyWith(expenses: list, people: people, loaded: true, clearFailure: true));
      });
    });
  }

  void retry() => _watch();

  void _setFilter(ExpenseFilter f, {ExpensePeriod? period}) {
    _emit(state.copyWith(filter: f, period: period));
    _watch();
  }

  /// Today, this week (from the clinic's first day) or this month, up to today.
  void setPeriod(ExpensePeriod p) {
    final DateTime t = today();
    final DateTime from = switch (p) {
      ExpensePeriod.today || ExpensePeriod.custom => t,
      ExpensePeriod.week => t.subtract(Duration(days: (t.weekday - weekStart + 7) % 7)),
      ExpensePeriod.month => DateTime(t.year, t.month),
    };
    _setFilter(
      state.filter.copyWith(fromDay: ExpenseFilter.day(from), toDay: ExpenseFilter.day(t)),
      period: p,
    );
  }

  /// A range picked by hand (the days are swapped when given backwards).
  void setRange(DateTime from, DateTime to) {
    final bool backwards = to.isBefore(from);
    _setFilter(
      state.filter.copyWith(
        fromDay: ExpenseFilter.day(backwards ? to : from),
        toDay: ExpenseFilter.day(backwards ? from : to),
      ),
      period: ExpensePeriod.custom,
    );
  }

  void setBranch(String? id) =>
      _setFilter(state.filter.copyWith(branchId: id, clearBranch: id == null));

  void setCategory(String? id) =>
      _setFilter(state.filter.copyWith(categoryId: id, clearCategory: id == null));

  void setAccount(String? id) =>
      _setFilter(state.filter.copyWith(accountId: id, clearAccount: id == null));

  void setRecordedBy(String? id) =>
      _setFilter(state.filter.copyWith(recordedBy: id, clearRecordedBy: id == null));

  void select(String? id) => _emit(state.copyWith(selectedId: id, clearSelected: id == null));

  /// May [member] reverse [e] now (FR-012).
  bool canReverse(Expense e) => ExpenseRules.canReverse(
    member,
    e,
    today: ExpenseFilter.day(today()),
    dayOpen: state.openDayId != null,
  );

  /// The original was paid from a drawer, so its reversal goes back into this PC's open day.
  bool fromDrawer(Expense e) => state.account(e.accountId)?.isDrawer ?? e.cashDayId != null;

  /// Reverses [e] with [reason]. Returns the failure, or null when it worked.
  Future<Failure?> reverse(Expense e, String reason) async {
    final bool drawer = fromDrawer(e);
    if (drawer && state.openDayId == null) {
      return const ValidationFailure(field: 'account', messageKey: ExpenseStrings.errNoOpenDay);
    }
    _emit(state.copyWith(busy: true));
    final Either<Failure, String> r = await reverseUsecase(
      params: ReverseExpenseParams(
        expense: e,
        reason: reason,
        cashDayId: drawer ? state.openDayId : null,
      ),
    );
    _emit(state.copyWith(busy: false));
    return r.fold((Failure f) => f, (_) => null);
  }

  @override
  Future<void> close() {
    unawaited(_list?.cancel());
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
