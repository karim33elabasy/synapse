import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';

/// "What was it for?": the reception's chips (most used first), the chosen one when it came from the
/// full list, and "Other…" which opens every active category.
class CategoryChips extends StatelessWidget {
  const CategoryChips({
    required this.desk,
    required this.all,
    required this.selectedId,
    required this.onPick,
    super.key,
  });

  final List<ExpenseCategory> desk;
  final List<ExpenseCategory> all;
  final String? selectedId;
  final ValueChanged<String> onPick;

  Future<void> _other(BuildContext context, String lang) async {
    final String? id = await showAppDialog<String>(
      context,
      builder: (BuildContext dialogContext) => AppDialog(
        title: ExpenseStrings.quickOtherTitle.tr(),
        body: Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final ExpenseCategory c in all)
              AppChip(
                key: ValueKey<String>('expense_cat_all_${c.id}'),
                label: c.name(lang),
                selected: c.id == selectedId,
                onPressed: () => Navigator.of(dialogContext).pop(c.id),
              ),
          ],
        ),
        actions: <Widget>[
          AppButton(
            label: BillingStrings.closeSheet.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ],
      ),
    );
    if (id != null) {
      onPick(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    ExpenseCategory? picked;
    for (final ExpenseCategory e in all) {
      if (e.id == selectedId && !desk.contains(e)) {
        picked = e;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Row(
          spacing: AppSizes.s4,
          children: <Widget>[
            Text(
              ExpenseStrings.quickWhatFor.tr(),
              style: context.type.label.copyWith(color: c.textPrimary),
            ),
            AppInfoTip(body: ExpenseStrings.quickWhatForHelp.tr()),
          ],
        ),
        Wrap(
          key: const ValueKey<String>('quick_expense_categories'),
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final ExpenseCategory e in <ExpenseCategory>[...desk, ?picked])
              AppChip(
                key: ValueKey<String>('expense_cat_${e.id}'),
                label: e.name(lang),
                selected: e.id == selectedId,
                onPressed: () => onPick(e.id),
              ),
            if (all.isNotEmpty)
              AppChip(
                key: const ValueKey<String>('expense_cat_other'),
                label: ExpenseStrings.quickOther.tr(),
                onPressed: () => _other(context, lang),
              ),
          ],
        ),
      ],
    );
  }
}
