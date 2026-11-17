import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/cash_strings.dart';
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
import 'package:synapse/features/billing/presentation/billing_actions.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';
import 'package:synapse/features/cash/presentation/close_day_sheet.dart';
import 'package:synapse/features/cash/presentation/manager/cash_day_cubit.dart';
import 'package:synapse/features/cash/presentation/widgets/open_day_dialog.dart';
import 'package:synapse/features/cash/presentation/widgets/transfer_dialog.dart';
import 'package:synapse/features/desk/guided/colleague_panel.dart';
import 'package:synapse/features/desk/guided/guide_cubit.dart';
import 'package:synapse/features/desk/guided/guided_flows.dart';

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
/// the colleague's guided steps. Both are optional: no cash rights hides the money, no guide hides the steps.
class DayPanel extends StatefulWidget {
  const DayPanel({required this.clock, this.cash, this.createGuide, this.branchId, super.key});

  final ClockService clock;
  final CashFactory? cash;
  final GuideCubit Function()? createGuide;
  final String? branchId;

  @override
  State<DayPanel> createState() => _DayPanelState();
}

class _DayPanelState extends State<DayPanel> {
  late final CashDayCubit? _cash = widget.cash?.createCubit();
  late final GuideCubit? _guide = widget.createGuide?.call();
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
    unawaited(_guide?.close());
    super.dispose();
  }

  String _fmt(int minor) => '${MoneyFormat.amount(Money(minor, _currency))} ${_currency.code}';

  Future<void> _closeDay(BuildContext context) async {
    final CashDayView? day = _cash?.state.day;
    if (day != null) {
      await showCloseDaySheet(context, day: day);
    }
  }

  void _do(BuildContext context, GuidedFlow flow, GuidedStep step) {
    switch (step.action) {
      case GuidedAction.openFile:
      case GuidedAction.collect:
        if (step.contactId != null) {
          unawaited(context.push(AppRoutes.patient(step.contactId!)));
        }
      case GuidedAction.openQueue:
        context.go(AppRoutes.queue);
      case GuidedAction.recordVisit:
        final String? branch = widget.branchId;
        if (step.contactId != null && step.doctorId != null && branch != null) {
          unawaited(
            openRecordVisit(
              context,
              contactId: step.contactId!,
              patientName: flow.titleArgs.isEmpty ? '' : flow.titleArgs.first,
              doctorId: step.doctorId!,
              branchId: branch,
              appointmentId: step.appointmentId,
            ),
          );
        }
      case GuidedAction.bookNext:
        unawaited(openBookSheet(context));
      case GuidedAction.openDay:
        unawaited(openCashDay(context));
      case GuidedAction.closeDay:
        unawaited(_closeDay(context));
      case GuidedAction.none:
        break;
    }
    // A step the data cannot confirm is ticked once the action has been started.
    if (step.action == GuidedAction.openFile ||
        step.action == GuidedAction.openQueue ||
        step.action == GuidedAction.bookNext) {
      unawaited(_guide?.tick(step.id));
    }
  }

  Widget _guidePanel(BuildContext context, CashDayState? cs) {
    final GuideCubit? g = _guide;
    if (g == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<GuideCubit, GuideState>(
      bloc: g,
      builder: (BuildContext context, GuideState t) {
        final List<GuidedFlow> flows = GuidedFlows.of(
          data: t.data,
          ticked: t.ticked,
          dayOpen: cs == null || cs.day != null || !cs.loaded,
          now: widget.clock.now().toUtc(),
          money: _fmt,
        );
        return ColleaguePanel(
          flows: flows,
          onDo: (GuidedFlow f, GuidedStep s) => _do(context, f, s),
          onSkip: (GuidedStep s) => unawaited(g.tick(s.id, skipped: true)),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final CashDayCubit? cash = _cash;
    if (cash == null) {
      return _guidePanel(context, null);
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
          ),
          _guidePanel(context, cs),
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
    super.key,
  });

  final CashDayView? day;
  final String Function(int minor) fmt;
  final bool canManage;
  final VoidCallback onOpen;
  final VoidCallback onClose;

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
                  line(CashStrings.reportOpenedBy.tr(), d.openedByName),
                line(TodayStrings.moneyCashIn.tr(), fmt(d.cashInMinor + d.cashOutMinor)),
                for (final MethodTotal m in d.methods)
                  if (m.kind != 'cash')
                    line('${kindLabel(m.kind)} (${m.count})', fmt(m.totalMinor)),
                const Divider(),
                line(TodayStrings.moneyExpected.tr(), fmt(d.expectedMinor)),
                if (canManage)
                  Wrap(
                    spacing: AppSizes.s8,
                    runSpacing: AppSizes.s8,
                    children: <Widget>[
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
                  ),
              ],
            ),
    );
  }
}
