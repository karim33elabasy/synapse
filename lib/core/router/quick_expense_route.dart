import 'package:dartz/dartz.dart' show Either;
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/usecases/cash_usecases.dart';
import 'package:synapse/features/desk/presentation/widgets/day_panel.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/expenses/presentation/manager/quick_expense_cubit.dart';
import 'package:synapse/features/expenses/presentation/quick_expense_factory.dart';

/// Builds the quick expense sheet's factory for the frame (specs/014 US1). [canWrite] is false
/// under a read-only licence; [canOpenDay] is `cash.manage`.
QuickExpenseFactory buildQuickExpenseFactory({
  required CurrentMember? member,
  required bool canWrite,
  required bool canOpenDay,
}) {
  final UploadQueue? uploads = getIt.isRegistered<UploadQueue>() ? getIt<UploadQueue>() : null;
  return QuickExpenseFactory(
    canRecord: canWrite && ExpenseRules.canRecord(member),
    approvals: member != null && getIt.isRegistered<ApprovalAsker>()
        ? getIt<ApprovalAsker>()
        : null,
    uploads: uploads,
    openCashDay: canOpenDay ? openCashDay : null,
    loadCurrency: () async =>
        (await getIt<LoadClinicCurrencyUsecase>()(params: const NoParams())).getOrElse(() => 'EGP'),
    undo: (QuickExpenseSaved saved, String reason) =>
        undoQuickExpense(saved, reason, watchOpenDay: getIt(), reverse: getIt()),
    // Read when the sheet opens, not when the frame is built: the identity is set at sign-in and
    // the frame is built before it (and in screen tests that never sign in).
    createCubit: () => QuickExpenseCubit(
      member: member,
      branchId: getIt<CurrentIdentity>().branchId,
      orgId: getIt<CurrentIdentity>().orgId,
      clock: getIt(),
      watchCategories: getIt(),
      watchOpenDay: getIt(),
      record: getIt(),
      reverse: getIt(),
      recentPayees: getIt(),
      myCategoryUse: getIt(),
      uploads: uploads,
      saveCategoryUsecase: ExpenseRules.canManageCategories(member) && canWrite
          ? getIt<SaveExpenseCategoryUsecase>()
          : null,
      expectedCash: (String dayId) async {
        final Either<Failure, CashDayView?> r = await getIt<LoadCashDayUsecase>()(params: dayId);
        return r.fold((Failure _) => null, (CashDayView? v) => v?.expectedMinor);
      },
    ),
  );
}
