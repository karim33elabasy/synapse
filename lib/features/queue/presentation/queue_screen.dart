import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/queue_strings.dart';
import 'package:synapse/core/strings/visit_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/presentation/billing_actions.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/presentation/book_sheet.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/booking/presentation/widgets/reason_picker.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/covered_for_label.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_alert_strip.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';
import 'package:synapse/features/queue/domain/rules/step_history.dart';
import 'package:synapse/features/queue/presentation/manager/queue_cubit.dart';
import 'package:synapse/features/queue/presentation/queue_factory.dart';
import 'package:synapse/features/queue/presentation/queue_money.dart';
import 'package:synapse/features/queue/presentation/walk_in_sheet.dart';
import 'package:synapse/features/queue/presentation/widgets/call_bar.dart';
import 'package:synapse/features/queue/presentation/widgets/ticket_status.dart';
import 'package:synapse/features/queue/presentation/widgets/undo_step.dart';

enum QueueTab { arrivals, queue, done }

/// Adds a walk-in from anywhere a [QueueFactory] is provided: the Desk (F2), the Queue tab and the
/// shell (F4, Ctrl+Shift+W) all run this one flow. The sheet, then "Added Mona — A-12", then the
/// walk-in's money step ([money], the Desk injects its own for tests). [onAdded] runs before the
/// money step, so the new ticket shows at once.
Future<TicketEntity?> openWalkInSheet(
  BuildContext context, {
  String? doctorId,
  MoneyPrompt money = promptWalkInMoney,
  ValueChanged<TicketEntity>? onAdded,
}) async {
  final QueueFactory? f = readOptional<QueueFactory>(context);
  if (f == null || !f.canManage) {
    return null;
  }
  final TicketEntity? t = await showWalkInSheet(
    context,
    createCubit: f.createWalkInCubit,
    doctorId: doctorId,
    onNewPatient: newPatientCallback(context),
  );
  if (t == null || !context.mounted) {
    return t;
  }
  onAdded?.call(t);
  AppToast.show(
    context,
    message: DeskStrings.deskWalkInAdded.tr(args: <String>[t.patientName ?? '', t.ticketNo]),
    tone: AppTone.success,
  );
  // A walk-in pays when added, the same way a booked patient pays on arrival.
  await money(
    context,
    contactId: t.contactId,
    appointmentId: t.appointmentId,
    doctorId: t.doctorId,
  );
  return t;
}

/// The queue: arrivals, each doctor's queue, and today's done list (specs/004 ui-contract "Queue").
///
/// The Desk is reception's main screen; this is the detailed per-doctor view (moves, urgent, call
/// later, undo arrival). Both read the same line ([QueueLine]) and move the room through the same
/// writer with the same words, so whatever is done here shows on the Desk at once and the other way.
class QueueScreen extends StatefulWidget {
  const QueueScreen({
    this.canManage = true,
    this.initialTab = QueueTab.arrivals,
    this.completeBeforeArrival,
    super.key,
  });

  final bool canManage;

  /// A phone-booked patient whose details are still missing fills them in before arriving, as on
  /// the Desk. Returns false when the arrival must not go on (the form was closed). Null: no check.
  final Future<bool> Function(BuildContext context, String contactId)? completeBeforeArrival;

  /// The Queue tab opens from a Desk card on that doctor's line.
  final QueueTab initialTab;

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> {
  late QueueTab _tab = widget.initialTab;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  QueueCubit get _cubit => context.read<QueueCubit>();

  /// Arrival, then the money prompt (the fee at check-in, or what the patient already owes).
  Future<void> _arrive(BuildContext context, AppointmentEntity a) async {
    final Future<bool> Function(BuildContext, String)? complete = widget.completeBeforeArrival;
    if (complete != null && !await complete(context, a.contactId)) {
      return;
    }
    if (!context.mounted) {
      return;
    }
    final bool ok = await _cubit.arrive(a);
    if (ok && context.mounted) {
      await promptArrivalMoney(context, contactId: a.contactId, appointmentId: a.id);
    }
  }

  Future<void> _walkIn(QueueState s) =>
      openWalkInSheet(context, doctorId: s.doctorId, onAdded: _cubit.showArrival);

  /// The same toast and the same 5-second Undo as the Desk after a room change.
  void _onNotice(BuildContext context, QueueState s) {
    void undoable(String message) {
      if (s.undoToken != null) {
        AppToast.show(
          context,
          message: message.tr(),
          actionLabel: DeskStrings.deskUndo.tr(),
          onAction: () => unawaited(_cubit.undoRoom()),
        );
      }
    }

    switch (s.notice) {
      case QueueNotice.none:
        return;
      case QueueNotice.nextIn:
        undoable(DeskStrings.deskCallNext);
      case QueueNotice.wentIn:
        undoable(DeskStrings.deskWentIn);
      case QueueNotice.notHere:
        undoable(DeskStrings.deskNotHere);
      case QueueNotice.out:
        undoable(DeskStrings.deskMovedOut);
      case QueueNotice.left:
        undoable(DeskStrings.deskMarkedLeft);
      case QueueNotice.changed:
        AppToast.show(context, message: DeskStrings.deskAlreadyChanged.tr(), tone: AppTone.warning);
      case QueueNotice.queueEmpty:
        AppToast.show(context, message: DeskStrings.deskQueueEmpty.tr(), tone: AppTone.info);
      case QueueNotice.nothingToUndo:
        AppToast.show(context, message: DeskStrings.deskNothingToUndo.tr(), tone: AppTone.info);
      case QueueNotice.undone:
        AppToast.show(
          context,
          message: DeskStrings.deskUndone.tr(args: <String>[_cubit.lastUndoText]),
          tone: AppTone.success,
        );
      case QueueNotice.undoTooOld:
        AppToast.show(context, message: DeskStrings.deskUndoTooOld.tr(), tone: AppTone.info);
      case QueueNotice.undoChanged:
        AppToast.show(
          context,
          message: DeskStrings.deskUndoChanged.tr(args: <String>[_cubit.lastUndoText]),
          tone: AppTone.warning,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: <BlocListener<QueueCubit, QueueState>>[
        BlocListener<QueueCubit, QueueState>(
          listenWhen: (QueueState a, QueueState b) => a.noticeSeq != b.noticeSeq,
          listener: _onNotice,
        ),
        // The patient just called or sent in goes on the call bar, for reception to call aloud.
        BlocListener<QueueCubit, QueueState>(
          listenWhen: (QueueState a, QueueState b) => a.sentInSeq != b.sentInSeq,
          listener: (BuildContext context, QueueState s) {
            final SentIn? sent = s.sentIn;
            if (sent != null) {
              announceCall(context, sent.ticket, undoToken: sent.undoToken);
            }
          },
        ),
      ],
      child: _screen(context),
    );
  }

  /// "Not here" on the call bar: a called patient waits again (after the next one); a patient
  /// just sent in goes back while the Undo time lasts. After that the room step stands.
  Future<void> _notHere(PatientCall call) async {
    final TicketEntity? t = _cubit.state.tickets
        .where((TicketEntity x) => x.id == call.info.ticketId)
        .firstOrNull;
    final String name = call.info.patientName;
    void toast(String message, AppTone tone) {
      if (mounted) {
        AppToast.show(context, message: message, tone: tone);
      }
    }

    if (t?.status == TicketStatus.called) {
      // A failure shows through the screen's failure toast.
      await _notHereRow(t!);
      return;
    }
    if (t?.status == TicketStatus.inRoom && call.undoToken != null) {
      if (await _cubit.undoRoom(token: call.undoToken)) {
        toast(QueueStrings.callRoomPutBack.tr(), AppTone.info);
      }
      return;
    }
    if (t?.status == TicketStatus.inRoom) {
      toast(QueueStrings.callTooLate.tr(args: <String>[name]), AppTone.warning);
    }
  }

  Widget _screen(BuildContext context) {
    return BlocConsumer<QueueCubit, QueueState>(
      listenWhen: (QueueState a, QueueState b) => b.failure != null && a.failure != b.failure,
      listener: (BuildContext context, QueueState s) =>
          AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger),
      builder: (BuildContext context, QueueState s) {
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.enter, control: true): () {
              if (widget.canManage && s.doctorId != null && !s.isAway(s.doctorId!)) {
                unawaited(_cubit.nextIn(s.doctorId!));
              }
            },
            // The Desk's Undo key undoes the last room change here too.
            const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
                unawaited(_cubit.undoRoom()),
            const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () =>
                unawaited(_cubit.undoRoom()),
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppPageHeader(
                title: QueueStrings.title.tr(),
                help: QueueStrings.titleHelp.tr(),
                primaryAction: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    AppButton(
                      key: const ValueKey<String>('queue_moves'),
                      label: QueueStrings.changesToday.tr(args: <String>['${s.moves.length}']),
                      variant: AppButtonVariant.ghost,
                      onPressed: () => _showMoves(context, s.moves),
                    ),
                    if (widget.canManage)
                      AppButton(
                        key: const ValueKey<String>('queue_walk_in'),
                        label: QueueStrings.walkIn.tr(),
                        icon: AppIcons.add,
                        shortcutHint: 'Ctrl+Shift+W',
                        onPressed: () => unawaited(_walkIn(s)),
                      ),
                  ],
                ),
              ),
              if (widget.canManage) CallBarHost(onNotHere: _notHere) else const CallBarHost(),
              AppTabs<QueueTab>(
                value: _tab,
                onChanged: (QueueTab t) => setState(() => _tab = t),
                tabs: <AppTab<QueueTab>>[
                  AppTab<QueueTab>(value: QueueTab.arrivals, label: QueueStrings.tabArrivals.tr()),
                  AppTab<QueueTab>(value: QueueTab.queue, label: QueueStrings.tabQueue.tr()),
                  AppTab<QueueTab>(value: QueueTab.done, label: QueueStrings.tabDone.tr()),
                ],
              ),
              const SizedBox(height: AppSizes.s16),
              Expanded(
                child: !s.loaded
                    ? const AppSkeleton(rows: 4)
                    : switch (_tab) {
                        QueueTab.arrivals => _arrivals(context, s),
                        QueueTab.queue => _queue(context, s),
                        QueueTab.done => _done(context, s),
                      },
              ),
            ],
          ),
        );
      },
    );
  }

  // Arrivals ---------------------------------------------------------------------------------

  Widget _arrivals(BuildContext context, QueueState s) {
    final String q = SearchNormalizer.normalize(_query);
    // Phones are stored as +20 10…; a number typed the local way (010…) matches without its 0.
    String digits = SearchNormalizer.westernDigits(_query).replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    final List<AppointmentEntity> list = q.isEmpty
        ? s.arrivals
        : s.arrivals
              .where(
                (AppointmentEntity a) =>
                    SearchNormalizer.normalize(a.patientName ?? '').contains(q) ||
                    (digits.length >= 3 && (a.patientPhone ?? '').contains(digits)),
              )
              .toList();
    return ListView(
      children: <Widget>[
        if (s.lastArrival != null) ...<Widget>[
          _ticketCard(context, s.lastArrival!),
          const SizedBox(height: AppSizes.s16),
        ],
        AppTextField(
          key: const ValueKey<String>('arrivals_search'),
          controller: _search,
          placeholder: QueueStrings.searchArrivals.tr(),
          help: QueueStrings.arrivalsSearchHelp.tr(),
          prefixIcon: AppIcons.search,
          onChanged: (String v) => setState(() => _query = v),
        ),
        const SizedBox(height: AppSizes.s12),
        if (list.isEmpty)
          AppEmptyState(icon: AppIcons.queue, title: QueueStrings.noArrivals.tr())
        else
          for (final AppointmentEntity a in list)
            AppListTile(
              key: ValueKey<String>('arrival_${a.id}'),
              title: a.patientName ?? '',
              subtitle: Text(_arrivalLine(a), style: context.type.caption),
              onPressed: widget.canManage && !s.busy ? () => unawaited(_arrive(context, a)) : null,
              trailing: widget.canManage
                  ? AppButton(
                      key: ValueKey<String>('arrive_${a.id}'),
                      label: QueueStrings.arrived.tr(),
                      disabledReason: QueueStrings.busyReason.tr(),
                      onPressed: s.busy ? null : () => unawaited(_arrive(context, a)),
                    )
                  : null,
            ),
      ],
    );
  }

  String _arrivalLine(AppointmentEntity a) => <String>[
    if (a.startsMin != null) clockText(a.startsMin!),
    ?appointmentDoctorText(a),
    ?a.serviceName,
  ].join(' · ');

  Widget _ticketCard(BuildContext context, ArrivalResult r) {
    final AppColors c = context.colors;
    return AppCard(
      child: Row(
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(r.ticket.ticketNo, style: context.type.display.copyWith(color: c.primary)),
          Expanded(
            child: Text(
              QueueStrings.ticketLine.tr(
                args: <String>[
                  r.ticket.patientName ?? '',
                  r.ticket.ticketNo,
                  r.doctorName,
                  '${r.before}',
                ],
              ),
              style: context.type.subtitle,
            ),
          ),
          if (readBillingFactory(context) != null)
            AppButton(
              key: const ValueKey<String>('print_slip'),
              label: VisitStrings.printSlip.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => printVisitSlip(context, r.ticket.appointmentId),
            ),
          if (widget.canManage && r.ticket.status == TicketStatus.waiting)
            AppButton(
              key: const ValueKey<String>('undo_arrival'),
              label: QueueStrings.actionUndo.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () async {
                final PickedReason? reason = await pickReason(
                  context,
                  title: QueueStrings.reasonUndoTitle.tr(),
                  reasons: context.read<QueueCubit>().state.rules.cancelReasons,
                  list: 'cancel',
                );
                if (reason != null && await _cubit.undo(r.ticket, reason)) {
                  _cubit.clearLastArrival();
                }
              },
            ),
        ],
      ),
    );
  }

  // Queue ------------------------------------------------------------------------------------

  Widget _queue(BuildContext context, QueueState s) {
    final List<DoctorEntity> doctors = s.queueDoctors;
    final String? id = s.doctorId;
    if (doctors.isEmpty || id == null) {
      return AppEmptyState(icon: AppIcons.queue, title: DeskStrings.deskQueueEmpty.tr());
    }
    final List<TicketEntity> waiting = s.waiting(id);
    final List<TicketEntity> called = s.called(id);
    final List<TicketEntity> inRoom = s.inRoom(id);
    final bool canMoveRoom = called.isNotEmpty || waiting.isNotEmpty || inRoom.isNotEmpty;
    // Marked "Not available today" (or closed when the clinic stops it): nobody is called or sent in.
    final bool away = s.isAway(id);
    return ListView(
      children: <Widget>[
        if (away)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
            child: AppAlertStrip(
              key: const ValueKey<String>('queue_doctor_away'),
              message:
                  (s.isClosedStopped(id)
                          ? QueueStrings.doctorClosedStopped
                          : QueueStrings.doctorAway)
                      .tr(),
              tone: AppAlertTone.warning,
            ),
          ),
        Row(
          spacing: AppSizes.s16,
          children: <Widget>[
            Expanded(
              child: AppSelect<DoctorEntity>(
                key: const ValueKey<String>('queue_doctor'),
                label: QueueStrings.doctor.tr(),
                items: doctors,
                // Each doctor's line count, the same number as "waiting N" on the Desk card.
                labelOf: (DoctorEntity d) {
                  final int n = s.lineCount(d.id);
                  return n == 0 ? d.displayName : '${d.displayName} ($n)';
                },
                value: doctors.where((DoctorEntity d) => d.id == id).firstOrNull,
                placeholder: QueueStrings.doctor.tr(),
                onChanged: (DoctorEntity d) => _cubit.chooseDoctor(d.id),
              ),
            ),
            // The Desk card's own button: the patient inside goes out, the next one is called.
            if (widget.canManage && !away)
              AppButton(
                key: const ValueKey<String>('queue_next_in'),
                label: DeskStrings.deskCallNext.tr(),
                size: AppButtonSize.lg,
                shortcutHint: 'Ctrl+Enter',
                disabledReason: (canMoveRoom ? QueueStrings.busyReason : QueueStrings.nobodyWaiting)
                    .tr(),
                onPressed: !canMoveRoom || s.busy ? null : () => unawaited(_cubit.nextIn(id)),
              ),
          ],
        ),
        const SizedBox(height: AppSizes.s16),
        _group(context, DeskStrings.deskInRoom.tr(), <Widget>[
          for (final TicketEntity t in inRoom)
            _row(context, t, null, <Widget>[
              _action('out', t, DeskStrings.deskOut, () => _cubit.out(t)),
              _undo(t),
            ]),
        ]),
        _group(context, DeskStrings.deskStCalled.tr(), <Widget>[
          for (int i = 0; i < called.length; i++)
            _row(context, called[i], i + 1, <Widget>[
              if (!away)
                _action(
                  'in_room',
                  called[i],
                  DeskStrings.deskWentIn,
                  () => _cubit.sendIn(called[i]),
                ),
              _action('later', called[i], DeskStrings.deskNotHere, () => _notHereRow(called[i])),
              _action('left', called[i], DeskStrings.deskStLeft, () => _cubit.left(called[i])),
              _undo(called[i]),
            ]),
        ]),
        _group(context, DeskStrings.deskStWaiting.tr(), <Widget>[
          if (waiting.isEmpty) Text(DeskStrings.deskQueueEmpty.tr(), style: context.type.caption),
          for (int i = 0; i < waiting.length; i++)
            _row(context, waiting[i], called.length + i + 1, <Widget>[
              if (i > 0)
                _action('up', waiting[i], QueueStrings.actionMoveUp, () => _move(waiting[i], -1)),
              if (i < waiting.length - 1)
                _action(
                  'down',
                  waiting[i],
                  QueueStrings.actionMoveDown,
                  () => _move(waiting[i], 1),
                ),
              _action(
                'urgent',
                waiting[i],
                waiting[i].urgent ? QueueStrings.actionNotUrgent : QueueStrings.actionUrgent,
                () => _urgent(waiting[i]),
              ),
              if (!away)
                _action(
                  'in_room',
                  waiting[i],
                  DeskStrings.deskWentIn,
                  () => _cubit.sendIn(waiting[i]),
                ),
              _action('left', waiting[i], DeskStrings.deskStLeft, () => _cubit.left(waiting[i])),
              _undo(waiting[i]),
            ]),
        ]),
      ],
    );
  }

  /// "Not here ✗": back after the clinic's N and the next one called; the second time, one question.
  Future<bool> _notHereRow(TicketEntity t) async {
    final NotHereChoice? choice = await askNotHere(context, t);
    return choice != null && await _cubit.notHere(t, choice);
  }

  Future<bool> _move(TicketEntity t, int delta) async {
    final PickedReason? r = await pickReason(
      context,
      title: QueueStrings.reasonMoveTitle.tr(),
      reasons: _cubit.state.rules.moveReasons,
      list: 'move',
    );
    return r != null && await _cubit.moveBy(t, delta, r);
  }

  Future<bool> _urgent(TicketEntity t) async {
    if (t.urgent) {
      return _cubit.setUrgent(t, false, null);
    }
    final PickedReason? r = await pickReason(
      context,
      title: QueueStrings.reasonUrgentTitle.tr(),
      reasons: _cubit.state.rules.moveReasons,
      list: 'move',
    );
    return r != null && await _cubit.setUrgent(t, true, r);
  }

  /// "Undo last step" on [t], any time today (audited; money waits for its refund).
  Widget _undo(TicketEntity t) {
    if (!widget.canManage || !_cubit.canUndoStep) {
      return const SizedBox.shrink();
    }
    return AppIconButton(
      key: ValueKey<String>('undo_step_${t.id}'),
      icon: AppIcons.undo,
      tooltip: DeskStrings.deskUndoLast.tr(),
      onPressed: () => unawaited(
        confirmUndoStep(
          context,
          t: t,
          load: () => _cubit.lastStepOf(t.id),
          undo: (LastStep step) => _cubit.undoStep(t, step),
        ),
      ),
    );
  }

  Widget _action(String key, TicketEntity t, String label, Future<bool> Function() onPressed) {
    if (!widget.canManage) {
      return const SizedBox.shrink();
    }
    return AppButton(
      key: ValueKey<String>('${key}_${t.id}'),
      label: label.tr(),
      variant: AppButtonVariant.ghost,
      onPressed: () => unawaited(onPressed()),
    );
  }

  Widget _group(BuildContext context, String title, List<Widget> rows) {
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
      child: AppSection(
        title: title,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
      ),
    );
  }

  /// [turn] is the place in the line, counted as on the Desk (called patients first).
  Widget _row(BuildContext context, TicketEntity t, int? turn, List<Widget> actions) {
    final String sub = <String>[
      if (turn != null) DeskStrings.deskTurn.tr(args: <String>['$turn']),
      if (t.bookingNo != null) '#${t.bookingNo}',
      QueueStrings.dueAt.tr(args: <String>[clockText(t.dueKey.floor())]),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
      child: Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          SizedBox(
            width: AppSizes.s64,
            child: TicketNumberMark(ticket: t),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(t.patientName ?? '', style: context.type.bodyStrong),
                Text(sub, style: context.type.caption),
                if (t.alertKinds.isNotEmpty) PatientAlertBadge(kinds: t.alertKinds),
              ],
            ),
          ),
          if (t.urgent) AppStatusChip(label: QueueStrings.urgentMark.tr(), tone: AppTone.danger),
          if (t.lateReason == 'arrived_late')
            AppStatusChip(label: BookingStrings.bookingArrivedLate.tr(), tone: AppTone.warning),
          Wrap(spacing: AppSizes.s4, children: actions),
        ],
      ),
    );
  }

  // Done -------------------------------------------------------------------------------------

  Widget _done(BuildContext context, QueueState s) {
    final List<TicketEntity> done = s.finished;
    if (done.isEmpty) {
      return AppEmptyState(icon: AppIcons.checkCircle, title: QueueStrings.groupDone.tr());
    }
    return ListView(
      children: <Widget>[
        for (final TicketEntity t in done)
          AppListTile(
            key: ValueKey<String>('done_${t.id}'),
            title: ticketLabel(t),
            subtitle: CoveredForLabel(
              doctorName: s.doctorName(t.doctorId),
              coveredForName: t.coveredForName,
              style: context.type.caption,
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSizes.s8,
              children: <Widget>[
                if (t.status != TicketStatus.left &&
                    (readBillingFactory(context)?.canRecord ?? false))
                  AppButton(
                    key: ValueKey<String>('record_${t.id}'),
                    label: BillingStrings.recordVisitButton.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => openRecordVisit(
                      context,
                      contactId: t.contactId,
                      patientName: t.patientName ?? '',
                      doctorId: t.doctorId,
                      branchId: t.branchId,
                      appointmentId: t.appointmentId,
                    ),
                  ),
                TicketStatusChip(status: t.status),
                _undo(t),
              ],
            ),
          ),
      ],
    );
  }

  // Moves ------------------------------------------------------------------------------------

  void _showMoves(BuildContext context, List<QueueMoveEntity> moves) {
    final String lang = context.locale.languageCode;
    String action(QueueMoveAction a) => switch (a) {
      QueueMoveAction.move => QueueStrings.moveMove,
      QueueMoveAction.urgent => QueueStrings.moveUrgent,
      QueueMoveAction.notUrgent => QueueStrings.moveNotUrgent,
      QueueMoveAction.calledLater => QueueStrings.moveCalledLater,
      QueueMoveAction.undoArrival => QueueStrings.moveUndo,
      QueueMoveAction.called => QueueStrings.moveCalled,
      QueueMoveAction.wentIn => QueueStrings.moveWentIn,
      QueueMoveAction.done => QueueStrings.moveDone,
      QueueMoveAction.notHere => QueueStrings.moveNotHere,
      QueueMoveAction.left => QueueStrings.moveLeft,
      QueueMoveAction.doctorChanged => QueueStrings.moveDoctorChanged,
      QueueMoveAction.stepUndone => QueueStrings.moveStepUndone,
    }.tr();
    unawaited(
      showDialog<void>(
        context: context,
        barrierColor: context.colors.scrim,
        builder: (BuildContext dialog) => AppDialog(
          title: QueueStrings.movesTitle.tr(),
          body: moves.isEmpty
              ? Text(QueueStrings.noMoves.tr(), style: context.type.body)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    for (final QueueMoveEntity m in moves.take(50))
                      Text(
                        QueueStrings.moveRow.tr(
                          args: <String>[
                            DateFormat.Hm(lang).format(m.at.toLocal()),
                            '${m.ticketNo ?? ''} ${m.patientName ?? ''}',
                            <String>[action(m.action), ?m.reasonText].join(' — '),
                            memberNameLabel(m.movedByName ?? ''),
                          ],
                        ),
                        style: context.type.body,
                      ),
                  ],
                ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.back.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(dialog).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
