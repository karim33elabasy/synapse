import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/strings/money_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';

/// Words shared by the expense screens (specs/014).
abstract class ExpenseLabels {
  /// An account's name: "This PC's drawer" for [thisDrawerId], the owner's name, or its kind.
  static String account(ExpenseAccount a, {String? thisDrawerId}) {
    if (a.id == thisDrawerId) {
      return ExpenseStrings.formThisDrawer.tr();
    }
    if (a.name.isNotEmpty) {
      return a.name;
    }
    return kind(a.kind);
  }

  static String kind(String kind) => switch (kind) {
    'drawer' => CashStrings.accountDrawer.tr(args: <String>['']).replaceAll(RegExp(r'[\s·]+$'), ''),
    'bank' => CashStrings.accountBank.tr(),
    'owner' => CashStrings.accountOwner.tr(),
    'wallet' => CashStrings.accountWallet.tr(),
    _ => CashStrings.accountSafe.tr(),
  };

  /// An amount with the currency, for sentences ("Rent is due: 20,000 EGP").
  static String money(int minor, CurrencyCode cur) {
    final String? key = MoneyStrings.symbolKey(cur.code);
    return '${MoneyFormat.amount(Money(minor, cur))} ${key == null ? cur.code : key.tr()}';
  }

  /// "Day 5" or "Last day".
  static String day(int dayOfMonth) => dayOfMonth == 0
      ? ExpenseStrings.templatesLastDay.tr()
      : ExpenseStrings.templatesDayN.tr(args: <String>['$dayOfMonth']);

  /// A template's name: its item, and who it is paid to.
  static String template(ExpenseTemplate t, Map<String, ExpenseCategory> categories, String lang) {
    final String item = categories[t.categoryId]?.name(lang) ?? '';
    final String to = (t.paidTo ?? '').trim();
    if (to.isEmpty) {
      return item;
    }
    return item.isEmpty ? to : '$item · $to';
  }
}
