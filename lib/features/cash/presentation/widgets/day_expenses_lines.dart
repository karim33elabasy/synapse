import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';

/// The "Expenses" line of the closing sheet: the day's total taken out of the drawer, then each
/// expense under it in small text. Shows nothing on a day without expenses.
class DayExpensesLines extends StatelessWidget {
  const DayExpensesLines({required this.view, required this.fmt, super.key});

  final CashDayView view;
  final String Function(int minor) fmt;

  @override
  Widget build(BuildContext context) {
    if (view.expensesMinor == 0 && view.expenses.isEmpty) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return Column(
      key: const ValueKey<String>('close_expenses'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s4,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                ExpenseStrings.closingTitle.tr(),
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
            ),
            Text(
              fmt(-view.expensesMinor),
              style: context.type.numeric(context.type.body).copyWith(color: c.textPrimary),
            ),
          ],
        ),
        for (final DayExpense e in view.expenses)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: AppSizes.s12),
            child: Row(
              spacing: AppSizes.s8,
              children: <Widget>[
                Expanded(
                  child: Text(
                    dayExpenseText(e, lang),
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
                ),
                Text(
                  fmt(-e.amountMinor),
                  style: context.type
                      .numeric(context.type.caption)
                      .copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
