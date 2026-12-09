import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';

/// The statement's footer: the period's totals, the closing balance (opening + the lines) and
/// what is still to come from unpaid invoices.
class StatementFooter extends StatelessWidget {
  const StatementFooter({required this.statement, required this.currency, super.key});

  final Statement statement;
  final CurrencyCode currency;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final Statement s = statement;
    final List<(String, int)> totals = <(String, int)>[
      (DoctorPayStrings.totEarned, s.sharesMinor),
      (DoctorPayStrings.totSteps, s.stepsMinor),
      (DoctorPayStrings.totFees, s.feesMinor),
      (DoctorPayStrings.totFixed, s.fixedMinor),
      (DoctorPayStrings.totTopUp, s.topUpMinor),
      (DoctorPayStrings.totAdjustments, s.adjustmentsMinor),
      (DoctorPayStrings.totPaid, -s.payoutsMinor),
      (DoctorPayStrings.totWithheld, s.withheldMinor),
      (DoctorPayStrings.totAdvances, -s.advancesMinor),
      (DoctorPayStrings.totRecovered, s.recoveredMinor),
      (DoctorPayStrings.totAdvanceLeft, s.advanceLeftMinor),
    ];
    final List<(String, int)> toCome = <(String, int)>[
      (DoctorPayStrings.stmtFromInstalments, s.instalmentsToComeMinor),
      (DoctorPayStrings.stmtStepsToCome, s.stepsToComeMinor),
      (DoctorPayStrings.stmtFeesToCome, s.feesToComeMinor),
    ];
    Widget figure(String label, int minor, {bool strong = false, Key? key}) => Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: context.type.caption.copyWith(color: c.textSecondary)),
        Text(
          payMoney(minor, currency),
          style: context.type
              .numeric(strong ? context.type.subtitle : context.type.bodyStrong)
              .copyWith(color: minor < 0 && strong ? c.danger : c.textPrimary),
        ),
      ],
    );
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Wrap(
              spacing: AppSizes.s24,
              runSpacing: AppSizes.s12,
              children: <Widget>[
                for (final (String key, int v) in totals)
                  if (v != 0) figure(key.tr(), v),
                // Long treatments (specs/032 §E): what is still to come, apart from the balance.
                for (final (String key, int v) in toCome)
                  if (v != 0) figure(key.tr(), v, key: ValueKey<String>('statement_$key')),
              ],
            ),
          ),
          if (s.stillToComeMinor != 0)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSizes.s24),
              child: Column(
                key: const ValueKey<String>('statement_still_to_come'),
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AppInfoLabel(
                    label: DoctorPayStrings.stmtStillToCome.tr(),
                    help: DoctorPayStrings.stmtStillToComeHelp.tr(),
                    style: context.type.caption.copyWith(color: c.textSecondary),
                  ),
                  Text(
                    payMoney(s.stillToComeMinor, currency),
                    style: context.type
                        .numeric(context.type.bodyStrong)
                        .copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
          figure(
            DoctorPayStrings.stmtClosing.tr(),
            s.closingMinor,
            strong: true,
            key: const ValueKey<String>('statement_closing'),
          ),
        ],
      ),
    );
  }
}
