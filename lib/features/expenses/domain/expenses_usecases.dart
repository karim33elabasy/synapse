import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/expenses/domain/account_expense_total.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expense_filter.dart';
import 'package:synapse/features/expenses/domain/expenses_repo.dart';
import 'package:synapse/features/expenses/domain/rules/month_summary.dart';

class WatchExpenseCategoriesUsecase extends StreamUsecase<List<ExpenseCategory>, NoParams> {
  const WatchExpenseCategoriesUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Stream<Either<Failure, List<ExpenseCategory>>> call({required NoParams params}) =>
      repo.watchCategories();
}

/// Adds or changes a category (name 1–40 characters in at least one language).
class SaveExpenseCategoryUsecase extends MainUsecase<Unit, ExpenseCategory> {
  const SaveExpenseCategoryUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required ExpenseCategory params}) {
    final String ar = params.nameAr.trim();
    final String en = params.nameEn.trim();
    if ((ar.isEmpty && en.isEmpty) || ar.length > 40 || en.length > 40) {
      return Future<Either<Failure, Unit>>.value(
        const Left<Failure, Unit>(
          ValidationFailure(field: 'name', messageKey: 'expenses.err.category_name'),
        ),
      );
    }
    return repo.saveCategory(params);
  }
}

class ReorderExpenseCategoriesUsecase extends MainUsecase<Unit, List<String>> {
  const ReorderExpenseCategoriesUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required List<String> params}) =>
      repo.reorderCategories(params);
}

class WatchExpenseAccountsUsecase extends StreamUsecase<List<ExpenseAccount>, NoParams> {
  const WatchExpenseAccountsUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Stream<Either<Failure, List<ExpenseAccount>>> call({required NoParams params}) =>
      repo.watchAccounts();
}

/// This PC's open cash day and its drawer (null when closed).
class WatchOpenExpenseDayUsecase
    extends StreamUsecase<({String dayId, String accountId})?, NoParams> {
  const WatchOpenExpenseDayUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Stream<Either<Failure, ({String dayId, String accountId})?>> call({required NoParams params}) =>
      repo.watchOpenDay();
}

class WatchExpensesUsecase extends StreamUsecase<List<Expense>, ExpenseFilter> {
  const WatchExpensesUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Stream<Either<Failure, List<Expense>>> call({required ExpenseFilter params}) =>
      repo.watchExpenses(params);
}

/// Records one expense. The presentation checks `ExpenseRules.problem` first; this keeps the
/// essentials (amount > 0, a category, an account, a drawer needs its open day).
class RecordExpenseUsecase extends MainUsecase<String, RecordExpenseParams> {
  const RecordExpenseUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Future<Either<Failure, String>> call({required RecordExpenseParams params}) {
    final ExpenseDraft d = params.draft;
    if (d.categoryId == null || d.accountId == null || d.amountMinor <= 0) {
      return Future<Either<Failure, String>>.value(
        const Left<Failure, String>(
          ValidationFailure(field: 'expense', messageKey: 'expenses.err.incomplete'),
        ),
      );
    }
    if (params.accountIsDrawer && params.cashDayId == null) {
      return Future<Either<Failure, String>>.value(
        const Left<Failure, String>(
          ValidationFailure(field: 'account', messageKey: 'expenses.err.no_open_day'),
        ),
      );
    }
    return repo.record(params);
  }
}

/// Reverses one expense; a reason is required, a reversal is never reversed (FR-011, FR-012).
class ReverseExpenseUsecase extends MainUsecase<String, ReverseExpenseParams> {
  const ReverseExpenseUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Future<Either<Failure, String>> call({required ReverseExpenseParams params}) {
    final String reason = params.reason.trim();
    if (reason.isEmpty || reason.length > 200) {
      return Future<Either<Failure, String>>.value(
        const Left<Failure, String>(
          ValidationFailure(field: 'reason', messageKey: 'expenses.err.reason'),
        ),
      );
    }
    if (params.expense.isReversal || params.expense.isReversed) {
      return Future<Either<Failure, String>>.value(
        const Left<Failure, String>(
          ValidationFailure(field: 'expense', messageKey: 'expenses.err.already_reversed'),
        ),
      );
    }
    return repo.reverse(params);
  }
}

class RecentPayeesUsecase extends MainUsecase<List<String>, NoParams> {
  const RecentPayeesUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Future<Either<Failure, List<String>>> call({required NoParams params}) => repo.recentPayees();
}

class MyCategoryUseUsecase extends MainUsecase<Map<String, int>, NoParams> {
  const MyCategoryUseUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Future<Either<Failure, Map<String, int>>> call({required NoParams params}) =>
      repo.myCategoryUse();
}

class WatchExpenseTemplatesUsecase extends StreamUsecase<List<ExpenseTemplate>, NoParams> {
  const WatchExpenseTemplatesUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Stream<Either<Failure, List<ExpenseTemplate>>> call({required NoParams params}) =>
      repo.watchTemplates();
}

/// Template ids already recorded in a month (`yyyy-MM`).
class WatchRecordedTemplatesUsecase extends StreamUsecase<Set<String>, String> {
  const WatchRecordedTemplatesUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Stream<Either<Failure, Set<String>>> call({required String params}) =>
      repo.watchRecordedTemplates(params);
}

class SaveExpenseTemplateUsecase extends MainUsecase<Unit, ExpenseTemplate> {
  const SaveExpenseTemplateUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required ExpenseTemplate params}) {
    final bool ok =
        params.amountMinor > 0 &&
        params.dayOfMonth >= 0 &&
        params.dayOfMonth <= 28 &&
        (params.paidTo ?? '').trim().length <= 80 &&
        (params.note ?? '').trim().length <= 300;
    if (!ok) {
      return Future<Either<Failure, Unit>>.value(
        const Left<Failure, Unit>(
          ValidationFailure(field: 'template', messageKey: 'expenses.err.template'),
        ),
      );
    }
    return repo.saveTemplate(params);
  }
}

/// The month page's rows between two clinic days.
class WatchMonthRowsUsecase
    extends StreamUsecase<List<MonthMoneyRow>, ({String fromDay, String toDay})> {
  const WatchMonthRowsUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Stream<Either<Failure, List<MonthMoneyRow>>> call({
    required ({String fromDay, String toDay}) params,
  }) => repo.watchMonthRows(params.fromDay, params.toDay);
}

class WatchRecordVatUsecase extends StreamUsecase<bool, NoParams> {
  const WatchRecordVatUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Stream<Either<Failure, bool>> call({required NoParams params}) => repo.watchRecordVat();
}

/// Today's expenses per non-drawer account (`yyyy-MM-dd`), for the account totals (FR-015).
class WatchAccountExpensesUsecase extends StreamUsecase<List<AccountExpenseTotal>, String> {
  const WatchAccountExpensesUsecase({required this.repo});

  final ExpensesRepo repo;

  @override
  Stream<Either<Failure, List<AccountExpenseTotal>>> call({required String params}) =>
      repo.watchAccountTotals(params);
}
