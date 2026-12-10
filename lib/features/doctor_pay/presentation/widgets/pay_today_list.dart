import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_order.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';
import 'package:synapse/features/doctor_pay/presentation/payout_sheet.dart';

/// "To pay today" (QA fix B, F17/F24): what reception and the cashier see on the Money tab instead of every
/// doctor's share, earnings and balance. Only the pay orders an accountant or the owner approved, each with the
/// doctor, the amount and the day it runs to. Paying one opens the payout prefilled; an advance asks for approval.
class PayTodayList extends StatelessWidget {
  const PayTodayList({required this.factory, required this.currency, super.key});

  final DoctorPayFactory factory;
  final CurrencyCode currency;

  @override
  Widget build(BuildContext context) {
    final Stream<List<PayOrder>>? orders = factory.watchOrders?.call();
    if (orders == null) {
      return AppEmptyState(icon: AppIcons.money, title: DoctorPayStrings.todayEmpty.tr());
    }
    return StreamBuilder<List<PayOrder>>(
      stream: orders,
      builder: (BuildContext context, AsyncSnapshot<List<PayOrder>> snap) {
        if (!snap.hasData) {
          return const AppSkeleton(rows: 3);
        }
        final List<PayOrder> open = snap.data!.where((PayOrder o) => o.isOpen).toList();
        if (open.isEmpty) {
          return AppEmptyState(
            icon: AppIcons.money,
            title: DoctorPayStrings.todayEmpty.tr(),
            body: DoctorPayStrings.todayEmptyHint.tr(),
          );
        }
        return ListView(
          padding: const EdgeInsets.only(bottom: AppSizes.s24),
          children: <Widget>[
            Wrap(
              spacing: AppSizes.s16,
              runSpacing: AppSizes.s16,
              children: <Widget>[
                for (final PayOrder o in open)
                  SizedBox(
                    width: 360,
                    child: _OrderCard(order: o, factory: factory, currency: currency),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.factory, required this.currency});

  final PayOrder order;
  final DoctorPayFactory factory;
  final CurrencyCode currency;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppCard(
      key: ValueKey<String>('pay_today_${order.id}'),
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppSectionHeader(
            icon: AppIcons.doctors,
            tone: (fg: c.success, bg: c.successSoft),
            title: FutureBuilder<String>(
              future: factory.doctorName(order.doctorId),
              builder: (BuildContext context, AsyncSnapshot<String> name) => Text(
                name.data ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.subtitle.copyWith(color: c.textPrimary),
              ),
            ),
          ),
          Text(
            payMoney(order.amountMinor, currency),
            style: context.type.numeric(context.type.title).copyWith(color: c.success),
          ),
          Text(
            DoctorPayStrings.todayPeriod.tr(
              args: <String>[DateInput.format(PayDay.parse(order.periodTo))],
            ),
            style: context.type.caption.copyWith(color: c.textSecondary),
          ),
          if ((order.note ?? '').isNotEmpty)
            Text(order.note!, style: context.type.caption.copyWith(color: c.textSecondary)),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              if (factory.canPay)
                AppButton(
                  key: ValueKey<String>('pay_today_pay_${order.id}'),
                  label: DoctorPayStrings.cardPay.tr(),
                  icon: AppIcons.wallet,
                  onPressed: () =>
                      unawaited(openPayoutSheet(context, order.doctorId, order: order)),
                ),
              if (factory.canManage || factory.askApproval != null)
                AppButton(
                  key: ValueKey<String>('pay_today_advance_${order.doctorId}'),
                  label: DoctorPayStrings.cardGiveAdvance.tr(),
                  icon: AppIcons.money,
                  variant: AppButtonVariant.ghost,
                  onPressed: () =>
                      unawaited(openPayoutSheet(context, order.doctorId, advance: true)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
