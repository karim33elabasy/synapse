import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expenses_repo.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';
import 'package:uuid/uuid.dart';

typedef OpenExpenseDay = ({String dayId, String accountId});

/// What the receptionist's quick sheet shows (specs/014 US1).
class QuickExpenseState extends Equatable {
  const QuickExpenseState({
    this.loaded = false,
    this.categories = const <ExpenseCategory>[],
    this.desk = const <ExpenseCategory>[],
    this.payees = const <String>[],
    this.day,
    this.draft = const ExpenseDraft(),
    this.busy = false,
    this.failureKey,
  });

  final bool loaded;

  /// Every active category ("Other…").
  final List<ExpenseCategory> categories;

  /// The chips: `desk` categories, the member's most used first, then the clinic's order.
  final List<ExpenseCategory> desk;
  final List<String> payees;

  /// This PC's open cash day and its drawer; null when the drawer is closed.
  final OpenExpenseDay? day;
  final ExpenseDraft draft;
  final bool busy;
  final String? failureKey;

  ExpenseCategory? get category {
    for (final ExpenseCategory c in categories) {
      if (c.id == draft.categoryId) {
        return c;
      }
    }
    return null;
  }

  QuickExpenseState copyWith({
    bool? loaded,
    List<ExpenseCategory>? categories,
    List<ExpenseCategory>? desk,
    List<String>? payees,
    OpenExpenseDay? day,
    bool clearDay = false,
    ExpenseDraft? draft,
    bool? busy,
    String? failureKey,
    bool clearFailure = false,
  }) => QuickExpenseState(
    loaded: loaded ?? this.loaded,
    categories: categories ?? this.categories,
    desk: desk ?? this.desk,
    payees: payees ?? this.payees,
    day: clearDay ? null : (day ?? this.day),
    draft: draft ?? this.draft,
    busy: busy ?? this.busy,
    failureKey: clearFailure ? null : (failureKey ?? this.failureKey),
  );

  @override
  List<Object?> get props => <Object?>[
    loaded,
    categories,
    desk,
    payees,
    day,
    draft,
    busy,
    failureKey,
  ];
}

/// One saved expense, for the toast and its Undo.
class QuickExpenseSaved {
  const QuickExpenseSaved({required this.expense, this.expectedMinor});

  final Expense expense;

  /// What the drawer should hold now, when it could be read.
  final int? expectedMinor;
}

/// The quick sheet's logic: categories, this PC's drawer, the draft, saving (with an approval when
/// above the role's limit), the bill photo and Undo.
class QuickExpenseCubit extends Cubit<QuickExpenseState> {
  QuickExpenseCubit({
    required this.member,
    required this.branchId,
    required this.orgId,
    required this.clock,
    required this.watchCategories,
    required this.watchOpenDay,
    required this.record,
    required this.reverse,
    required this.recentPayees,
    required this.myCategoryUse,
    this.expectedCash,
    this.uploads,
    this.saveCategoryUsecase,
  }) : super(const QuickExpenseState());

  /// Adds, renames or hides a quick choice from the sheet (`expenses.categories`); null hides «+».
  final SaveExpenseCategoryUsecase? saveCategoryUsecase;

  bool get canEditCategories => saveCategoryUsecase != null;

  /// A category with the same name (after [ExpenseRules.normalizeName]), or null.
  ExpenseCategory? sameName(String name) {
    final String n = ExpenseRules.normalizeName(name);
    for (final ExpenseCategory c in state.categories) {
      if (ExpenseRules.normalizeName(c.nameAr) == n || ExpenseRules.normalizeName(c.nameEn) == n) {
        return c;
      }
    }
    return null;
  }

  /// A new quick choice, picked at once. Its id comes from the name, so two PCs adding «قهوة»
  /// offline merge into one row.
  Future<bool> addCategory(String nameAr, String nameEn) async {
    final SaveExpenseCategoryUsecase? save = saveCategoryUsecase;
    final String key = ExpenseRules.normalizeName(nameAr.isEmpty ? nameEn : nameAr);
    if (save == null || key.isEmpty) {
      return false;
    }
    int sort = 0;
    for (final ExpenseCategory c in state.categories) {
      sort = c.sort > sort ? c.sort : sort;
    }
    final ExpenseCategory c = ExpenseCategory(
      id: DeterministicId.of(orgId, 'expense_category|$key'),
      nameAr: nameAr.trim(),
      nameEn: nameEn.trim(),
      sort: sort + 1,
      desk: true,
      isActive: true,
    );
    final bool ok = (await save(params: c)).isRight();
    if (ok) {
      pickCategory(c.id);
    }
    return ok;
  }

  /// Renames a quick choice, or takes it off the chips ([ExpenseCategory.desk] false; never deleted).
  Future<bool> saveCategory(ExpenseCategory c) async =>
      (await saveCategoryUsecase?.call(params: c))?.isRight() ?? false;

  final CurrentMember? member;
  final String branchId;
  final String orgId;
  final ClockService clock;
  final WatchExpenseCategoriesUsecase watchCategories;
  final WatchOpenExpenseDayUsecase watchOpenDay;
  final RecordExpenseUsecase record;
  final ReverseExpenseUsecase reverse;
  final RecentPayeesUsecase recentPayees;
  final MyCategoryUseUsecase myCategoryUse;

  /// The drawer's expected cash of a day, after the save (for the toast).
  final Future<int?> Function(String dayId)? expectedCash;

  /// Where a bill photo waits to go up; null leaves the photo out.
  final UploadQueue? uploads;

  static const Uuid _uuid = Uuid();

  /// Made before saving so an approval can name the row; kept until it is saved.
  String _expenseId = _uuid.v4();
  Map<String, int> _use = const <String, int>{};
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  String get expenseId => _expenseId;

  /// The most per expense without an approval, when the role has one.
  int? get limitMinor => member?.limits.maxExpenseMinor;

  bool get needsApproval => ExpenseRules.needsApproval(member, state.draft.amountMinor);

  /// The first thing that stops saving, or null.
  ExpenseProblem? get problem => ExpenseRules.problem(
    state.draft,
    today: clock.now().toLocal(),
    daysBack: ExpenseRules.daysBack(member),
    drawer: true,
    dayOpen: state.day != null,
  );

  void start() {
    _subs
      ..add(
        watchCategories(params: const NoParams())
            .listen((Either<Failure, List<ExpenseCategory>> r) {
              final List<ExpenseCategory> all = r
                  .getOrElse(() => const <ExpenseCategory>[])
                  .where((ExpenseCategory c) => c.isActive)
                  .toList();
              _emit(state.copyWith(loaded: true, categories: all, desk: _deskOrder(all)));
            }),
      )
      ..add(
        watchOpenDay(params: const NoParams()).listen((Either<Failure, OpenExpenseDay?> r) {
          final OpenExpenseDay? d = r.getOrElse(() => null);
          _emit(
            state.copyWith(
              day: d,
              clearDay: d == null,
              draft: d == null ? state.draft : state.draft.copyWith(accountId: d.accountId),
            ),
          );
        }),
      );
    unawaited(_loadHistory());
  }

  Future<void> _loadHistory() async {
    final Either<Failure, Map<String, int>> use = await myCategoryUse(params: const NoParams());
    final Either<Failure, List<String>> payees = await recentPayees(params: const NoParams());
    _use = use.getOrElse(() => const <String, int>{});
    _emit(
      state.copyWith(
        payees: payees.getOrElse(() => const <String>[]),
        desk: _deskOrder(state.categories),
      ),
    );
  }

  List<ExpenseCategory> _deskOrder(List<ExpenseCategory> all) {
    final List<ExpenseCategory> desk = all.where((ExpenseCategory c) => c.desk).toList()
      ..sort((ExpenseCategory a, ExpenseCategory b) {
        final int byUse = (_use[b.id] ?? 0).compareTo(_use[a.id] ?? 0);
        return byUse != 0 ? byUse : a.sort.compareTo(b.sort);
      });
    return desk;
  }

  void _emit(QuickExpenseState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  void pickCategory(String id) =>
      _emit(state.copyWith(draft: state.draft.copyWith(categoryId: id), clearFailure: true));

  void setAmount(int minor) =>
      _emit(state.copyWith(draft: state.draft.copyWith(amountMinor: minor), clearFailure: true));

  void setPaidTo(String v) => _emit(state.copyWith(draft: state.draft.copyWith(paidTo: v)));

  void setNote(String v) => _emit(state.copyWith(draft: state.draft.copyWith(note: v)));

  /// A shrunk photo kept on this PC, or null to drop it.
  void setPhoto(String? localPath) {
    final String? old = state.draft.photoLocalPath;
    if (old != null && old != localPath) {
      unawaited(uploads?.discard(old));
    }
    _emit(
      state.copyWith(
        draft: localPath == null
            ? state.draft.copyWith(clearPhoto: true)
            : state.draft.copyWith(photoLocalPath: localPath),
      ),
    );
  }

  /// Saves the draft from this PC's drawer. [approvalId] is the approved request when the amount is
  /// above the limit. Returns what was saved, or null (the reason is in `failureKey`).
  Future<QuickExpenseSaved?> save({String? approvalId}) async {
    final OpenExpenseDay? day = state.day;
    if (state.busy || problem != null || day == null) {
      return null;
    }
    if (needsApproval && approvalId == null) {
      return null;
    }
    _emit(state.copyWith(busy: true, clearFailure: true));
    final String id = _expenseId;
    final ExpenseDraft d = state.draft.copyWith(accountId: day.accountId);
    final String? local = uploads == null ? null : d.photoLocalPath;
    final String? photoPath = local == null
        ? null
        : UploadQueue.expensePhotoPath(orgId, id, localPath: local);
    final Either<Failure, String> r = await record(
      params: RecordExpenseParams(
        id: id,
        draft: d,
        branchId: branchId,
        accountIsDrawer: true,
        cashDayId: day.dayId,
        approvalId: approvalId,
        photoPath: photoPath,
        photoLocalPath: local,
      ),
    );
    final Failure? failure = r.fold((Failure f) => f, (_) => null);
    if (failure != null) {
      _emit(state.copyWith(busy: false, failureKey: failure.messageKey));
      return null;
    }
    if (local != null && photoPath != null) {
      uploads!.kick();
    }
    final DateTime now = clock.now();
    final Expense saved = Expense(
      id: id,
      branchId: branchId,
      categoryId: d.categoryId!,
      amountMinor: d.amountMinor,
      accountId: day.accountId,
      spentAt: '',
      recordedBy: member?.memberId ?? '',
      createdAt: now,
      cashDayId: day.dayId,
      paidTo: d.paidTo.trim().isEmpty ? null : d.paidTo.trim(),
      approvalId: approvalId,
      photoPath: photoPath,
    );
    _expenseId = _uuid.v4();
    final int? expected = await expectedCash?.call(day.dayId);
    _emit(state.copyWith(busy: false, draft: ExpenseDraft(accountId: day.accountId)));
    return QuickExpenseSaved(expense: saved, expectedMinor: expected);
  }

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    final String? left = state.draft.photoLocalPath;
    if (left != null) {
      unawaited(uploads?.discard(left));
    }
    return super.close();
  }
}

/// Undo of the toast: a reversal with [reason], only while the expense's day is still open on this
/// PC. False when it could not be done here (the day was closed meanwhile, or the write failed).
Future<bool> undoQuickExpense(
  QuickExpenseSaved saved,
  String reason, {
  required WatchOpenExpenseDayUsecase watchOpenDay,
  required ReverseExpenseUsecase reverse,
}) async {
  final OpenExpenseDay? day = (await watchOpenDay(
    params: const NoParams(),
  ).first).getOrElse(() => null);
  if (day == null || day.dayId != saved.expense.cashDayId) {
    return false;
  }
  final Either<Failure, String> r = await reverse(
    params: ReverseExpenseParams(expense: saved.expense, reason: reason, cashDayId: day.dayId),
  );
  return r.isRight();
}
