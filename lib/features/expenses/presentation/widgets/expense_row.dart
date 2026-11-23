import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_marks.dart';

/// One expense in the list: category chip, who it was paid to, the account, who recorded it and
/// when, its marks, and the amount (negative for a reversal).
class ExpenseRow extends StatelessWidget {
  const ExpenseRow({
    required this.expense,
    required this.categoryName,
    required this.accountName,
    required this.currency,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  final Expense expense;
  final String categoryName;
  final String accountName;
  final CurrencyCode currency;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final Expense e = expense;
    final String lang = context.locale.languageCode;
    final DateTime? day = DateTime.tryParse(e.spentAt);
    final String when = <String>[
      if (day != null) intl.DateFormat.MMMd(lang).format(day),
      intl.DateFormat.jm(lang).format(e.createdAt.toLocal()),
    ].join(' · ');
    final String meta = <String>[
      if (accountName.isNotEmpty) accountName,
      if (e.recordedByName.isNotEmpty) memberNameLabel(e.recordedByName),
      when,
    ].join(' · ');
    final String paidTo = (e.paidTo ?? '').trim();
    return AppPressable(
      onPressed: onPressed,
      radius: 0,
      semanticLabel: paidTo.isEmpty ? categoryName : '$categoryName · $paidTo',
      builder: (BuildContext context, PressState s) => AnimatedContainer(
        duration: AppMotion.of(context, AppMotion.quick),
        constraints: const BoxConstraints(minHeight: AppSizes.rowDesktop),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s16,
          vertical: AppSizes.s8,
        ),
        color: selected ? c.primarySoft : (s.hovered ? c.surfaceSunken : AppColors.transparent),
        child: Row(
          spacing: AppSizes.s12,
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: AppStatusChip(label: categoryName, tone: AppTone.primary),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s2,
                children: <Widget>[
                  if (paidTo.isNotEmpty)
                    Text(
                      paidTo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodyStrong.copyWith(color: c.textPrimary),
                    ),
                  Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(color: c.textSecondary),
                  ),
                  if (ExpenseMarks.any(e))
                    Padding(
                      padding: const EdgeInsetsDirectional.only(top: AppSizes.s2),
                      child: ExpenseMarks(expense: e),
                    ),
                ],
              ),
            ),
            AppMoney(
              Money(e.amountMinor, currency),
              style: t
                  .numeric(t.bodyStrong)
                  .copyWith(color: e.amountMinor < 0 ? c.danger : c.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
