import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';

/// Expenses by category as a bar list: amount, share of this month's expenses and last month's
/// amount beside it. Each row opens the list filtered by that category (FR-022, FR-024).
class MonthCategoryBars extends StatelessWidget {
  const MonthCategoryBars({
    required this.summary,
    required this.categoryIds,
    required this.categoryOf,
    required this.currency,
    required this.onOpen,
    super.key,
  });

  final MonthSummary summary;

  /// The categories to show, in order.
  final List<String> categoryIds;
  final ExpenseCategory? Function(String id) categoryOf;
  final CurrencyCode currency;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final int total = summary.expensesMinor;
    return AppSection(
      title: ExpenseStrings.monthByCategory.tr(),
      help: ExpenseStrings.monthByCategoryHelp.tr(),
      child: categoryIds.isEmpty
          ? Padding(
              padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s12),
              child: Text(
                ExpenseStrings.monthNoExpenses.tr(),
                key: const ValueKey<String>('month_no_expenses'),
                style: context.type.body.copyWith(color: context.colors.textMuted),
              ),
            )
          : Column(
              children: <Widget>[
                for (final String id in categoryIds)
                  _Bar(
                    key: ValueKey<String>('month_cat_$id'),
                    name: categoryOf(id)?.name(lang) ?? ExpenseStrings.monthUnknownCategory.tr(),
                    minor: summary.byCategory[id] ?? 0,
                    lastMinor: summary.previous?.byCategory[id] ?? 0,
                    totalMinor: total,
                    currency: currency,
                    onPressed: () => onOpen(id),
                  ),
              ],
            ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.name,
    required this.minor,
    required this.lastMinor,
    required this.totalMinor,
    required this.currency,
    required this.onPressed,
    super.key,
  });

  final String name;
  final int minor;
  final int lastMinor;
  final int totalMinor;
  final CurrencyCode currency;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    // A share of a positive total; a category reversed to below zero shows an empty bar.
    final double share = totalMinor > 0 && minor > 0 ? (minor / totalMinor).clamp(0.0, 1.0) : 0.0;
    final String pct = '${(share * 100).round()}%';
    return AppPressable(
      onPressed: onPressed,
      semanticLabel: name,
      builder: (BuildContext context, PressState s) => AnimatedContainer(
        duration: AppMotion.of(context, AppMotion.instant),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s8,
          vertical: AppSizes.s12,
        ),
        decoration: BoxDecoration(
          color: s.hovered ? c.surfaceSunken : AppColors.transparent,
          borderRadius: BorderRadius.circular(AppSizes.rMd),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            Row(
              spacing: AppSizes.s12,
              children: <Widget>[
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyStrong.copyWith(color: c.textPrimary),
                  ),
                ),
                AppMoney(
                  Money(minor, currency),
                  style: t
                      .numeric(t.bodyStrong)
                      .copyWith(color: minor < 0 ? c.danger : c.textPrimary),
                ),
                SizedBox(
                  width: 48,
                  child: Text(
                    pct,
                    textAlign: TextAlign.end,
                    textDirection: ui.TextDirection.ltr,
                    style: t.numeric(t.label).copyWith(color: c.textSecondary),
                  ),
                ),
                Icon(AppIcons.chevronEnd(context), size: 16, color: c.textMuted),
              ],
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSizes.rSm),
              child: Container(
                height: AppSizes.s8,
                color: c.surfaceSunken,
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: share,
                  heightFactor: 1,
                  child: ColoredBox(color: c.primary),
                ),
              ),
            ),
            Row(
              spacing: AppSizes.s4,
              children: <Widget>[
                Text(ExpenseStrings.monthLast.tr(), style: t.caption.copyWith(color: c.textMuted)),
                AppMoney(
                  Money(lastMinor, currency),
                  style: t.numeric(t.caption).copyWith(color: c.textMuted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
