import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/features/settings/presentation/widgets/clinic_rules_sections.dart';

/// The money reason lists, one editor each: discount, void, refund, reversing an expense and
/// adjusting a doctor's balance.
class MoneyReasonLists extends StatelessWidget {
  const MoneyReasonLists({required this.rules, required this.onSave, super.key});

  final ClinicRules rules;

  /// Saves one list (`discount`, `void`, `refund`, `expense_reverse` or `doctor_adjust`).
  final Future<void> Function(String list, List<Reason> reasons) onSave;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        // The money reason lists: discount, void, refund and expense reversal (specs/014 R9).
        for (final (String list, String title, String help, String desc, List<Reason> items)
            in <(String, String, String, String, List<Reason>)>[
              (
                'discount',
                MoneySettingsStrings.reasonsDiscount,
                MoneySettingsStrings.infoReasonsDiscount,
                MoneySettingsStrings.descReasonsDiscount,
                rules.discountReasons,
              ),
              (
                'void',
                MoneySettingsStrings.reasonsVoid,
                MoneySettingsStrings.infoReasonsVoid,
                MoneySettingsStrings.descReasonsVoid,
                rules.voidReasons,
              ),
              (
                'refund',
                MoneySettingsStrings.reasonsRefund,
                MoneySettingsStrings.infoReasonsRefund,
                MoneySettingsStrings.descReasonsRefund,
                rules.refundReasons,
              ),
              (
                'expense_reverse',
                ExpenseStrings.reasonsTitle,
                ExpenseStrings.reasonsHelp,
                ExpenseStrings.reasonsDesc,
                rules.expenseReverseReasons,
              ),
              (
                'doctor_adjust',
                DoctorPayStrings.reasonsTitle,
                DoctorPayStrings.reasonsHelp,
                DoctorPayStrings.reasonsDesc,
                rules.doctorAdjustReasons,
              ),
            ])
          ReasonListEditor(
            key: ValueKey<String>('${list}_${items.map((Reason r) => r.toMap()).toList()}'),
            title: title.tr(),
            help: help.tr(),
            description: desc.tr(),
            list: list,
            initial: items,
            onSave: (List<Reason> l) => onSave(list, l),
          ),
      ],
    );
  }
}
