import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';

/// The marks of one expense: Reversed, Reversal, Photo waiting and To review (FR-025). Each has a
/// word, never colour alone. Nothing when there is no mark.
class ExpenseMarks extends StatelessWidget {
  const ExpenseMarks({required this.expense, super.key});

  final Expense expense;

  static bool any(Expense e) =>
      e.isReversed || e.isReversal || e.photoState == PhotoState.waiting || e.toReview;

  @override
  Widget build(BuildContext context) {
    final Expense e = expense;
    if (!any(e)) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: AppSizes.s4,
      runSpacing: AppSizes.s4,
      children: <Widget>[
        if (e.isReversed)
          AppStatusChip(
            key: ValueKey<String>('mark_reversed_${e.id}'),
            label: ExpenseStrings.markReversed.tr(),
            icon: AppIcons.undo,
          ),
        if (e.isReversal)
          AppStatusChip(
            key: ValueKey<String>('mark_reversal_${e.id}'),
            label: ExpenseStrings.markReversal.tr(),
            tone: AppTone.danger,
            icon: AppIcons.undo,
          ),
        if (e.photoState == PhotoState.waiting)
          AppStatusChip(
            key: ValueKey<String>('mark_photo_${e.id}'),
            label: ExpenseStrings.markPhotoWaiting.tr(),
            tone: AppTone.info,
            icon: AppIcons.syncWaiting,
          ),
        if (e.toReview)
          AppStatusChip(
            key: ValueKey<String>('mark_review_${e.id}'),
            label: ExpenseStrings.markToReview.tr(),
            tone: AppTone.warning,
            icon: AppIcons.warning,
          ),
      ],
    );
  }
}
