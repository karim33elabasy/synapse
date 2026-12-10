import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/money_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/month_end_dialog.dart';
import 'package:synapse/features/doctor_pay/presentation/payout_sheet.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/doctor_money_card.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/pay_today_list.dart';

/// The Money tab, "Doctors' accounts" (specs/015 US3 T030, ui-contract "/money"): one card per
/// doctor with what is due, filters, and, for the owner, the doctors still without a plan. Needs a
/// [MoneyCubit] above it.
class MoneyScreen extends StatelessWidget {
  const MoneyScreen({required this.currency, required this.onStatement, this.onSetPay, super.key});

  final CurrencyCode currency;

  /// Opens a doctor's statement.
  final void Function(BuildContext context, String doctorId) onStatement;

  /// Opens a doctor's pay arrangement; null hides the "Set pay" strip.
  final void Function(BuildContext context, String doctorId)? onSetPay;

  static const double _cardWidth = 360;

  @override
  Widget build(BuildContext context) {
    final MoneyCubit cubit = context.read<MoneyCubit>();
    final DoctorPayFactory? f = readDoctorPayFactory(context);
    if (f != null && !f.canSeeEarnings) {
      // Reception and the cashier see what to pay today, not every doctor's share and balance (QA fix B, F17).
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(
            title: DoctorPayStrings.todayTitle.tr(),
            help: DoctorPayStrings.todayHelp.tr(),
          ),
          Expanded(
            child: PayTodayList(factory: f, currency: currency),
          ),
        ],
      );
    }
    return BlocBuilder<MoneyCubit, MoneyState>(
      builder: (BuildContext context, MoneyState s) {
        final List<MoneyRow> rows = s.rows;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              title: DoctorPayStrings.title.tr(),
              help: DoctorPayStrings.moneyHelp.tr(),
              primaryAction: f != null && f.canSendOrders
                  ? AppButton(
                      key: const ValueKey<String>('money_month_end'),
                      label: DoctorPayStrings.ordersTitle.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: () => unawaited(showMonthEndDialog(context)),
                    )
                  : null,
            ),
            _filters(context, cubit, s),
            const SizedBox(height: AppSizes.s16),
            Expanded(
              child: !s.loaded
                  ? const AppSkeleton(rows: 4)
                  : ListView(
                      padding: const EdgeInsets.only(bottom: AppSizes.s24),
                      children: <Widget>[
                        if (onSetPay != null && s.withoutPlan.isNotEmpty) ...<Widget>[
                          _noPlanStrip(context, s),
                          const SizedBox(height: AppSizes.s16),
                        ],
                        if (rows.isEmpty)
                          AppEmptyState(
                            icon: AppIcons.money,
                            title: DoctorPayStrings.emptyTitle.tr(),
                          )
                        else
                          Wrap(
                            spacing: AppSizes.s16,
                            runSpacing: AppSizes.s16,
                            children: <Widget>[
                              for (final MoneyRow r in rows)
                                SizedBox(
                                  width: _cardWidth,
                                  child: DoctorMoneyCard(
                                    row: r,
                                    currency: currency,
                                    onStatement: () => onStatement(context, r.doctor.id),
                                    onPay: f != null && f.canPay
                                        ? () => unawaited(openPayoutSheet(context, r.doctor.id))
                                        : null,
                                    onAdvance: f != null && (f.canManage || f.askApproval != null)
                                        ? () => unawaited(
                                            openPayoutSheet(context, r.doctor.id, advance: true),
                                          )
                                        : null,
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _filters(BuildContext context, MoneyCubit cubit, MoneyState s) {
    final List<(String, String)?> branches = <(String, String)?>[null, ...s.branches];
    (String, String)? current;
    for (final (String, String) b in s.branches) {
      if (b.$1 == s.branchId) {
        current = b;
      }
    }
    return Wrap(
      spacing: AppSizes.s24,
      runSpacing: AppSizes.s12,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: <Widget>[
        if (s.branches.length > 1)
          SizedBox(
            width: 260,
            child: AppSelect<(String, String)?>(
              key: const ValueKey<String>('money_branch'),
              items: branches,
              labelOf: ((String, String)? b) =>
                  b == null ? DoctorPayStrings.allBranches.tr() : b.$2,
              value: current,
              onChanged: ((String, String)? b) => cubit.setBranch(b?.$1),
              placeholder: DoctorPayStrings.allBranches.tr(),
              label: DoctorPayStrings.filterBranch.tr(),
              help: DoctorPayStrings.filterBranchHelp.tr(),
            ),
          ),
        AppCheckbox(
          key: const ValueKey<String>('money_only_due'),
          value: s.onlyDue,
          label: DoctorPayStrings.filterDue.tr(),
          onChanged: cubit.setOnlyDue,
        ),
      ],
    );
  }

  Widget _noPlanStrip(BuildContext context, MoneyState s) {
    final AppColors c = context.colors;
    return AppCard(
      key: const ValueKey<String>('money_no_plan'),
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Wrap(
        spacing: AppSizes.s12,
        runSpacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          AppSectionIcon(AppIcons.warning, tone: (fg: c.warning, bg: c.warningSoft)),
          Text(
            DoctorPayStrings.noPlanStrip.tr(),
            style: context.type.bodyStrong.copyWith(color: c.textPrimary),
          ),
          for (final MoneyDoctor d in s.withoutPlan)
            AppButton(
              key: ValueKey<String>('money_set_pay_${d.id}'),
              label: '${DoctorPayStrings.setPay.tr()} · ${d.name}',
              variant: AppButtonVariant.secondary,
              onPressed: () => onSetPay!(context, d.id),
            ),
        ],
      ),
    );
  }
}
