import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/expenses/data/local_expenses_datasource.dart';
import 'package:synapse/features/expenses/domain/account_expense_total.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expense_filter.dart';
import 'package:synapse/features/expenses/domain/expenses_repo.dart';
import 'package:synapse/features/expenses/domain/rules/month_summary.dart';
import 'package:uuid/uuid.dart';

class ExpensesRepoImpl with RepoExecutor implements ExpensesRepo {
  const ExpensesRepoImpl({required this.local, required this.clock});

  final LocalExpensesDatasource local;
  final ClockService clock;

  static const Uuid _uuid = Uuid();

  @override
  Stream<Either<Failure, List<ExpenseCategory>>> watchCategories() =>
      executeStream(local.watchCategories);

  @override
  Future<Either<Failure, Unit>> saveCategory(ExpenseCategory category) => execute<Unit>(() async {
    await local.saveCategory(category);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> reorderCategories(List<String> ids) => execute<Unit>(() async {
    await local.reorderCategories(ids);
    return unit;
  });

  @override
  Stream<Either<Failure, List<ExpenseAccount>>> watchAccounts() =>
      executeStream(local.watchAccounts);

  @override
  Stream<Either<Failure, ({String dayId, String accountId})?>> watchOpenDay() =>
      executeStream(local.watchOpenDay);

  @override
  Stream<Either<Failure, List<Expense>>> watchExpenses(ExpenseFilter filter) =>
      executeStream(() => local.watchExpenses(filter));

  String _today() => ExpenseFilter.day(clock.now().toLocal());

  @override
  Future<Either<Failure, String>> record(RecordExpenseParams p) => execute<String>(() async {
    final ExpenseDraft d = p.draft;
    return local.insertExpense(
      id: p.id,
      branchId: p.branchId,
      categoryId: d.categoryId!,
      amountMinor: d.amountMinor,
      currency: await local.currency(),
      accountId: d.accountId!,
      // A drawer expense always belongs to the open day, whatever date it is marked with.
      cashDayId: p.accountIsDrawer ? p.cashDayId : null,
      spentAt: d.spentAt == null ? _today() : ExpenseFilter.day(d.spentAt!),
      paidTo: d.paidTo,
      note: d.note,
      reference: d.reference,
      doctorId: d.doctorId,
      vatMinor: d.vatMinor,
      supplierTaxNo: d.supplierTaxNo,
      templateId: d.templateId,
      approvalId: p.approvalId,
      photoPath: p.photoPath,
      photoLocalPath: p.photoLocalPath,
      invoiceLineId: d.invoiceLineId,
      vendorId: d.vendorId,
      paysVendor: d.paysVendor,
    );
  });

  @override
  Future<Either<Failure, String>> reverse(ReverseExpenseParams p) => execute<String>(() async {
    final Expense e = p.expense;
    return local.insertExpense(
      id: _uuid.v4(),
      branchId: e.branchId,
      categoryId: e.categoryId,
      amountMinor: -e.amountMinor,
      currency: await local.currency(),
      accountId: e.accountId,
      cashDayId: e.cashDayId == null ? null : p.cashDayId,
      spentAt: _today(),
      paidTo: e.paidTo,
      doctorId: e.doctorId,
      vatMinor: e.vatMinor,
      reversesExpenseId: e.id,
      reason: p.reason,
    );
  });

  @override
  Future<Either<Failure, List<String>>> recentPayees() => execute<List<String>>(local.recentPayees);

  @override
  Future<Either<Failure, Map<String, int>>> myCategoryUse() =>
      execute<Map<String, int>>(local.myCategoryUse);

  @override
  Stream<Either<Failure, List<ExpenseTemplate>>> watchTemplates() =>
      executeStream(local.watchTemplates);

  @override
  Stream<Either<Failure, Set<String>>> watchRecordedTemplates(String monthPrefix) =>
      executeStream(() => local.watchRecordedTemplates(monthPrefix));

  @override
  Future<Either<Failure, Unit>> saveTemplate(ExpenseTemplate template) => execute<Unit>(() async {
    await local.saveTemplate(template);
    return unit;
  });

  @override
  Stream<Either<Failure, List<MonthMoneyRow>>> watchMonthRows(String fromDay, String toDay) =>
      executeStream(() => local.watchMonthRows(fromDay, toDay));

  @override
  Stream<Either<Failure, bool>> watchRecordVat() => executeStream(local.watchRecordVat);

  @override
  Stream<Either<Failure, List<AccountExpenseTotal>>> watchAccountTotals(String day) =>
      executeStream(() => local.watchAccountTotals(day));
}
