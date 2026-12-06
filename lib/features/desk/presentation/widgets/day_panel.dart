import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/strings/today_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';
import 'package:synapse/features/cash/presentation/close_day_sheet.dart';
import 'package:synapse/features/cash/presentation/manager/cash_day_cubit.dart';
import 'package:synapse/features/cash/presentation/widgets/cash_in_dialog.dart';
import 'package:synapse/features/cash/presentation/widgets/open_day_dialog.dart';
import 'package:synapse/features/cash/presentation/widgets/transfer_dialog.dart';
import 'package:synapse/features/expenses/presentation/quick_expense_factory.dart';
import 'package:synapse/features/expenses/presentation/quick_expense_sheet.dart';

/// Opens the cash day; when the last day is still open, offers to close it first.
Future<void> openCashDay(BuildContext context) async {
  final OpenDayOutcome r = await showOpenDayDialog(context);
  if (r != OpenDayOutcome.closePrevious || !context.mounted) {
    return;
  }
  final CashFactory? f = readCashFactory(context);
  if (f == null) {
    return;
  }
  final CashDayCubit cubit = f.createCubit();
  try {
    final CashDayState s = await cubit.stream
        .firstWhere((CashDayState s) => s.loaded)
        .timeout(const Duration(seconds: 3), onTimeout: () => cubit.state);
    final CashDayView? day = s.day;
    if (day != null && context.mounted) {
      await showCloseDaySheet(context, day: day);
    }
  } finally {
    await cubit.close();
  }
}

/// The desk's day column (slice 010 T102, folded in from the old Today screen): the money of the day and
/// the cash drawer. Without cash rights it shows nothing (guided steps are in "Next steps", specs/013).
class DayPanel extends StatefulWidget {
  const DayPanel({required this.clock, this.cash, this.branchId, super.key});

  final ClockService clock;
  final CashFactory? cash;
  final String? branchId;

  @override
  State<DayPanel> createState() => _DayPanelState();
}

class _DayPanelState extends State<DayPanel> {
  late final CashDayCubit? _cash = widget.cash?.createCubit();
  CurrencyCode _currency = CurrencyCode.of('EGP');

  @override
  void initState() {
    super.initState();
    final CashFactory? f = widget.cash;
    if (f != null) {
      unawaited(
        f.loadCurrency().then((String c) {
          if (mounted) {
            setState(() => _currency = CurrencyCode.of(c));
          }
        }),
      );
    }
  }

  @override
  void dispose() {
    unawaited(_cash?.close());
    super.dispose();
  }

  String _fmt(int minor) => '${MoneyFormat.amount(Money(minor, _currency))} ${_currency.code}';

  Future<void> _closeDay(BuildContext context) async {
    final CashDayView? day = _cash?.state.day;
    if (day != null) {
      await showCloseDaySheet(context, day: day);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CashDayCubit? cash = _cash;
    if (cash == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<CashDayCubit, CashDayState>(
      bloc: cash,
      builder: (BuildContext context, CashDayState cs) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          MoneyCard(
            day: cs.day,
            fmt: _fmt,
            canManage: widget.cash!.canManage,
            onOpen: () => unawaited(openCashDay(context)),
            onClose: () => unawaited(_closeDay(context)),
            onRecordExpense: readQuickExpenseFactory(context)?.canRecord ?? false
                ? () => unawaited(showQuickExpenseSheet(context))
                : null,
          ),
        ],
      ),
    );
  }
}

/// Today's money: the opening count, cash in, the other methods, and what the drawer should hold.
class MoneyCard extends StatelessWidget {
  const MoneyCard({
    required this.day,
    required this.fmt,
    required this.canManage,
    required this.onOpen,
    required this.onClose,
    this.onRecordExpense,
    super.key,
  });

  final CashDayView? day;
  final String Function(int minor) fmt;
  final bool canManage;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  /// "Record expense" (specs/014 T017); null when the member may not record expenses.
  final VoidCallback? onRecordExpense;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final CashDayView? d = day;
    Widget line(String label, String value) => Row(
      children: <Widget>[
        Expanded(
          child: Text(label, style: context.type.body.copyWith(color: c.textSecondary)),
        ),
        Text(
          value,
          style: context.type.numeric(context.type.bodyStrong).copyWith(color: c.textPrimary),
        ),
      ],
    );
    return AppSection(
      key: const ValueKey<String>('desk_money'),
      title: TodayStrings.moneyTitle.tr(),
      icon: AppIcons.wallet,
      child: d == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s12,
              children: <Widget>[
                Text(
                  TodayStrings.moneyNoDay.tr(),
                  style: context.type.body.copyWith(color: c.textSecondary),
                ),
                if (canManage)
                  AppButton(
                    key: const ValueKey<String>('money_open_day'),
                    label: CashStrings.openButton.tr(),
                    onPressed: onOpen,
                  ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                line(TodayStrings.moneyOpenedAt.tr(args: <String>[fmt(d.day.openingMinor)]), ''),
                if (d.openedByName.isNotEmpty)
                  line(CashStrings.reportOpenedBy.tr(), memberNameLabel(d.openedByName)),
                line(TodayStrings.moneyCashIn.tr(), fmt(d.cashInMinor + d.cashOutMinor)),
                for (final MethodTotal m in d.methods)
                  if (m.kind != 'cash')
                    line('${kindLabel(m.kind)} (${m.count})', fmt(m.totalMinor)),
                if (d.expensesMinor != 0)
                  line(ExpenseStrings.closingTitle.tr(), fmt(-d.expensesMinor)),
                if (d.doctorPayoutsMinor != 0)
                  line(DoctorPayStrings.closingPaidToDoctors.tr(), fmt(-d.doctorPayoutsMinor)),
                const Divider(),
                line(TodayStrings.moneyExpected.tr(), fmt(d.expectedMinor)),
                if (canManage || onRecordExpense != null)
                  Wrap(
                    spacing: AppSizes.s8,
                    runSpacing: AppSizes.s8,
                    children: <Widget>[
                      if (onRecordExpense != null)
                        AppButton(
                          key: const ValueKey<String>('money_record_expense'),
                          label: ExpenseStrings.quickRecord.tr(),
                          help: ExpenseStrings.quickRecordHelp.tr(),
                          variant: AppButtonVariant.soft,
                          icon: AppIcons.add,
                          onPressed: onRecordExpense,
                        ),
                      if (readCashFactory(context)?.canCashIn ?? false)
                        AppButton(
                          key: const ValueKey<String>('money_cash_in'),
                          label: CashStrings.inAction.tr(),
                          help: CashStrings.inHelp.tr(),
                          variant: AppButtonVariant.soft,
                          icon: AppIcons.add,
                          onPressed: () => showCashInDialog(context),
                        ),
                      if (canManage) ...<Widget>[
                        AppButton(
                          key: const ValueKey<String>('money_move_cash'),
                          label: CashStrings.moveCashAction.tr(),
                          variant: AppButtonVariant.soft,
                          onPressed: () => showTransferDialog(context),
                        ),
                        AppButton(
                          key: const ValueKey<String>('money_close_day'),
                          label: TodayStrings.closeDayAction.tr(),
                          variant: AppButtonVariant.secondary,
                          onPressed: onClose,
                        ),
                      ],
                    ],
                  ),
              ],
            ),
    );
  }
}
