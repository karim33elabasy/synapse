import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/domain/to_pay.dart';
import 'package:synapse/features/desk/guided/guide_cubit.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';
import 'package:synapse/features/desk/presentation/widgets/arriving_now.dart';
import 'package:synapse/features/desk/presentation/widgets/day_panel.dart';
import 'package:synapse/features/desk/presentation/widgets/day_strip.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_sheets.dart';
import 'package:synapse/features/desk/presentation/widgets/do_now_list.dart';
import 'package:synapse/features/desk/presentation/widgets/doctor_card.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

class _WalkInIntent extends Intent {
  const _WalkInIntent();
}

class _PhoneIntent extends Intent {
  const _PhoneIntent();
}

class _SearchIntent extends Intent {
  const _SearchIntent();
}

class _NextInIntent extends Intent {
  const _NextInIntent();
}

class _UndoIntent extends Intent {
  const _UndoIntent();
}

/// The Desk: doctor cards, what to do now, who is arriving and what to collect.
/// Works offline: it only reads local data, and the banner never blocks.
class DeskPage extends StatefulWidget {
  const DeskPage({
    required this.clock,
    required this.branchName,
    this.loadPatient,
    this.syncSlot,
    this.offline = false,
    this.openConflict,
    this.createGuide,
    this.branchId,
    super.key,
  });

  final ClockService clock;
  final String branchName;

  /// Reads one contact for the complete-on-arrival form.
  final Future<PatientEntity?> Function(String contactId)? loadPatient;

  /// The sync status in the top bar (the shell's slot).
  final Widget? syncSlot;
  final bool offline;

  /// Opens the conflict sheet for one conflict (the app wires it; tests may leave it off).
  final Future<void> Function(BuildContext context, BookingConflict conflict)? openConflict;

  /// The colleague's guided steps (the old Today screen); off in tests that leave it out.
  final GuideCubit Function()? createGuide;
  final String? branchId;

  @override
  State<DeskPage> createState() => _DeskPageState();
}

class _DeskPageState extends State<DeskPage> {
  String? _selectedDoctor;

  DeskCubit get _cubit => context.read<DeskCubit>();

  /// Read once: the money card needs the cash rights the app provides.
  late final CashFactory? _cash = readCashFactory(context);
  CurrencyCode _currency = CurrencyCode.of('EGP');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_currencyAsked) {
      _currencyAsked = true;
      unawaited(
        _cash?.loadCurrency().then((String c) {
          if (mounted) {
            setState(() => _currency = CurrencyCode.of(c));
          }
        }),
      );
    }
  }

  bool _currencyAsked = false;

  String _fmt(int minor) => '${MoneyFormat.amount(Money(minor, _currency))} ${_currency.code}';

  void _onNotice(BuildContext context, DeskState s) {
    switch (s.notice) {
      case DeskNotice.none:
        return;
      case DeskNotice.done:
        if (s.undoToken != null) {
          AppToast.show(
            context,
            message: DeskStrings.deskNextIn.tr(),
            actionLabel: DeskStrings.deskUndo.tr(),
            onAction: _cubit.undo,
          );
        }
      case DeskNotice.changed:
        AppToast.show(context, message: DeskStrings.deskAlreadyChanged.tr(), tone: AppTone.warning);
      case DeskNotice.queueEmpty:
        AppToast.show(context, message: DeskStrings.deskQueueEmpty.tr(), tone: AppTone.info);
    }
  }

  Future<void> _arrived(AppointmentEntity a) async {
    final ArrivedOutcome o = await _cubit.arrived(a.id);
    if (o == ArrivedOutcome.needsProfile && mounted) {
      await _completeThenArrive(a.contactId, a.id);
    }
  }

  Future<void> _completeThenArrive(String contactId, String appointmentId) async {
    final PatientEntity? p = await widget.loadPatient?.call(contactId);
    if (p == null || !mounted) {
      return;
    }
    final bool saved = await showCompleteOnArrival(context, patient: p, clock: widget.clock);
    if (saved && mounted) {
      await _cubit.arrived(appointmentId);
    }
  }

  AppointmentEntity? _apptOf(String id) {
    for (final AppointmentEntity a in _cubit.state.snapshot?.appts ?? const <AppointmentEntity>[]) {
      if (a.id == id) {
        return a;
      }
    }
    return null;
  }

  BookingConflict? _conflictOf(String id) {
    for (final BookingConflict c in _cubit.state.snapshot?.conflicts ?? const <BookingConflict>[]) {
      if (c.id == id) {
        return c;
      }
    }
    return null;
  }

  void _openConflictOf(String doctorId) {
    final DeskSnapshot? s = _cubit.state.snapshot;
    if (s == null || widget.openConflict == null) {
      return;
    }
    for (final BookingConflict c in s.conflicts) {
      if (c.doctorId == doctorId) {
        unawaited(widget.openConflict!(context, c));
        return;
      }
    }
  }

  Future<void> _act(DoNowItem item) async {
    final DoNowItem? open = await _cubit.act(item);
    if (open == null || !mounted) {
      return;
    }
    switch (open.action) {
      case DoNowAction.nextIn || DoNowAction.arrived:
        final AppointmentEntity? a = _apptOf(open.subjectId);
        if (a != null) {
          await _completeThenArrive(a.contactId, a.id);
        }
      case DoNowAction.completeProfile:
        final String id = _apptOf(open.subjectId)?.contactId ?? open.subjectId;
        await context.push(AppRoutes.patient(id));
      case DoNowAction.call:
        final AppointmentEntity? a = _apptOf(open.subjectId);
        await context.push(AppRoutes.patient(a?.contactId ?? open.subjectId));
      case DoNowAction.collect:
        final String? contactId = _snapshotContactOfVisit(open.subjectId);
        if (contactId != null) {
          await context.push(AppRoutes.patient(contactId));
        }
      case DoNowAction.openCash:
        await openCashDay(context);
      case DoNowAction.openConflict:
        final BookingConflict? c = _conflictOf(open.subjectId);
        if (c != null && widget.openConflict != null) {
          await widget.openConflict!(context, c);
        } else {
          context.go(AppRoutes.calendar);
        }
      case DoNowAction.confirm:
        context.go(AppRoutes.calendar);
      case DoNowAction.openApproval:
        context.go(AppRoutes.approvals);
      case DoNowAction.openSyncIssue:
        context.go(AppRoutes.syncAttention);
    }
  }

  String? _snapshotContactOfVisit(String visitId) {
    final DeskSnapshot? s = context.read<DeskCubit>().state.snapshot;
    for (final UnpaidVisit v in s?.unpaidVisits ?? const <UnpaidVisit>[]) {
      if (v.visitId == visitId) {
        return v.contactId;
      }
    }
    return null;
  }

  String? _targetDoctor(DeskSnapshot s) =>
      _selectedDoctor ?? (s.doctors.isEmpty ? null : s.doctors.first.id);

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.f2): _WalkInIntent(),
        SingleActivator(LogicalKeyboardKey.f3): _PhoneIntent(),
        SingleActivator(LogicalKeyboardKey.keyF, control: true): _SearchIntent(),
        SingleActivator(LogicalKeyboardKey.keyF, meta: true): _SearchIntent(),
        SingleActivator(LogicalKeyboardKey.enter): _NextInIntent(),
        SingleActivator(LogicalKeyboardKey.keyZ, control: true): _UndoIntent(),
        SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _UndoIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _WalkInIntent: CallbackAction<_WalkInIntent>(
            onInvoke: (_) {
              unawaited(
                showDeskWalkIn(context, doctorId: _targetDoctor(_cubit.state.snapshot ?? _empty)),
              );
              return null;
            },
          ),
          _PhoneIntent: CallbackAction<_PhoneIntent>(
            onInvoke: (_) {
              unawaited(
                showPhoneBooking(context, doctorId: _targetDoctor(_cubit.state.snapshot ?? _empty)),
              );
              return null;
            },
          ),
          _SearchIntent: CallbackAction<_SearchIntent>(
            onInvoke: (_) => context.go(AppRoutes.patients),
          ),
          _NextInIntent: CallbackAction<_NextInIntent>(
            onInvoke: (_) {
              final String? id = _targetDoctor(_cubit.state.snapshot ?? _empty);
              return id == null ? null : _cubit.nextIn(id);
            },
          ),
          _UndoIntent: CallbackAction<_UndoIntent>(onInvoke: (_) => _cubit.undo()),
        },
        child: Focus(
          autofocus: true,
          child: BlocConsumer<DeskCubit, DeskState>(
            listenWhen: (DeskState a, DeskState b) => a.noticeSeq != b.noticeSeq,
            listener: _onNotice,
            builder: _build,
          ),
        ),
      ),
    );
  }

  static final DeskSnapshot _empty = DeskSnapshot(
    now: DateTime.fromMillisecondsSinceEpoch(0),
    clinicMinute: 0,
  );

  Widget _build(BuildContext context, DeskState state) {
    final AppColors c = context.colors;
    final DeskSnapshot? s = state.snapshot;
    return Padding(
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _TopBar(
            branchName: widget.branchName,
            date: widget.clock.now(),
            syncSlot: widget.syncSlot,
            onWalkIn: () => showDeskWalkIn(context, doctorId: s == null ? null : _targetDoctor(s)),
            onPhone: () => showPhoneBooking(context, doctorId: s == null ? null : _targetDoctor(s)),
            onSearch: () => context.go(AppRoutes.patients),
          ),
          if (widget.offline)
            Padding(
              padding: const EdgeInsets.only(top: AppSizes.s8),
              child: Container(
                key: const ValueKey<String>('desk_offline'),
                padding: const EdgeInsets.all(AppSizes.s8),
                decoration: BoxDecoration(
                  color: c.warningSoft,
                  borderRadius: BorderRadius.circular(AppSizes.r8),
                ),
                child: Text(DeskStrings.deskOfflinePolicy.tr(), style: context.type.caption),
              ),
            ),
          const SizedBox(height: AppSizes.s12),
          Expanded(child: _body(context, state, s)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, DeskState state, DeskSnapshot? s) {
    if (state.failure != null && s == null) {
      return AppEmptyState(
        key: const ValueKey<String>('desk_failure'),
        icon: Icons.error_outline,
        title: DeskStrings.deskTitle.tr(),
      );
    }
    if (s == null) {
      return const _Skeleton();
    }
    if (s.doctors.isEmpty) {
      return AppEmptyState(
        key: const ValueKey<String>('desk_empty'),
        icon: Icons.meeting_room_outlined,
        title: DeskStrings.deskEmpty.tr(),
      );
    }
    final List<AppointmentEntity> arriving = arrivingNow(s.appts, s.clinicMinute);
    return ListView(
      children: <Widget>[
        Wrap(
          spacing: AppSizes.s12,
          runSpacing: AppSizes.s12,
          children: <Widget>[
            for (final DoctorLite d in s.doctors) SizedBox(width: 320, child: _card(s, state, d)),
          ],
        ),
        const SizedBox(height: AppSizes.s16),
        DoNowList(items: state.doNow, now: s.now, onAct: _act),
        const SizedBox(height: AppSizes.s16),
        if (arriving.isNotEmpty) ...<Widget>[
          ArrivingNow(items: arriving, onArrived: _arrived),
          const SizedBox(height: AppSizes.s16),
        ],
        DayStrip(appts: s.appts),
        const SizedBox(height: AppSizes.s16),
        _ToPay(rows: state.toPay, fmt: _fmt),
        if (_cash != null || widget.createGuide != null) ...<Widget>[
          const SizedBox(height: AppSizes.s16),
          DayPanel(
            clock: widget.clock,
            cash: _cash,
            createGuide: widget.createGuide,
            branchId: widget.branchId,
          ),
        ],
      ],
    );
  }

  Widget _card(DeskSnapshot s, DeskState state, DoctorLite d) {
    final List<TicketEntity> waiting = s.ticketsOf(d.id, TicketStatus.waiting);
    final TicketEntity? inRoom = s.inRoomOf(d.id);
    return GestureDetector(
      onTap: () => setState(() => _selectedDoctor = d.id),
      child: DoctorCard(
        doctorId: d.id,
        name: d.name,
        room: d.room,
        inRoomName: inRoom == null ? null : (inRoom.patientName ?? inRoom.ticketNo),
        nextTicketNo: waiting.isEmpty ? null : waiting.first.ticketNo,
        waiting: waiting.length,
        ready: s.signalOf(d.id) != null,
        openConflicts: s.conflicts.where((c) => c.doctorId == d.id).length,
        onOpenConflict: () => _openConflictOf(d.id),
        waitingForServices:
            d.workMode == 'doctor_records' && s.signalOf(d.id) == null && inRoom != null,
        onNextIn: () => _cubit.nextIn(d.id),
        onOut: () => _cubit.out(d.id),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.branchName,
    required this.date,
    required this.onWalkIn,
    required this.onPhone,
    required this.onSearch,
    this.syncSlot,
  });

  final String branchName;
  final DateTime date;
  final Widget? syncSlot;
  final VoidCallback onWalkIn;
  final VoidCallback onPhone;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          '${DeskStrings.deskTitle.tr()} · $branchName · ${DateFormat.yMMMEd(context.locale.toString()).format(date)}',
          style: context.type.title,
        ),
        ?syncSlot,
        AppButton(
          key: const ValueKey<String>('desk_walk_in'),
          label: DeskStrings.deskWalkIn.tr(),
          onPressed: onWalkIn,
        ),
        AppButton(
          key: const ValueKey<String>('desk_phone'),
          label: DeskStrings.deskPhoneBooking.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: onPhone,
        ),
        AppButton(
          key: const ValueKey<String>('desk_search'),
          label: DeskStrings.deskSearch.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: onSearch,
        ),
      ],
    );
  }
}

class _ToPay extends StatelessWidget {
  const _ToPay({required this.rows, required this.fmt});

  final List<ToPayRow> rows;
  final String Function(int minor) fmt;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const SizedBox.shrink(key: ValueKey<String>('desk_to_pay_empty'));
    }
    final AppColors c = context.colors;
    return AppCard(
      key: const ValueKey<String>('desk_to_pay'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(DeskStrings.deskToPay.tr(), style: context.type.label),
          for (final ToPayRow r in rows)
            Padding(
              padding: const EdgeInsets.only(top: AppSizes.s4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      r.patientName,
                      style: context.type.body.copyWith(color: c.textPrimary),
                    ),
                  ),
                  Text(
                    fmt(r.balance.toInt()),
                    style: context.type
                        .numeric(context.type.bodyStrong)
                        .copyWith(color: c.textPrimary),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Shown for a moment while local data loads.
class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Wrap(
      key: const ValueKey<String>('desk_skeleton'),
      spacing: AppSizes.s12,
      runSpacing: AppSizes.s12,
      children: <Widget>[
        for (int i = 0; i < 3; i++)
          Container(
            width: 320,
            height: 160,
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(AppSizes.r12),
            ),
          ),
      ],
    );
  }
}
