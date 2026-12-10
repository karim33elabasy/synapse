import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_watch_builder.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/cash/presentation/close_day_sheet.dart';
import 'package:synapse/features/cash/presentation/widgets/account_totals_section.dart';
import 'package:synapse/features/cash/presentation/widgets/cash_in_dialog.dart';
import 'package:synapse/features/cash/presentation/widgets/transfer_dialog.dart';
import 'package:synapse/features/settings/presentation/widgets/settings_back_button.dart';

/// The clinic's cash days (specs/006 US5): date, PC, opening, expected, counted, difference and late entries.
/// The owner sees every PC, reverses a transfer and can close the day of a PC that is gone.
class CashDaysScreen extends StatefulWidget {
  const CashDaysScreen({required this.cash, super.key});

  final CashFactory cash;

  @override
  State<CashDaysScreen> createState() => _CashDaysScreenState();
}

class _CashDaysScreenState extends State<CashDaysScreen> {
  CurrencyCode _currency = CurrencyCode.of('EGP');

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.cash.loadCurrency().then((String c) {
        if (mounted) {
          setState(() => _currency = CurrencyCode.of(c));
        }
      }),
    );
  }

  String _fmt(int minor) => MoneyFormat.amount(Money(minor, _currency));

  Future<void> _open(CashDayView row) async {
    final CashDayView? full = await widget.cash.loadDay(row.day.id);
    if (!mounted || full == null) {
      return;
    }
    await showDialog<void>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (BuildContext _) => _DayDetail(view: full, cash: widget.cash, currency: _currency),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          leading: const SettingsBackButton(to: AppRoutes.moneySettings),
          title: CashStrings.daysTitle.tr(),
          help: CashStrings.daysHelp.tr(),
        ),
        if (widget.cash.canOversee && widget.cash.loadAccountTotals != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
            child: AccountTotalsSection(
              key: ValueKey<String>('account_totals_${_currency.code}'),
              load: widget.cash.loadAccountTotals!,
              currency: _currency,
            ),
          ),
        if (widget.cash.watchUnassigned != null)
          StreamBuilder<({int count, int totalMinor})>(
            stream: widget.cash.watchUnassigned!(),
            builder: (BuildContext context, AsyncSnapshot<({int count, int totalMinor})> snap) {
              final ({int count, int totalMinor})? u = snap.data;
              if (u == null || u.count <= 0) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
                child: AppBanner(
                  key: const ValueKey<String>('cash_unassigned'),
                  message: CashStrings.unassignedNote.counted(
                    u.count,
                    args: <String>['${u.count}', '${_fmt(u.totalMinor)} ${_currency.code}'],
                  ),
                  icon: AppIcons.warning,
                  fg: c.warning,
                  bg: c.warningSoft,
                ),
              );
            },
          ),
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
          child: CashInConfirmSection(currency: _currency),
        ),
        Expanded(
          child: AppWatchBuilder<List<CashDayView>>(
            watch: () => widget.cash.watchDays(widget.cash.canOversee),
            watchKey: widget.cash.canOversee,
            builder: (BuildContext context, AsyncSnapshot<List<CashDayView>> snap) {
              final List<CashDayView> days = snap.data ?? const <CashDayView>[];
              if (days.isEmpty) {
                return AppEmptyState(icon: AppIcons.wallet, title: CashStrings.daysEmpty.tr());
              }
              return SingleChildScrollView(
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      for (final CashDayView v in days)
                        AppListTile(
                          key: ValueKey<String>('cash_day_${v.day.id}'),
                          title:
                              '${v.day.businessDate} · ${v.deviceName}'
                              '${v.openedByName.isEmpty ? '' : ' · ${memberNameLabel(v.openedByName)}'}',
                          subtitle: Text(
                            '${CashStrings.daysOpening.tr()} ${_fmt(v.day.openingMinor)} · '
                            '${CashStrings.reviewExpected.tr()} ${_fmt(v.day.closing?.expectedMinor ?? v.expectedMinor)}'
                            '${v.day.closing == null ? '' : ' · ${CashStrings.reviewCounted.tr()} ${_fmt(v.day.closing!.countedMinor)}'}',
                            style: context.type.caption.copyWith(color: c.textSecondary),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: AppSizes.s8,
                            children: <Widget>[
                              if (v.lateCount > 0)
                                AppStatusChip(
                                  label: CashStrings.daysLate.tr(args: <String>['${v.lateCount}']),
                                  tone: AppTone.warning,
                                ),
                              if (v.day.closing == null)
                                AppStatusChip(
                                  label: CashStrings.daysOpen.tr(),
                                  tone: AppTone.primary,
                                )
                              else
                                AppStatusChip(
                                  label: v.day.closing!.differenceMinor == 0
                                      ? CashStrings.diffNone.tr()
                                      : _fmt(v.day.closing!.differenceMinor),
                                  tone: v.day.closing!.differenceMinor == 0
                                      ? AppTone.success
                                      : AppTone.warning,
                                ),
                            ],
                          ),
                          onPressed: () => unawaited(_open(v)),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DayDetail extends StatelessWidget {
  const _DayDetail({required this.view, required this.cash, required this.currency});

  final CashDayView view;
  final CashFactory cash;
  final CurrencyCode currency;

  String _fmt(int minor) => '${MoneyFormat.amount(Money(minor, currency))} ${currency.code}';

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final CashClosing? closing = view.day.closing;
    Widget line(String a, String b) => Row(
      children: <Widget>[
        Expanded(
          child: Text(a, style: context.type.body.copyWith(color: c.textSecondary)),
        ),
        Text(
          b,
          style: context.type.numeric(context.type.bodyStrong).copyWith(color: c.textPrimary),
        ),
      ],
    );
    return AppDialog(
      title: '${CashStrings.daysDetail.tr()} · ${view.day.businessDate}',
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          line(CashStrings.reviewOpening.tr(), _fmt(view.day.openingMinor)),
          line(CashStrings.reviewCashIn.tr(), _fmt(view.cashInMinor)),
          line(CashStrings.reviewCashOut.tr(), _fmt(view.cashOutMinor)),
          line(CashStrings.reviewTransfers.tr(), _fmt(-view.transfersMinor)),
          line(CashStrings.reviewExpected.tr(), _fmt(closing?.expectedMinor ?? view.expectedMinor)),
          if (closing != null) ...<Widget>[
            line(CashStrings.reviewCounted.tr(), _fmt(closing.countedMinor)),
            line(CashStrings.reviewDifference.tr(), _fmt(closing.differenceMinor)),
            if ((closing.differenceReason ?? '').isNotEmpty)
              Text(
                closing.differenceReason!,
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
          ],
          const Divider(),
          if (view.transfers.isEmpty)
            Text(
              CashStrings.daysNoTransfers.tr(),
              style: context.type.caption.copyWith(color: c.textMuted),
            )
          else
            for (final CashTransfer t in view.transfers)
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${_fmt(t.amountMinor)}${t.isReversal ? ' · ${CashStrings.reversedTag.tr()}' : ''}',
                      style: context.type.body.copyWith(color: c.textPrimary),
                    ),
                  ),
                  if (cash.canOversee && !t.isReversal && closing == null)
                    AppButton(
                      key: ValueKey<String>('reverse_${t.id}'),
                      label: CashStrings.reverseButton.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: () => reverseTransferFlow(context, t),
                    ),
                ],
              ),
        ],
      ),
      actions: <Widget>[
        if (closing == null && cash.canOversee)
          AppButton(
            key: const ValueKey<String>('close_other_pc'),
            label: CashStrings.closeOther.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () async {
              Navigator.of(context).pop();
              await showCloseDaySheet(context, day: view, otherPc: true);
            },
          ),
        if (closing != null)
          AppButton(
            label: CashStrings.printClosing.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => cash.printClosing(view.day.id),
          ),
        AppButton(label: CommonStrings.back.tr(), onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}
