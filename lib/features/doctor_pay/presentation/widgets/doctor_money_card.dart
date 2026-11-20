import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/money_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';

/// One doctor on the Money tab: the plan in words, due today, the balance (red while the doctor
/// owes the clinic), the advance left, and Pay, Statement and Give advance.
class DoctorMoneyCard extends StatelessWidget {
  const DoctorMoneyCard({
    required this.row,
    required this.currency,
    required this.onStatement,
    this.onPay,
    this.onAdvance,
    super.key,
  });

  final MoneyRow row;
  final CurrencyCode currency;
  final VoidCallback onStatement;

  /// Null when the member may not pay doctors.
  final VoidCallback? onPay;

  /// Null when the member may not give (or ask for) an advance.
  final VoidCallback? onAdvance;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final int due = row.dueMinor;
    final int balance = row.balance?.balanceMinor ?? 0;
    final int advance = row.balance?.advanceLeftMinor ?? 0;
    Widget figure(String label, int minor, {Color? color, bool strong = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: context.type.caption.copyWith(color: c.textSecondary)),
        Text(
          payMoney(minor, currency),
          style: context.type
              .numeric(strong ? context.type.subtitle : context.type.bodyStrong)
              .copyWith(color: color ?? c.textPrimary),
        ),
      ],
    );
    return AppCard(
      key: ValueKey<String>('money_card_${row.doctor.id}'),
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppSectionHeader(
            icon: AppIcons.doctors,
            tone: due > 0 ? (fg: c.success, bg: c.successSoft) : null,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  row.doctor.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.subtitle.copyWith(color: c.textPrimary),
                ),
                Text(
                  row.plan == null ? DoctorPayStrings.noPlan.tr() : planWords(row.plan!, currency),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: AppSizes.s24,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              figure(
                DoctorPayStrings.cardDue.tr(),
                due,
                strong: true,
                color: due > 0 ? c.success : c.textSecondary,
              ),
              figure(
                DoctorPayStrings.cardBalance.tr(),
                balance,
                color: balance < 0 ? c.danger : null,
              ),
              if (advance > 0)
                figure(DoctorPayStrings.cardAdvanceLeft.tr(), advance, color: c.warning),
            ],
          ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              if (onPay != null)
                AppButton(
                  key: ValueKey<String>('money_pay_${row.doctor.id}'),
                  label: DoctorPayStrings.cardPay.tr(),
                  icon: AppIcons.wallet,
                  variant: due > 0 ? AppButtonVariant.primary : AppButtonVariant.secondary,
                  onPressed: onPay,
                ),
              AppButton(
                key: ValueKey<String>('money_statement_${row.doctor.id}'),
                label: DoctorPayStrings.cardStatement.tr(),
                icon: AppIcons.receipt,
                variant: AppButtonVariant.secondary,
                onPressed: onStatement,
              ),
              if (onAdvance != null)
                AppButton(
                  key: ValueKey<String>('money_advance_${row.doctor.id}'),
                  label: DoctorPayStrings.cardGiveAdvance.tr(),
                  icon: AppIcons.money,
                  variant: AppButtonVariant.ghost,
                  onPressed: onAdvance,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
