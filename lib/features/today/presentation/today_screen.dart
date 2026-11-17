import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/today_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/billing/presentation/billing_actions.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';
import 'package:synapse/features/cash/presentation/close_day_sheet.dart';
import 'package:synapse/features/cash/presentation/manager/cash_day_cubit.dart';
import 'package:synapse/features/cash/presentation/widgets/open_day_dialog.dart';
import 'package:synapse/features/cash/presentation/widgets/transfer_dialog.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_alert_strip.dart';
import 'package:synapse/features/queue/presentation/queue_screen.dart';
import 'package:synapse/features/shell/presentation/app_scaffold_shell.dart';
import 'package:synapse/features/shell/presentation/widgets/global_search.dart';
import 'package:synapse/features/today/domain/entities/today_entities.dart';
import 'package:synapse/features/today/domain/rules/guided_flows.dart';
import 'package:synapse/features/today/presentation/manager/today_cubit.dart';
import 'package:synapse/features/today/presentation/widgets/action_tile.dart';
import 'package:synapse/features/today/presentation/widgets/colleague_panel.dart';

String _statusLabel(String status) {
  switch (status) {
    case 'confirmed':
      return BookingStrings.statusConfirmed.tr();
    case 'arrived':
      return BookingStrings.statusArrived.tr();
    case 'in_room':
      return BookingStrings.statusInRoom.tr();
    case 'done':
      return BookingStrings.statusDone.tr();
    case 'no_show':
      return BookingStrings.statusNoShow.tr();
    default:
      return BookingStrings.statusBooked.tr();
  }
}

AppTone _statusTone(String status) {
  switch (status) {
    case 'arrived':
    case 'in_room':
      return AppTone.primary;
    case 'done':
      return AppTone.success;
    case 'no_show':
      return AppTone.warning;
    default:
      return AppTone.neutral;
  }
}

/// The receptionist's home (specs/006 US6): the five actions, today's appointments and queue, the money card
/// and the colleague. Every number is a live query of this PC's database.
class TodayScreen extends StatefulWidget {
  const TodayScreen({
    required this.createTodayCubit,
    required this.cash,
    required this.branchId,
    super.key,
  });

  final TodayScreenCubit Function() createTodayCubit;
  final CashFactory cash;
  final String branchId;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  late final TodayScreenCubit _today = widget.createTodayCubit();
  late final CashDayCubit _cash = widget.cash.createCubit();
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

  @override
  void dispose() {
    unawaited(_today.close());
    unawaited(_cash.close());
    super.dispose();
  }

  String _fmt(int minor) => '${MoneyFormat.amount(Money(minor, _currency))} ${_currency.code}';

  void _search(BuildContext context) =>
      showGlobalSearch(context, cubitFactory: context.read<GlobalSearchFactory>().create);

  Future<void> _openDay(BuildContext context) async {
    final OpenDayOutcome r = await showOpenDayDialog(context);
    if (r == OpenDayOutcome.closePrevious && context.mounted) {
      await _closePreviousDay(context);
    }
  }

  Future<void> _closePreviousDay(BuildContext context) async {
    final CashDayView? day = _cash.state.day;
    if (day != null) {
      await showCloseDaySheet(context, day: day);
    }
  }

  Future<void> _closeDay(BuildContext context) async {
    final CashDayView? day = _cash.state.day;
    if (day != null) {
      await showCloseDaySheet(context, day: day);
    }
  }

  void _do(BuildContext context, GuidedFlow flow, GuidedStep step) {
    switch (step.action) {
      case GuidedAction.openFile:
      case GuidedAction.collect:
        if (step.contactId != null) {
          context.go(AppRoutes.patient(step.contactId!));
        }
      case GuidedAction.openQueue:
        context.go(AppRoutes.queue);
      case GuidedAction.recordVisit:
        if (step.contactId != null && step.doctorId != null) {
          unawaited(
            openRecordVisit(
              context,
              contactId: step.contactId!,
              patientName: flow.titleArgs.isEmpty ? '' : flow.titleArgs.first,
              doctorId: step.doctorId!,
              branchId: widget.branchId,
              appointmentId: step.appointmentId,
            ),
          );
        }
      case GuidedAction.bookNext:
        unawaited(openBookSheet(context));
      case GuidedAction.openDay:
        unawaited(_openDay(context));
      case GuidedAction.closeDay:
        unawaited(_closeDay(context));
      case GuidedAction.none:
        break;
    }
    // A step the data cannot confirm is ticked once the action has been started.
    if (step.action == GuidedAction.openFile ||
        step.action == GuidedAction.openQueue ||
        step.action == GuidedAction.bookNext) {
      unawaited(_today.tick(step.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final double width = MediaQuery.sizeOf(context).width;
    final bool wide = width >= AppSizes.bpDesktop;
    final DateTime now = RepositoryProvider.of<ClockService>(context).now().toLocal();
    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<TodayScreenCubit>.value(value: _today),
        BlocProvider<CashDayCubit>.value(value: _cash),
      ],
      child: BlocBuilder<TodayScreenCubit, TodayScreenState>(
        builder: (BuildContext context, TodayScreenState t) {
          return BlocBuilder<CashDayCubit, CashDayState>(
            builder: (BuildContext context, CashDayState cs) {
              final List<GuidedFlow> flows = GuidedFlows.of(
                data: t.data,
                ticked: t.ticked,
                dayOpen: cs.day != null || !cs.loaded,
                now: now.toUtc(),
                money: _fmt,
              );
              final Widget start = _Appointments(data: t.data, loaded: t.loaded);
              final Widget end = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s16,
                children: <Widget>[
                  _QueueCard(data: t.data),
                  _MoneyCard(
                    day: cs.day,
                    fmt: _fmt,
                    canManage: widget.cash.canManage,
                    onOpen: () => _openDay(context),
                    onClose: () => _closeDay(context),
                  ),
                  ColleaguePanel(
                    flows: flows,
                    onDo: (GuidedFlow f, GuidedStep s) => _do(context, f, s),
                    onSkip: (GuidedStep s) => unawaited(_today.tick(s.id, skipped: true)),
                  ),
                ],
              );
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    AppPageHeader(
                      title: TodayStrings.title.tr(),
                      subtitle: AppFormat.date(now, lang),
                      primaryAction: widget.cash.canManage
                          ? AppButton(
                              key: const ValueKey<String>('today_cash_chip'),
                              label: cs.day == null
                                  ? TodayStrings.openDayAction.tr()
                                  : TodayStrings.closeDayAction.tr(),
                              variant: AppButtonVariant.secondary,
                              icon: AppIcons.wallet,
                              onPressed: cs.day == null
                                  ? () => _openDay(context)
                                  : () => _closeDay(context),
                            )
                          : null,
                    ),
                    _Tiles(
                      wide: wide,
                      onNewPatient: () => context.go(AppRoutes.patientsNew),
                      onBook: () => unawaited(openBookSheet(context)),
                      onCheckIn: () => unawaited(openWalkInSheet(context)),
                      onCollect: () => _search(context),
                      onQueue: () => context.go(AppRoutes.queue),
                    ),
                    const SizedBox(height: AppSizes.s24),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSizes.s24,
                        children: <Widget>[
                          Expanded(flex: 3, child: start),
                          Expanded(flex: 2, child: end),
                        ],
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSizes.s16,
                        children: <Widget>[start, end],
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles({
    required this.wide,
    required this.onNewPatient,
    required this.onBook,
    required this.onCheckIn,
    required this.onCollect,
    required this.onQueue,
  });

  final bool wide;
  final VoidCallback onNewPatient;
  final VoidCallback onBook;
  final VoidCallback onCheckIn;
  final VoidCallback onCollect;
  final VoidCallback onQueue;

  @override
  Widget build(BuildContext context) {
    final List<Widget> tiles = <Widget>[
      ActionTile(
        key: const ValueKey<String>('tile_new_patient'),
        icon: AppIcons.emptyPatients,
        label: TodayStrings.tileNewPatient.tr(),
        shortcut: 'F2',
        onPressed: onNewPatient,
      ),
      ActionTile(
        key: const ValueKey<String>('tile_book'),
        icon: AppIcons.calendar,
        label: TodayStrings.tileBook.tr(),
        shortcut: 'F3',
        onPressed: onBook,
      ),
      ActionTile(
        key: const ValueKey<String>('tile_check_in'),
        icon: AppIcons.checkCircle,
        label: TodayStrings.tileCheckIn.tr(),
        shortcut: 'F4',
        onPressed: onCheckIn,
      ),
      ActionTile(
        key: const ValueKey<String>('tile_collect'),
        icon: AppIcons.money,
        label: TodayStrings.tileCollect.tr(),
        shortcut: 'F9',
        onPressed: onCollect,
      ),
      ActionTile(
        key: const ValueKey<String>('tile_queue'),
        icon: AppIcons.queue,
        label: TodayStrings.tileQueue.tr(),
        shortcut: 'F6',
        onPressed: onQueue,
      ),
    ];
    if (wide) {
      return Row(
        spacing: AppSizes.s16,
        children: <Widget>[for (final Widget t in tiles) Expanded(child: t)],
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final double w = (box.maxWidth - 2 * AppSizes.s16) / 3;
        return Wrap(
          spacing: AppSizes.s16,
          runSpacing: AppSizes.s16,
          children: <Widget>[for (final Widget t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }
}

class _Appointments extends StatelessWidget {
  const _Appointments({required this.data, required this.loaded});

  final TodayData data;
  final bool loaded;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppSection(
      title: TodayStrings.appointments.tr(),
      icon: AppIcons.calendar,
      child: !loaded
          ? const AppSkeleton(rows: 4)
          : data.appointments.isEmpty
          ? Text(
              TodayStrings.appointmentsEmpty.tr(),
              style: context.type.body.copyWith(color: c.textSecondary),
            )
          : Column(
              children: <Widget>[
                for (final TodayAppointment a in data.appointments)
                  AppListTile(
                    key: ValueKey<String>('today_appt_${a.id}'),
                    title: '${a.starts ?? TodayStrings.walkInTag.tr()} · ${a.patientName}',
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(a.doctorName, style: context.type.caption),
                        if (a.alertKinds.isNotEmpty) PatientAlertBadge(kinds: a.alertKinds),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSizes.s8,
                      children: <Widget>[
                        if (a.notArrived)
                          AppButton(
                            key: ValueKey<String>('today_arrive_${a.id}'),
                            label: TodayStrings.arrive.tr(),
                            variant: AppButtonVariant.soft,
                            onPressed: () => context.go(AppRoutes.queue),
                          ),
                        AppStatusChip(label: _statusLabel(a.status), tone: _statusTone(a.status)),
                      ],
                    ),
                    onPressed: a.contactId.isEmpty
                        ? null
                        : () => context.go(AppRoutes.patient(a.contactId)),
                  ),
              ],
            ),
    );
  }
}

class _QueueCard extends StatelessWidget {
  const _QueueCard({required this.data});

  final TodayData data;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppSection(
      title: TodayStrings.queueTitle.tr(),
      icon: AppIcons.queue,
      child: data.queues.isEmpty
          ? Text(
              TodayStrings.queueEmpty.tr(),
              style: context.type.body.copyWith(color: c.textSecondary),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                for (final TodayDoctorQueue q in data.queues)
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              q.doctorName,
                              style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                            ),
                            if (q.inRoomPatient != null)
                              Text(
                                TodayStrings.inRoomNow.tr(args: <String>[q.inRoomPatient!]),
                                style: context.type.caption.copyWith(color: c.textSecondary),
                              ),
                          ],
                        ),
                      ),
                      AppStatusChip(
                        label: TodayStrings.waitingCount.tr(args: <String>['${q.waiting}']),
                        tone: q.waiting > 0 ? AppTone.warning : AppTone.neutral,
                      ),
                    ],
                  ),
              ],
            ),
    );
  }
}

class _MoneyCard extends StatelessWidget {
  const _MoneyCard({
    required this.day,
    required this.fmt,
    required this.canManage,
    required this.onOpen,
    required this.onClose,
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
                line(TodayStrings.moneyCashIn.tr(), fmt(d.cashInMinor + d.cashOutMinor)),
                for (final MethodTotal m in d.methods)
                  if (m.kind != 'cash')
                    line('${kindLabel(m.kind)} (${m.count})', fmt(m.totalMinor)),
                const Divider(),
                line(TodayStrings.moneyExpected.tr(), fmt(d.expectedMinor)),
                if (canManage)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton(
                      key: const ValueKey<String>('money_move_cash'),
                      label: CashStrings.moveCashAction.tr(),
                      variant: AppButtonVariant.soft,
                      onPressed: () => showTransferDialog(context),
                    ),
                  ),
              ],
            ),
    );
  }
}
