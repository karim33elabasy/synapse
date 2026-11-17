import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/queue_strings.dart';
import 'package:synapse/core/strings/visit_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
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
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_alert_strip.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/presentation/manager/queue_cubit.dart';
import 'package:synapse/features/queue/presentation/queue_factory.dart';
import 'package:synapse/features/queue/presentation/walk_in_sheet.dart';

enum QueueTab { arrivals, queue, done }

/// Opens the walk-in sheet from anywhere a [QueueFactory] is provided (Ctrl+Shift+W).
Future<TicketEntity?> openWalkInSheet(BuildContext context, {String? doctorId}) async {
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
  if (t != null && context.mounted) {
    AppToast.show(context, message: t.ticketNo, tone: AppTone.success);
  }
  return t;
}

/// The queue: arrivals, each doctor's queue, and today's done list (specs/004 ui-contract "Queue").
class QueueScreen extends StatefulWidget {
  const QueueScreen({this.canManage = true, super.key});

  final bool canManage;

  @override
  State<QueueScreen> createState() => _QueueScreenState();
}

class _QueueScreenState extends State<QueueScreen> {
  QueueTab _tab = QueueTab.arrivals;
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
    final bool ok = await _cubit.arrive(a);
    if (ok && context.mounted) {
      await promptArrivalMoney(context, contactId: a.contactId, appointmentId: a.id);
    }
  }

  Future<void> _walkIn(QueueState s) async {
    final TicketEntity? t = await openWalkInSheet(context, doctorId: s.doctorId);
    if (t != null && mounted) {
      _cubit.showArrival(t);
      // A walk-in pays when added, the same way a booked patient pays on arrival.
      await promptArrivalMoney(context, contactId: t.contactId, appointmentId: t.appointmentId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<QueueCubit, QueueState>(
      listenWhen: (QueueState a, QueueState b) => b.failure != null && a.failure != b.failure,
      listener: (BuildContext context, QueueState s) =>
          AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger),
      builder: (BuildContext context, QueueState s) {
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.enter, control: true): () {
              if (widget.canManage && s.doctorId != null) {
                unawaited(_cubit.callNext(s.doctorId!));
              }
            },
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppPageHeader(
                title: QueueStrings.title.tr(),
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
                      onPressed: s.busy ? null : () => unawaited(_arrive(context, a)),
                    )
                  : null,
            ),
      ],
    );
  }

  String _arrivalLine(AppointmentEntity a) => <String>[
    if (a.startsMin != null) clockText(a.startsMin!),
    ?a.doctorName,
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
      return AppEmptyState(icon: AppIcons.queue, title: QueueStrings.emptyQueue.tr());
    }
    final List<TicketEntity> waiting = s.waiting(id);
    final List<TicketEntity> called = s.called(id);
    final List<TicketEntity> inRoom = s.inRoom(id);
    return ListView(
      children: <Widget>[
        Row(
          spacing: AppSizes.s16,
          children: <Widget>[
            Expanded(
              child: AppSelect<DoctorEntity>(
                key: const ValueKey<String>('queue_doctor'),
                label: QueueStrings.doctor.tr(),
                items: doctors,
                // Each doctor's count, so patients in another doctor's queue are never out of sight.
                labelOf: (DoctorEntity d) {
                  final int n = s.liveCount(d.id);
                  return n == 0 ? d.displayName : '${d.displayName} ($n)';
                },
                value: doctors.where((DoctorEntity d) => d.id == id).firstOrNull,
                placeholder: QueueStrings.doctor.tr(),
                onChanged: (DoctorEntity d) => _cubit.chooseDoctor(d.id),
              ),
            ),
            if (widget.canManage)
              AppButton(
                key: const ValueKey<String>('call_next'),
                label: QueueStrings.callNext.tr(),
                size: AppButtonSize.lg,
                shortcutHint: 'Ctrl+Enter',
                onPressed: waiting.isEmpty || s.busy ? null : () => unawaited(_cubit.callNext(id)),
              ),
          ],
        ),
        const SizedBox(height: AppSizes.s16),
        _group(context, QueueStrings.groupCalled.tr(), <Widget>[
          for (final TicketEntity t in called)
            _row(context, t, null, <Widget>[
              _action(
                'in_room',
                t,
                QueueStrings.actionInRoom,
                () => _cubit.stage(t, TicketStage.inRoom),
              ),
              _action(
                'later',
                t,
                QueueStrings.actionCalledLater,
                () => _cubit.stage(t, TicketStage.calledLater),
              ),
              _action('left', t, QueueStrings.actionLeft, () => _cubit.stage(t, TicketStage.left)),
            ]),
        ]),
        _group(context, QueueStrings.groupInRoom.tr(), <Widget>[
          for (final TicketEntity t in inRoom)
            _row(context, t, null, <Widget>[
              _action('done', t, QueueStrings.actionDone, () => _cubit.stage(t, TicketStage.done)),
            ]),
        ]),
        _group(context, QueueStrings.groupWaiting.tr(), <Widget>[
          if (waiting.isEmpty) Text(QueueStrings.emptyQueue.tr(), style: context.type.caption),
          for (int i = 0; i < waiting.length; i++)
            _row(context, waiting[i], i + 1, <Widget>[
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
              _action(
                'in_room',
                waiting[i],
                QueueStrings.actionInRoom,
                () => _cubit.stage(waiting[i], TicketStage.inRoom),
              ),
            ]),
        ]),
      ],
    );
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

  Widget _row(BuildContext context, TicketEntity t, int? place, List<Widget> actions) {
    final String sub = <String>[
      if (t.bookingNo != null) '#${t.bookingNo}' else if (place != null) '#$place',
      QueueStrings.dueAt.tr(args: <String>[clockText(t.dueKey.floor())]),
    ].join(' · ');
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
      child: Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          SizedBox(
            width: AppSizes.s64,
            child: Text(t.ticketNo, style: context.type.title),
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
            title: '${t.ticketNo} · ${t.patientName ?? ''}',
            subtitle: Text(s.doctorName(t.doctorId), style: context.type.caption),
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
                AppStatusChip(
                  label:
                      (t.status == TicketStatus.left
                              ? QueueStrings.actionLeft
                              : BookingStrings.statusDone)
                          .tr(),
                  tone: t.status == TicketStatus.left ? AppTone.warning : AppTone.success,
                ),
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
                            m.movedByName ?? '',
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
