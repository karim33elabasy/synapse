import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';

/// The words of a cash account: the owner's name in the screen's language, or the starting text.
String accountLabel(CashAccount a, String languageCode, {String drawerName = ''}) {
  final String? own = a.nameFor(languageCode);
  if (own != null) {
    return own;
  }
  switch (a.kind) {
    case CashAccountKind.drawer:
      return CashStrings.accountDrawer.tr(args: <String>[drawerName]);
    case CashAccountKind.safe:
      return CashStrings.accountSafe.tr();
    case CashAccountKind.bank:
      return CashStrings.accountBank.tr();
    case CashAccountKind.owner:
      return CashStrings.accountOwner.tr();
    case CashAccountKind.wallet:
      return CashStrings.accountWallet.tr();
  }
}

/// The words of a payment method on a closing: the owner's own name, or the starting method's text.
String methodNameFor(({String code, String nameAr, String nameEn}) m, String languageCode) {
  final String own = languageCode == 'ar' ? m.nameAr : m.nameEn;
  if (own.isNotEmpty) {
    return own;
  }
  switch (m.code) {
    case 'cash':
      return BillingStrings.methodCash.tr();
    case 'card':
      return BillingStrings.methodCard.tr();
    case 'instapay':
      return BillingStrings.methodInstapay.tr();
    case 'wallet':
      return BillingStrings.methodWallet.tr();
    default:
      return m.nameEn.isNotEmpty ? m.nameEn : m.nameAr;
  }
}

/// The words of a payment method kind, for totals that are grouped by kind.
String kindLabel(String kind) {
  switch (kind) {
    case 'cash':
      return BillingStrings.methodCash.tr();
    case 'card':
      return BillingStrings.methodCard.tr();
    case 'wallet':
      return BillingStrings.methodWallet.tr();
    case 'transfer':
      return CashStrings.kindTransfer.tr();
    default:
      return CashStrings.kindOther.tr();
  }
}

/// One expense on the closing, as a line: what for, to whom and who recorded it (specs/014 T013).
String dayExpenseText(DayExpense e, String languageCode) => <String>[
  e.category(languageCode),
  if ((e.paidTo ?? '').trim().isNotEmpty) e.paidTo!.trim(),
  if (e.recordedBy.isNotEmpty) memberNameLabel(e.recordedBy),
  if (e.isReversal) ExpenseStrings.closingReversal.tr(),
].join(' · ');
