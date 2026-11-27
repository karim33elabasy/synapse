import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/expenses/domain/account_expense_total.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expense_filter.dart';
import 'package:synapse/features/expenses/domain/rules/month_summary.dart';

/// One expense to record. The id is made before saving, so an approval can name it.
class RecordExpenseParams {
  const RecordExpenseParams({
    required this.id,
    required this.draft,
    required this.branchId,
    required this.accountIsDrawer,
    this.cashDayId,
    this.approvalId,
    this.photoPath,
    this.photoLocalPath,
  });

  final String id;
  final ExpenseDraft draft;
  final String branchId;
  final bool accountIsDrawer;

  /// This PC's open day, for a drawer expense.
  final String? cashDayId;
  final String? approvalId;

  /// `<org>/expenses/<id>.jpg` when a photo goes with it (uploaded later).
  final String? photoPath;

  /// The photo's copy on this PC: queued for upload in the same transaction as the expense.
  final String? photoLocalPath;
}

/// Reverses one expense with a reason (a negative row on today's date).
class ReverseExpenseParams {
  const ReverseExpenseParams({required this.expense, required this.reason, this.cashDayId});

  final Expense expense;
  final String reason;

  /// Today's open day on this PC, when the expense was a drawer expense.
  final String? cashDayId;
}

abstract class ExpensesRepo {
  Stream<Either<Failure, List<ExpenseCategory>>> watchCategories();

  Future<Either<Failure, Unit>> saveCategory(ExpenseCategory category);

  Future<Either<Failure, Unit>> reorderCategories(List<String> ids);

  Stream<Either<Failure, List<ExpenseAccount>>> watchAccounts();

  Stream<Either<Failure, ({String dayId, String accountId})?>> watchOpenDay();

  Stream<Either<Failure, List<Expense>>> watchExpenses(ExpenseFilter filter);

  Future<Either<Failure, String>> record(RecordExpenseParams params);

  Future<Either<Failure, String>> reverse(ReverseExpenseParams params);

  Future<Either<Failure, List<String>>> recentPayees();

  Future<Either<Failure, Map<String, int>>> myCategoryUse();

  Stream<Either<Failure, List<ExpenseTemplate>>> watchTemplates();

  Stream<Either<Failure, Set<String>>> watchRecordedTemplates(String monthPrefix);

  Future<Either<Failure, Unit>> saveTemplate(ExpenseTemplate template);

  Stream<Either<Failure, List<MonthMoneyRow>>> watchMonthRows(String fromDay, String toDay);

  Stream<Either<Failure, bool>> watchRecordVat();

  Stream<Either<Failure, List<AccountExpenseTotal>>> watchAccountTotals(String day);
}
