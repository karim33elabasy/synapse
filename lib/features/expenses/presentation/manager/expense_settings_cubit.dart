import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/expenses/domain/rules/template_due.dart';
import 'package:uuid/uuid.dart';

class ExpenseSettingsState extends Equatable {
  const ExpenseSettingsState({
    this.loaded = false,
    this.categories = const <ExpenseCategory>[],
    this.templates = const <ExpenseTemplate>[],
    this.accounts = const <ExpenseAccount>[],
    this.recorded = const <String>{},
    this.recordVat = false,
    this.rules = const ClinicRules(),
    this.busy = false,
    this.saved = 0,
    this.failure,
  });

  final bool loaded;
  final List<ExpenseCategory> categories;
  final List<ExpenseTemplate> templates;
  final List<ExpenseAccount> accounts;

  /// Template ids already recorded this month (for the next due date).
  final Set<String> recorded;
  final bool recordVat;
  final ClinicRules rules;
  final bool busy;

  /// Counts the saves, so the screen can say "Saved" each time.
  final int saved;
  final Failure? failure;

  Map<String, ExpenseCategory> get categoryById => <String, ExpenseCategory>{
    for (final ExpenseCategory c in categories) c.id: c,
  };

  ExpenseSettingsState copyWith({
    bool? loaded,
    List<ExpenseCategory>? categories,
    List<ExpenseTemplate>? templates,
    List<ExpenseAccount>? accounts,
    Set<String>? recorded,
    bool? recordVat,
    ClinicRules? rules,
    bool? busy,
    int? saved,
    Failure? Function()? failure,
  }) => ExpenseSettingsState(
    loaded: loaded ?? this.loaded,
    categories: categories ?? this.categories,
    templates: templates ?? this.templates,
    accounts: accounts ?? this.accounts,
    recorded: recorded ?? this.recorded,
    recordVat: recordVat ?? this.recordVat,
    rules: rules ?? this.rules,
    busy: busy ?? this.busy,
    saved: saved ?? this.saved,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[
    loaded,
    categories,
    templates,
    accounts,
    recorded,
    recordVat,
    rules,
    busy,
    saved,
    failure,
  ];
}

/// Settings › Expenses (specs/014 US2–US4): categories and templates are written on this PC and sync
/// (`merge_row`, `expenses.manage`); the options go through `set_clinic_rules` and need the internet.
class ExpenseSettingsCubit extends Cubit<ExpenseSettingsState> {
  ExpenseSettingsCubit({
    required this.member,
    required this.branchId,
    required this.now,
    required this.watchCategories,
    required this.saveCategoryUsecase,
    required this.reorderUsecase,
    required this.watchTemplates,
    required this.watchRecorded,
    required this.saveTemplateUsecase,
    required this.watchAccounts,
    required this.watchRecordVat,
    required this.watchRules,
    required this.saveRules,
  }) : super(const ExpenseSettingsState());

  final CurrentMember? member;
  final String branchId;
  final DateTime Function() now;
  final WatchExpenseCategoriesUsecase watchCategories;
  final SaveExpenseCategoryUsecase saveCategoryUsecase;
  final ReorderExpenseCategoriesUsecase reorderUsecase;
  final WatchExpenseTemplatesUsecase watchTemplates;
  final WatchRecordedTemplatesUsecase watchRecorded;
  final SaveExpenseTemplateUsecase saveTemplateUsecase;
  final WatchExpenseAccountsUsecase watchAccounts;
  final WatchRecordVatUsecase watchRecordVat;
  final WatchClinicRulesUsecase watchRules;
  final SaveClinicRulesUsecase saveRules;

  static const Uuid _uuid = Uuid();
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void start() {
    void on<T>(Stream<Either<Failure, T>> s, ExpenseSettingsState Function(T v) apply) {
      _subs.add(
        s.listen(
          (Either<Failure, T> e) => e.fold(
            (Failure f) => _emit(state.copyWith(failure: () => f)),
            (T v) => _emit(apply(v).copyWith(loaded: true)),
          ),
        ),
      );
    }

    on<List<ExpenseCategory>>(
      watchCategories(params: const NoParams()),
      (List<ExpenseCategory> v) => state.copyWith(categories: v),
    );
    on<List<ExpenseTemplate>>(
      watchTemplates(params: const NoParams()),
      (List<ExpenseTemplate> v) => state.copyWith(templates: v),
    );
    on<List<ExpenseAccount>>(
      watchAccounts(params: const NoParams()),
      (List<ExpenseAccount> v) => state.copyWith(accounts: v),
    );
    on<Set<String>>(
      watchRecorded(params: TemplateDue.monthKey(now())),
      (Set<String> v) => state.copyWith(recorded: v),
    );
    on<bool>(watchRecordVat(params: const NoParams()), (bool v) => state.copyWith(recordVat: v));
    on<ClinicRules>(
      watchRules(params: const NoParams()),
      (ClinicRules v) => state.copyWith(rules: v),
    );
  }

  void _emit(ExpenseSettingsState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  Future<bool> _run(Future<Either<Failure, dynamic>> Function() action) async {
    _emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, dynamic> r = await action();
    _emit(
      r.fold(
        (Failure f) => state.copyWith(busy: false, failure: () => f),
        (_) => state.copyWith(busy: false, saved: state.saved + 1),
      ),
    );
    return r.isRight();
  }

  /// Renames, turns on or off, or changes "reception may use" (saved at once, synced later).
  Future<bool> saveCategory(ExpenseCategory c) => _run(() => saveCategoryUsecase(params: c));

  /// A new category at the end of the list.
  Future<bool> addCategory({required String nameAr, required String nameEn}) {
    final int last = state.categories.fold<int>(
      0,
      (int m, ExpenseCategory c) => c.sort > m ? c.sort : m,
    );
    return saveCategory(
      ExpenseCategory(id: _uuid.v4(), nameAr: nameAr, nameEn: nameEn, sort: last + 1),
    );
  }

  /// Moves one row ([to] is the index after the move); the whole order is written in one go.
  Future<bool> move(int from, int to) {
    final List<ExpenseCategory> l = <ExpenseCategory>[...state.categories];
    final ExpenseCategory c = l.removeAt(from);
    l.insert(to.clamp(0, l.length), c);
    // Shown at once; the stream confirms it.
    _emit(
      state.copyWith(
        categories: <ExpenseCategory>[
          for (int i = 0; i < l.length; i++) l[i].copyWith(sort: i + 1),
        ],
      ),
    );
    return _run(() => reorderUsecase(params: <String>[for (final ExpenseCategory x in l) x.id]));
  }

  /// Adds (no id yet) or changes a template.
  Future<bool> saveTemplate(ExpenseTemplate t) => _run(() => saveTemplateUsecase(params: t));

  ExpenseTemplate newTemplate({required String categoryId, required String accountId}) =>
      ExpenseTemplate(
        id: _uuid.v4(),
        branchId: branchId,
        categoryId: categoryId,
        amountMinor: 0,
        accountId: accountId,
        dayOfMonth: 1,
      );

  Future<bool> setPaused(ExpenseTemplate t, {required bool paused}) =>
      saveTemplate(t.copyWith(isActive: !paused));

  /// "Record VAT on expenses" (online, `settings.clinic`).
  Future<bool> saveRecordVat(bool on) => _run(
    () => saveRules(
      params: SaveClinicRulesParams(
        patch: <String, dynamic>{
          'expenses': <String, dynamic>{'record_vat': on},
        },
        member: member,
      ),
    ),
  );

  /// The reasons to reverse an expense (list `expense_reverse`).
  Future<void> saveReasons(List<Reason> reasons) async {
    await _run(
      () => saveRules(
        params: SaveClinicRulesParams(
          patch: <String, dynamic>{
            'reasons': <String, dynamic>{
              'expense_reverse': <Map<String, dynamic>>[for (final Reason r in reasons) r.toMap()],
            },
          },
          member: member,
        ),
      ),
    );
  }

  @override
  Future<void> close() {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
