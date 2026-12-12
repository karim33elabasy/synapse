import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';

/// The words of Save's `disabledReason` for the first missing thing of an expense (FR-027).
String expenseProblemText(ExpenseProblem p) {
  switch (p) {
    case ExpenseProblem.noCategory:
      return ExpenseStrings.quickProblemCategory.tr();
    case ExpenseProblem.noAmount:
      return ExpenseStrings.quickProblemAmount.tr();
    case ExpenseProblem.noAccount:
      return ExpenseStrings.quickProblemAccount.tr();
    case ExpenseProblem.noOpenDay:
      return ExpenseStrings.quickNoDay.tr();
    case ExpenseProblem.tooLongPaidTo:
      return ExpenseStrings.quickProblemPaidTo.counted(ExpenseRules.maxPaidTo);
    case ExpenseProblem.tooLongNote:
      return ExpenseStrings.quickProblemNote.counted(ExpenseRules.maxNote);
    case ExpenseProblem.tooLongReference:
      return ExpenseStrings.quickProblemReference.counted(ExpenseRules.maxReference);
    case ExpenseProblem.tooLongTaxNo:
      return ExpenseStrings.quickProblemTaxNo.counted(ExpenseRules.maxTaxNo);
    case ExpenseProblem.badDate:
      return ExpenseStrings.quickProblemDate.tr();
    case ExpenseProblem.badVat:
      return ExpenseStrings.quickProblemVat.tr();
  }
}
