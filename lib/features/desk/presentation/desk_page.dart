import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/not_here_rule.dart';
import 'package:synapse/core/region/web_replies.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/queue_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/presentation/billing_actions.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/booking/presentation/widgets/reason_picker.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/call_items/presentation/call_item_text.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/domain/doctor_day.dart';
import 'package:synapse/features/desk/domain/duties_repository.dart';
import 'package:synapse/features/desk/domain/message_duties.dart';
import 'package:synapse/features/desk/domain/next_in.dart';
import 'package:synapse/features/desk/domain/to_pay.dart';
import 'package:synapse/features/desk/presentation/desk_money.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';
import 'package:synapse/features/desk/presentation/widgets/arriving_now.dart';
import 'package:synapse/features/desk/presentation/widgets/call_dialog.dart';
import 'package:synapse/features/desk/presentation/widgets/change_time_sheet.dart';
import 'package:synapse/features/desk/presentation/widgets/day_panel.dart';
import 'package:synapse/features/desk/presentation/widgets/day_strip.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_sheets.dart';
import 'package:synapse/features/desk/presentation/widgets/do_now_list.dart';
import 'package:synapse/features/desk/presentation/widgets/doctor_card.dart';
import 'package:synapse/features/desk/presentation/widgets/doctor_day_sheet.dart';
import 'package:synapse/features/desk/presentation/widgets/message_outcome_dialog.dart';
import 'package:synapse/features/desk/presentation/widgets/to_pay_block.dart';
import 'package:synapse/features/desk/presentation/widgets/web_reply_sheet.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/day_status_look.dart';
import 'package:synapse/features/doctor_pay/presentation/desk_doctor_pay.dart';
import 'package:synapse/features/expenses/presentation/quick_expense_sheet.dart';
import 'package:synapse/features/guide/presentation/manager/next_steps_cubit.dart';
import 'package:synapse/features/guide/presentation/next_steps_host.dart';
import 'package:synapse/features/inbox/presentation/widgets/manual_send_dialog.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';
import 'package:synapse/features/queue/domain/rules/step_history.dart';
import 'package:synapse/features/queue/presentation/queue_screen.dart';
import 'package:synapse/features/queue/presentation/widgets/call_bar.dart';
import 'package:synapse/features/queue/presentation/widgets/undo_step.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';

class _NextStepsIntent extends Intent {
  const _NextStepsIntent();
}

/// specs/014: F8 records an expense from this PC's drawer.
class _ExpenseIntent extends Intent {
  const _ExpenseIntent();
}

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

/// The Desk: every daily action of reception on one screen, one or two clicks each.
///
/// Top: Walk-in, Phone booking, Find patient. Then one card per doctor (who is in, who is next,
/// "Next in" / "Out"). Then what to do now and who is arriving, beside who has to pay and the day's
/// money. Nothing here opens another screen: calls, check-in, checkout and collecting all happen in
/// a dialog or a side sheet over the Desk. Works offline: it only reads local data.
class DeskPage extends StatefulWidget {
  const DeskPage({
    required this.clock,
    required this.branchName,
    this.loadPatient,
    this.syncSlot,
    this.offline = false,
    this.openConflict,
    this.createNextSteps,
    this.branchId,
    this.onArrivalMoney = promptArrivalMoney,
    this.onWalkInMoney = promptWalkInMoney,
    this.onSettle = settleToPay,
    this.cancelReasons,
    this.offerWebReply,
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

  /// "Next steps" (specs/013): the guided steps engine; tests that leave it out see the plain
  /// "Do now" list.
  final NextStepsCubit Function()? createNextSteps;
  final String? branchId;

  /// After "Arrived": a phone booking pays when the patient reaches the clinic.
  final DeskMoneyPrompt onArrivalMoney;

  /// After a walk-in is added: a walk-in pays when added.
  final DeskMoneyPrompt onWalkInMoney;

  /// One click on a "To pay" row: checkout or collect, in place.
  final DeskSettle onSettle;

  /// The clinic's reasons for cancelling a booking (the cancel rule asks for one).
  final List<Reason> Function()? cancelReasons;

  /// After a website request is confirmed or declined: the ready WhatsApp message to send (specs/031 C). Null in
  /// tests: nothing is offered.
  final Future<void> Function(BuildContext context, WebReplyRequest request)? offerWebReply;

  @override
  State<DeskPage> createState() => _DeskPageState();
}

class _DeskPageState extends State<DeskPage> {
  String? _selectedDoctor;

  /// "Next steps" as one focus group, so F7 lands on its first button.
  final FocusScopeNode _nextStepsFocus = FocusScopeNode(debugLabel: 'next_steps');

  @override
  void dispose() {
    _nextStepsFocus.dispose();
    super.dispose();
  }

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

  String _fmt(num minor) =>
      '${MoneyFormat.amount(Money(minor.toInt(), _currency))} ${_currency.code}';

  void _onNotice(BuildContext context, DeskState s) {
    switch (s.notice) {
      case DeskNotice.none:
        return;
      case DeskNotice.done || DeskNotice.outDone:
        if (s.undoToken != null) {
          AppToast.show(
            context,
            message:
                (s.notice == DeskNotice.outDone ? DeskStrings.deskMovedOut : DeskStrings.deskNextIn)
                    .tr(),
            actionLabel: DeskStrings.deskUndo.tr(),
            onAction: _cubit.undo,
          );
        }
      case DeskNotice.called || DeskNotice.wentIn:
        final String who = s.noticeSubject ?? '';
        AppToast.show(
          context,
          message:
              (s.notice == DeskNotice.called
                      ? DeskStrings.deskCalledToast
                      : DeskStrings.deskWentInToast)
                  .tr(args: <String>[who]),
          actionLabel: s.undoToken == null ? null : DeskStrings.deskUndo.tr(),
          onAction: s.undoToken == null ? null : _cubit.undo,
        );
      case DeskNotice.changed:
        AppToast.show(context, message: DeskStrings.deskAlreadyChanged.tr(), tone: AppTone.warning);
      case DeskNotice.queueEmpty:
        AppToast.show(context, message: DeskStrings.deskQueueEmpty.tr(), tone: AppTone.info);
      case DeskNotice.nothingToUndo:
        AppToast.show(context, message: DeskStrings.deskNothingToUndo.tr(), tone: AppTone.info);
      case DeskNotice.undone:
        AppToast.show(
          context,
          message: DeskStrings.deskUndone.tr(args: <String>[s.noticeSubject ?? '']),
          tone: AppTone.success,
        );
      case DeskNotice.undoTooOld:
        AppToast.show(context, message: DeskStrings.deskUndoTooOld.tr(), tone: AppTone.info);
      case DeskNotice.undoChanged:
        AppToast.show(
          context,
          message: DeskStrings.deskUndoChanged.tr(args: <String>[s.noticeSubject ?? '']),
          tone: AppTone.warning,
        );
      case DeskNotice.pastClosed:
        AppToast.show(
          context,
          message: DeskStrings.deskPastClosed.counted((int.tryParse(s.noticeSubject ?? '') ?? 0)),
          tone: AppTone.info,
        );
    }
  }

  /// "Undo last step" on a patient of a card, any time today (wrong patient marked arrived, called
  /// by mistake, marked done too early…).
  Future<void> _undoStep(TicketEntity t) => confirmUndoStep(
    context,
    t: t,
    load: () => _cubit.lastStepOf(t.id),
    undo: (LastStep step) async {
      final bool ok = await _cubit.undoStep(t.id, step);
      if (!ok && mounted) {
        _failed();
      }
      return ok;
    },
  );

  /// "Not here ✗" on a called patient (card or call bar): back after the clinic's N and the next
  /// one called; the second time, one question first.
  Future<void> _notHereTicket(TicketEntity t) async {
    final NotHereChoice? choice = await askNotHere(context, t);
    if (choice == null || !mounted) {
      return;
    }
    final String? token = await _cubit.notHere(t.id, choice: choice);
    if (!mounted) {
      return;
    }
    if (token == null) {
      if (_cubit.state.failure != null) {
        _failed();
      }
      return;
    }
    showNotHereDone(
      context,
      t,
      choice,
      _cubit.state.snapshot?.notHereAfter ?? NotHereRule.recommended,
      onUndo: token.isEmpty ? null : () => unawaited(_cubit.undo(token: token)),
    );
  }

  /// "Not here" on the call bar: a called patient waits again (after the next one); a patient
  /// just sent in goes back while the Undo time lasts. After that the room step stands.
  Future<void> _notHere(PatientCall call) async {
    final TicketEntity? t = _cubit.state.snapshot?.tickets
        .where((TicketEntity x) => x.id == call.info.ticketId)
        .firstOrNull;
    final String name = call.info.patientName;
    if (t?.status == TicketStatus.called) {
      await _notHereTicket(t!);
      return;
    }
    if (t?.status == TicketStatus.inRoom && call.undoToken != null) {
      // A failed Undo shows "already changed" through the cubit's own notice.
      if (await _cubit.undo(token: call.undoToken)) {
        _toast(QueueStrings.callRoomPutBack.tr(), AppTone.info);
      }
      return;
    }
    if (t?.status == TicketStatus.inRoom) {
      _toast(QueueStrings.callTooLate.tr(args: <String>[name]), AppTone.warning);
    }
  }

  void _toast(String message, AppTone tone) {
    if (mounted) {
      AppToast.show(context, message: message, tone: tone);
    }
  }

  void _failed() {
    final String? key = _cubit.state.failure?.messageKey;
    AppToast.show(
      context,
      message: (key ?? DeskStrings.deskActionFailed).tr(),
      tone: AppTone.danger,
    );
  }

  // ---- arrival: check in, then the money --------------------------------------------------

  /// "Arrived" from any list of the Desk. A phone booking pays when the patient arrives, so the
  /// money prompt follows a successful check-in at once.
  Future<void> _arrived(AppointmentEntity a) async {
    ArrivedOutcome o = await _cubit.arrived(a.id);
    if (o == ArrivedOutcome.needsProfile && mounted) {
      if (!await _completeProfile(a.contactId) || !mounted) {
        return;
      }
      o = await _cubit.arrived(a.id);
    }
    if (!mounted) {
      return;
    }
    if (o == ArrivedOutcome.arrived) {
      await widget.onArrivalMoney(context, contactId: a.contactId, appointmentId: a.id);
    } else if (o == ArrivedOutcome.failed) {
      _failed();
    }
  }

  /// The patient's details, completed in a sheet over the Desk. True when saved.
  Future<bool> _completeProfile(String contactId) async {
    final PatientEntity? p = await widget.loadPatient?.call(contactId);
    if (p == null || !mounted) {
      return false;
    }
    return showCompleteOnArrival(context, patient: p, clock: widget.clock);
  }

  /// The one walk-in flow of the app (the Queue tab and F4 run it too): the sheet, "Added", then
  /// the walk-in's money step.
  Future<void> _walkIn() =>
      openWalkInSheet(context, doctorId: _target, money: widget.onWalkInMoney);

  Future<void> _phone() => showPhoneBooking(context, doctorId: _target);

  // ---- the phone call ----------------------------------------------------------------------

  /// Today's appointment with [id], or tomorrow's unconfirmed one (second value true).
  (AppointmentEntity, bool)? _apptOf(String id) {
    final DeskSnapshot? s = _cubit.state.snapshot;
    for (final AppointmentEntity a in s?.appts ?? const <AppointmentEntity>[]) {
      if (a.id == id) {
        return (a, false);
      }
    }
    for (final AppointmentEntity a in s?.tomorrowAppts ?? const <AppointmentEntity>[]) {
      if (a.id == id) {
        return (a, true);
      }
    }
    return null;
  }

  Future<void> _call(AppointmentEntity a, {required bool tomorrow}) async {
    final CallOutcome? o = await showCallDialog(
      context,
      appointment: a,
      tomorrow: tomorrow,
      canChangeTime: _cubit.canChangeTime,
      canCancel: _cubit.canCancel,
    );
    if (o == null || !mounted) {
      return;
    }
    switch (o) {
      case CallOutcome.coming:
        // Tomorrow's booking is now confirmed; a late patient of today is simply on the way.
        if (tomorrow) {
          await _said(
            _cubit.confirmCall(a, ConfirmOutcome.confirmed),
            DeskStrings.deskCallConfirmed,
          );
        }
      case CallOutcome.noAnswer:
        if (tomorrow) {
          await _cubit.confirmCall(a, ConfirmOutcome.noAnswer);
        }
      case CallOutcome.changeTime:
        if (await showChangeTime(context, cubit: _cubit, appointment: a) && mounted) {
          AppToast.show(context, message: DeskStrings.deskChangeDone.tr(), tone: AppTone.success);
        }
      case CallOutcome.cancel:
        final PickedReason? r = await pickReason(
          context,
          title: DeskStrings.deskCallCancelWhy.tr(),
          reasons: widget.cancelReasons?.call() ?? const <Reason>[],
          list: 'cancel',
        );
        if (r != null && mounted) {
          await _said(_cubit.cancel(a, r), DeskStrings.deskCallCancelled);
        }
      case CallOutcome.openFile:
        await context.push(AppRoutes.patient(a.contactId));
    }
  }

  /// Says [done] when [work] succeeded, or why it did not.
  Future<void> _said(Future<bool> work, String done) async {
    final bool ok = await work;
    if (!mounted) {
      return;
    }
    if (ok) {
      AppToast.show(context, message: done.tr(), tone: AppTone.success);
    } else {
      _failed();
    }
  }

  // ---- lists -------------------------------------------------------------------------------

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

  Future<void> _settle(ToPayRow row) =>
      widget.onSettle(context, row, widget.branchId ?? _cubit.branchId);

  Future<void> _openDay(String doctorId) {
    setState(() => _selectedDoctor = doctorId);
    return showDoctorDay(
      context,
      cubit: _cubit,
      doctorId: doctorId,
      onArrived: (AppointmentEntity a) => unawaited(_arrived(a)),
    );
  }

  /// The one action of a "Do now" row. Everything opens over the Desk; nothing navigates away
  /// except the three rare items that live on their own screen (approvals, sync, calendar).
  Future<void> _act(DoNowItem item) async {
    if (item.kind == DoNowKind.task) {
      return _markTask(item, TaskStatus.done);
    }
    if (item.kind == DoNowKind.reminderCall) {
      return _reminderCall(item);
    }
    if (item.kind == DoNowKind.changeCall) {
      return _changeCall(item);
    }
    if (item.action == DoNowAction.openAbsence || item.action == DoNowAction.openCalls) {
      // specs/011 R16: the absence's list, or its call list on top of it.
      await context.push(
        AppRoutes.doctorAbsenceOf(item.subjectId, calls: item.action == DoNowAction.openCalls),
      );
      return;
    }
    if (_isMessageLine(item)) {
      return _messageAct(item);
    }
    final DoNowItem? open = await _cubit.act(item);
    if (open == null || !mounted) {
      return;
    }
    switch (open.action) {
      case DoNowAction.nextIn || DoNowAction.doctorArrived:
        return;
      case DoNowAction.arrived:
        final AppointmentEntity? a = _apptOf(open.subjectId)?.$1;
        if (a != null) {
          await _arrived(a);
        }
      case DoNowAction.completeProfile:
        await _completeProfile(open.subjectId);
      case DoNowAction.call:
        final (AppointmentEntity, bool)? found = _apptOf(open.subjectId);
        if (found != null) {
          await _call(found.$1, tomorrow: found.$2);
        }
      case DoNowAction.seeQueue:
        final String? doctorId = open.doctorId;
        if (doctorId != null) {
          await _openDay(doctorId);
        }
      case DoNowAction.collect || DoNowAction.checkout:
        for (final ToPayRow r in _cubit.state.toPay) {
          if (r.key == open.subjectId) {
            await _settle(r);
            return;
          }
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
      case DoNowAction.openReview:
        context.go(AppRoutes.review);
      case DoNowAction.taskDone:
        await _markTask(open, TaskStatus.done);
      case DoNowAction.finishMoney ||
          DoNowAction.openAbsence ||
          DoNowAction.openCalls ||
          DoNowAction.openConversation ||
          DoNowAction.callDone ||
          DoNowAction.confirmNumber ||
          DoNowAction.openProfile ||
          DoNowAction.sendByHand ||
          DoNowAction.flowCallDone ||
          DoNowAction.webRequestBook ||
          DoNowAction.webRequestConfirm:
        return;
    }
  }

  // ---- message lines (specs/016 US5, US6) ----------------------------------------------------

  static bool _isMessageLine(DoNowItem i) => switch (i.kind) {
    DoNowKind.reply ||
    DoNowKind.hotLead ||
    DoNowKind.confirmNumber ||
    DoNowKind.windowClosing ||
    DoNowKind.updateNumber ||
    DoNowKind.sendByHand ||
    DoNowKind.flowCall ||
    DoNowKind.webRequest ||
    DoNowKind.checkRating => true,
    _ => false,
  };

  /// A toast for an online step: done, or why not ("needs the internet" is information).
  void _told(Failure? f, String done) {
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      message: f == null ? done.tr() : f.messageKey.tr(),
      tone: f == null
          ? AppTone.success
          : (f is NeedsInternetFailure ? AppTone.info : AppTone.danger),
    );
  }

  void _openConversation(DoNowItem item) {
    final String? id = _cubit.conversationOf(item);
    if (id != null) {
      context.go(AppRoutes.inboxOf(id));
    } else if (item.kind == DoNowKind.hotLead) {
      context.go(AppRoutes.patient(item.subjectId));
    }
  }

  /// The main button of a message line: open the conversation or the profile, "Call done…",
  /// "Yes" (the number is theirs) or "Open in WhatsApp".
  Future<void> _messageAct(DoNowItem item) async {
    switch (item.action) {
      case DoNowAction.callDone || DoNowAction.flowCallDone:
        await _askOutcome(item, who: item.label);
      case DoNowAction.webRequestBook:
        _bookWebRequest(item);
      case DoNowAction.webRequestConfirm:
        await _confirmHeldRequest(item);
      case DoNowAction.confirmNumber:
        _told(await _cubit.answerNumber(item, yes: true), InboxStrings.boardAnswerSaved);
      case DoNowAction.openProfile:
        context.go(AppRoutes.patient(item.subjectId));
      case DoNowAction.sendByHand:
        final Failure? f = await _cubit.openManual(item);
        if (!mounted) {
          return;
        }
        if (f != null) {
          _told(f, '');
          return;
        }
        await showManualDidSendDialog(
          context,
          messageId: item.subjectId,
          finish: _cubit.finishManual,
        );
      default:
        _openConversation(item);
    }
  }

  /// "How did the call go?" and keeps the answer (on the person's timeline, or on the flow's or website's task).
  Future<void> _askOutcome(DoNowItem item, {String? who}) async {
    final ({MessageOutcome outcome, String? note})? picked = await showMessageOutcomeDialog(
      context,
      who: who,
    );
    if (picked == null || !mounted) {
      return;
    }
    final ({bool recorded, Failure? effect}) r = await _cubit.recordOutcome(
      item,
      picked.outcome,
      note: picked.note,
    );
    if (!mounted) {
      return;
    }
    if (!r.recorded) {
      _told(r.effect ?? const Failure(errorMessage: 'outcome', messageKey: 'errors.generic'), '');
    } else if (r.effect is NeedsInternetFailure) {
      AppToast.show(
        context,
        message: InboxStrings.boardOutcomeNeedsInternet.tr(),
        tone: AppTone.info,
      );
    } else {
      _told(r.effect, InboxStrings.boardOutcomeSaved);
    }
  }

  /// specs/031 C: the WhatsApp reply after Confirm / Decline, to the number's primary owner naming the patient.
  void _offerReply(WebRequestDuty? w, WebReplyKind kind, {String? appointmentId, String? reason}) {
    final Future<void> Function(BuildContext, WebReplyRequest)? offer = widget.offerWebReply;
    if (offer == null || w == null || (w.phone ?? '').isEmpty || !mounted) {
      return;
    }
    unawaited(
      offer(
        context,
        WebReplyRequest(
          kind: kind,
          contactId: w.contactId,
          phone: w.phone!,
          recipient: w.forOther && (w.ownerName ?? '').isNotEmpty ? w.ownerName! : w.name,
          patient: w.name,
          appointmentId: appointmentId ?? w.heldId,
          heldDate: w.heldDate,
          heldTime: w.heldStarts,
          doctorName: w.doctorName,
          reason: reason,
        ),
      ),
    );
  }

  /// «طلب من الموقع» · confirm: the Book sheet opens for this person with the doctor and day they asked for; once
  /// the booking is saved the request is closed as booked (specs/024).
  void _bookWebRequest(DoNowItem item) {
    final WebRequestDuty? w = _cubit.webRequestOf(item);
    if (w == null) {
      return;
    }
    final DateTime now = widget.clock.now();
    final DateTime? wished = DateTime.tryParse(w.day ?? '');
    final bool future =
        wished != null &&
        !DateTime(
          wished.year,
          wished.month,
          wished.day,
        ).isBefore(DateTime(now.year, now.month, now.day));
    unawaited(
      openBookSheet(
        context,
        patient: PatientSummaryEntity(
          id: w.contactId,
          code: '',
          fullName: w.name,
          phone: w.phone ?? '',
          updatedAt: now,
        ),
        doctorId: w.doctorId,
        day: future ? wished : null,
        source: AppointmentSource.website,
        onBooked: (String id) {
          unawaited(_cubit.recordOutcome(item, MessageOutcome.booked));
          _offerReply(w, WebReplyKind.confirmed, appointmentId: id);
        },
      ),
    );
  }

  /// «طلب من الموقع» that holds a place · confirm: the request is closed as booked (offline too); the server
  /// then turns the held place into a normal booking (specs/024 FR-034a).
  Future<void> _confirmHeldRequest(DoNowItem item) async {
    final WebRequestDuty? w = _cubit.webRequestOf(item);
    final ({bool recorded, Failure? effect}) r = await _cubit.recordOutcome(
      item,
      MessageOutcome.booked,
    );
    if (mounted) {
      _told(
        r.recorded
            ? null
            : r.effect ?? const Failure(errorMessage: 'outcome', messageKey: 'errors.generic'),
        InboxStrings.boardOutcomeSaved,
      );
      if (r.recorded) {
        _offerReply(w, WebReplyKind.confirmed);
      }
    }
  }

  /// «طلب من الموقع» · decline: a reason of at least three characters is kept on the request.
  Future<void> _declineWebRequest(DoNowItem item) async {
    final String? reason = await showAppReasonDialog(
      context,
      title: DeskStrings.deskWebRequestDeclineTitle.tr(),
      body: item.label,
      presets: const <String>[],
      confirmLabel: DeskStrings.deskWebRequestDecline.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      typedLabel: DeskStrings.deskWebRequestReason.tr(),
    );
    if (reason == null || reason.trim().length < 3 || !mounted) {
      return;
    }
    final WebRequestDuty? w = _cubit.webRequestOf(item);
    final ({bool recorded, Failure? effect}) r = await _cubit.recordOutcome(
      item,
      MessageOutcome.declined,
      note: reason,
    );
    if (mounted) {
      _told(
        r.recorded
            ? null
            : r.effect ?? const Failure(errorMessage: 'outcome', messageKey: 'errors.generic'),
        InboxStrings.boardOutcomeSaved,
      );
      if (r.recorded) {
        _offerReply(w, WebReplyKind.declined, reason: reason.trim());
      }
    }
  }

  /// «طلب من الموقع» · call: the number is shown with the outcome sheet, then the answer is kept.
  Future<void> _callWebRequest(DoNowItem item) {
    final WebRequestDuty? w = _cubit.webRequestOf(item);
    return _askOutcome(
      item,
      who: <String>[item.label ?? '', if ((w?.phone ?? '').isNotEmpty) w!.phone!].join(' · '),
    );
  }

  /// The second button of a message line: "Open" (a hot lead), "No" (not their number), "Has no
  /// WhatsApp" (update number).
  Future<void> _alt(DoNowItem item) async {
    switch (item.kind) {
      case DoNowKind.hotLead:
        _openConversation(item);
      case DoNowKind.confirmNumber:
        _told(await _cubit.answerNumber(item, yes: false), InboxStrings.boardAnswerSaved);
      case DoNowKind.updateNumber:
        _told(await _cubit.confirmNoWhatsapp(item), InboxStrings.whatsappSaved);
      case DoNowKind.flowCall:
        final String? contact = _cubit.flowCallContact(item);
        if (contact != null) {
          context.go(AppRoutes.patient(contact));
        }
      case DoNowKind.webRequest:
        await _declineWebRequest(item);
      case DoNowKind.checkRating:
        _told(await _cubit.ratingLooksRight(item), AutomationStrings.ratingCheckedSaved);
      case DoNowKind.doctorArrival:
        // «هيتأخر / مش جاي…»: the doctor's day, where reception records the late start or the absence.
        final String? doctorId = item.doctorId;
        if (doctorId != null) {
          await _openDay(doctorId);
        }
      default:
        return;
    }
  }

  // ---- tasks and reminder calls --------------------------------------------------------------

  /// "Done", or "Problem…" with what happened (a short note is required).
  Future<void> _markTask(DoNowItem item, TaskStatus status) async {
    String? note;
    if (status == TaskStatus.problem) {
      note = await showAppReasonDialog(
        context,
        title: TaskStrings.deskProblemTitle.tr(),
        body: item.label,
        presets: const <String>[],
        confirmLabel: TaskStrings.save.tr(),
        cancelLabel: TaskStrings.deskCancel.tr(),
        typedLabel: TaskStrings.deskProblemLabel.tr(),
      );
      if (note == null || !mounted) {
        return;
      }
    }
    await _said(
      _cubit.markTask(item, status, note: note),
      status == TaskStatus.done ? TaskStrings.deskMarkedDone : TaskStrings.deskMarkedProblem,
    );
  }

  /// A reminder call: the same call dialog, and what came of it is kept so no PC calls again.
  Future<void> _reminderCall(DoNowItem item) async {
    final (AppointmentEntity, String)? found = _cubit.reminderOf(item);
    if (found == null) {
      return;
    }
    final AppointmentEntity a = found.$1;
    final bool after = found.$2.startsWith('after_');
    final TextEditingController note = TextEditingController();
    final CallOutcome? o = await showCallDialog(
      context,
      appointment: a,
      dayLabel: item.date == null
          ? null
          : AppFormat.weekdayDate(
              DateTime.tryParse(item.date!) ?? widget.clock.now(),
              context.locale.languageCode,
            ),
      reason:
          item.detail ??
          (after ? TaskStrings.callAfterDefault : TaskStrings.callBeforeDefault).tr(),
      afterVisit: after,
      canChangeTime: _cubit.canChangeTime,
      canCancel: _cubit.canCancel,
      note: note,
    );
    final String text = note.text;
    note.dispose();
    if (o == null || !mounted) {
      return;
    }
    switch (o) {
      case CallOutcome.coming:
        if (!after && a.confirmState != ConfirmState.confirmed) {
          await _cubit.confirmCall(a, ConfirmOutcome.confirmed);
        }
        await _said(_cubit.recordReminderCall(item, 'reached', note: text), TaskStrings.callSaved);
      case CallOutcome.noAnswer:
        if (!after) {
          await _cubit.confirmCall(a, ConfirmOutcome.noAnswer);
        }
        await _said(
          _cubit.recordReminderCall(item, 'no_answer', note: text),
          TaskStrings.callSaved,
        );
      case CallOutcome.changeTime:
        if (await showChangeTime(context, cubit: _cubit, appointment: a) && mounted) {
          await _said(
            _cubit.recordReminderCall(item, 'changed', note: text),
            DeskStrings.deskChangeDone,
          );
        }
      case CallOutcome.cancel:
        final PickedReason? r = await pickReason(
          context,
          title: DeskStrings.deskCallCancelWhy.tr(),
          reasons: widget.cancelReasons?.call() ?? const <Reason>[],
          list: 'cancel',
        );
        if (r != null && mounted && await _cubit.cancel(a, r)) {
          await _said(
            _cubit.recordReminderCall(item, 'cancelled', note: text),
            DeskStrings.deskCallCancelled,
          );
        } else if (r != null && mounted) {
          _failed();
        }
      case CallOutcome.openFile:
        await context.push(AppRoutes.patient(a.contactId));
    }
  }

  /// Tell a patient what changed (the doctor is not available): "Told" or "No answer", kept on
  /// every PC so nobody phones twice.
  Future<void> _changeCall(DoNowItem item) async {
    final CallItem? c = _cubit.callItemOf(item);
    if (c == null) {
      return;
    }
    final TextEditingController note = TextEditingController();
    final CallOutcome? o = await showCallDialog(
      context,
      appointment: c.appointment,
      // The patient and where they are now on top; the booking as it was, smaller, under it.
      headline: callItemHeadline(context, c),
      was: callItemWas(
        context,
        c,
        today: ClinicTime.at(widget.clock.now(), ClinicTime.clinicZone).date,
      ),
      reason: callItemWhy(c),
      canChangeTime: false,
      canCancel: false,
      note: note,
      comingLabel: DoctorsStrings.dayTold.tr(),
    );
    final String text = note.text;
    note.dispose();
    if (o == null || !mounted) {
      return;
    }
    switch (o) {
      case CallOutcome.coming:
        await _said(
          _cubit.recordCallTry(item, CallTryOutcome.told, note: text),
          TaskStrings.callSaved,
        );
      case CallOutcome.noAnswer:
        await _said(
          _cubit.recordCallTry(item, CallTryOutcome.noAnswer, note: text),
          TaskStrings.callSaved,
        );
      case CallOutcome.openFile:
        await context.push(AppRoutes.patient(c.appointment.contactId));
      case CallOutcome.changeTime || CallOutcome.cancel:
        return;
    }
  }

  /// The doctor F2, F3 and Enter act on: the last card touched, or the first one.
  String? get _target {
    final DeskSnapshot? s = _cubit.state.snapshot;
    return _selectedDoctor ?? (s == null || s.doctors.isEmpty ? null : s.doctors.first.id);
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.f2): _WalkInIntent(),
        SingleActivator(LogicalKeyboardKey.f3): _PhoneIntent(),
        SingleActivator(LogicalKeyboardKey.f7): _NextStepsIntent(),
        SingleActivator(LogicalKeyboardKey.f8): _ExpenseIntent(),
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
              unawaited(_walkIn());
              return null;
            },
          ),
          _PhoneIntent: CallbackAction<_PhoneIntent>(
            onInvoke: (_) {
              unawaited(_phone());
              return null;
            },
          ),
          _SearchIntent: CallbackAction<_SearchIntent>(
            onInvoke: (_) => context.go(AppRoutes.patients),
          ),
          _NextInIntent: CallbackAction<_NextInIntent>(
            onInvoke: (_) {
              final String? id = _target;
              return id == null ? null : _cubit.nextIn(id);
            },
          ),
          _UndoIntent: CallbackAction<_UndoIntent>(onInvoke: (_) => _cubit.undo()),
          _ExpenseIntent: CallbackAction<_ExpenseIntent>(
            onInvoke: (_) {
              unawaited(showQuickExpenseSheet(context));
              return null;
            },
          ),
          // specs/013: F7 jumps to "Next steps" (its first button).
          _NextStepsIntent: CallbackAction<_NextStepsIntent>(
            onInvoke: (_) {
              _nextStepsFocus.requestFocus();
              _nextStepsFocus.nextFocus();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: MultiBlocListener(
            listeners: <BlocListener<DeskCubit, DeskState>>[
              // The patient just sent in goes on the call bar, for reception to call aloud.
              BlocListener<DeskCubit, DeskState>(
                listenWhen: (DeskState a, DeskState b) => a.sentInSeq != b.sentInSeq,
                listener: (BuildContext context, DeskState s) {
                  final SentIn? sent = s.sentIn;
                  if (sent != null) {
                    announceCall(context, sent.ticket, undoToken: sent.undoToken);
                  }
                },
              ),
            ],
            child: BlocConsumer<DeskCubit, DeskState>(
              listenWhen: (DeskState a, DeskState b) => a.noticeSeq != b.noticeSeq,
              listener: _onNotice,
              builder: _build,
            ),
          ),
        ),
      ),
    );
  }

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
            onWalkIn: () => unawaited(_walkIn()),
            onPhone: () => unawaited(_phone()),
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
                  borderRadius: BorderRadius.circular(AppSizes.rMd),
                ),
                child: Text(DeskStrings.deskOfflinePolicy.tr(), style: context.type.caption),
              ),
            ),
          const SizedBox(height: AppSizes.s12),
          CallBarHost(onNotHere: _notHere),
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
        // The empty desk said "open schedules" with nothing to tap (walkthrough).
        action: AppButton(
          key: const ValueKey<String>('desk_open_schedules'),
          label: DeskStrings.deskOpenSchedules.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => context.go(AppRoutes.doctors),
        ),
      );
    }
    final Map<String, String> doctorNames = <String, String>{
      for (final DoctorLite d in s.doctors) d.id: d.name,
    };
    final List<Widget> work = <Widget>[
      if (widget.createNextSteps != null)
        FocusScope(
          node: _nextStepsFocus,
          child: NextStepsHost(
            create: widget.createNextSteps!,
            now: s.now,
            onAttention: _act,
            onAlt: (DoNowItem i) => unawaited(_alt(i)),
            onCall: (DoNowItem i) => unawaited(_callWebRequest(i)),
            cash: _cash,
            branchId: widget.branchId,
            fmt: _fmt,
            onProblem: (DoNowItem i) => unawaited(_markTask(i, TaskStatus.problem)),
            doctorName: (String id) => doctorNames[id],
            changeText: (DoNowItem i) {
              final CallItem? c = _cubit.callItemOf(i);
              return c == null ? null : '${callItemWhy(c)} · ${callItemChange(context, c)}';
            },
          ),
        )
      else
        DoNowList(
          items: state.doNow,
          now: s.now,
          onAct: _act,
          onAlt: (DoNowItem i) => unawaited(_alt(i)),
          onCall: (DoNowItem i) => unawaited(_callWebRequest(i)),
          fmt: _fmt,
          upcoming: state.upcoming,
          onProblem: (DoNowItem i) => unawaited(_markTask(i, TaskStatus.problem)),
          doctorName: (String id) => doctorNames[id],
          changeText: (DoNowItem i) {
            final CallItem? c = _cubit.callItemOf(i);
            return c == null ? null : '${callItemWhy(c)} · ${callItemChange(context, c)}';
          },
        ),
      ArrivingNow(
        items: arrivingNow(s.appts, s.clinicMinute),
        clinicMinute: s.clinicMinute,
        onArrived: _arrived,
      ),
    ];
    final List<Widget> money = <Widget>[
      ToPayBlock(
        rows: state.toPay,
        now: s.now,
        fmt: _fmt,
        onSettle: _settle,
        doctorName: (String id) => doctorNames[id],
        onOlder: () => context.go(AppRoutes.notInvoiced),
      ),
      DayStrip(appts: s.appts),
      if (_cash != null) DayPanel(clock: widget.clock, cash: _cash, branchId: widget.branchId),
    ];
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        // Two columns on a PC and a tablet held wide; one column when it is held tall.
        final bool wide = box.maxWidth >= _twoColumnsFrom;
        // As many cards per row as fit at a readable width; one doctor fills a narrow screen.
        final int perRow = (box.maxWidth / _cardMinWidth).floor().clamp(1, s.doctors.length);
        final double cardWidth = (box.maxWidth - AppSizes.s12 * (perRow - 1)) / perRow;
        // Three named zones (reception feedback: "everything runs into everything"): the doctors,
        // the receptionist's work, and the money of the day.
        final Widget doctors = _Zone(
          key: const ValueKey<String>('desk_zone_doctors'),
          title: DeskStrings.deskZoneDoctors.tr(),
          icon: AppIcons.doctors,
          // What each doctor is due and today's shift marks, read once for every card (specs/015).
          child: DoctorDuesScope(
            child: Wrap(
              spacing: AppSizes.s12,
              runSpacing: AppSizes.s12,
              children: <Widget>[
                for (final DoctorLite d in s.doctors)
                  SizedBox(
                    width: cardWidth.clamp(0, _cardMaxWidth).toDouble(),
                    child: _card(s, state, d),
                  ),
              ],
            ),
          ),
        );
        final Widget workZone = _Zone(
          key: const ValueKey<String>('desk_zone_work'),
          title: DeskStrings.deskZoneWork.tr(),
          icon: AppIcons.tasks,
          child: _column(work),
        );
        final Widget moneyZone = _Zone(
          key: const ValueKey<String>('desk_zone_money'),
          title: DeskStrings.deskZoneMoney.tr(),
          icon: AppIcons.money,
          child: _column(money),
        );
        return ListView(
          padding: const EdgeInsets.only(bottom: AppSizes.s24),
          children: <Widget>[
            doctors,
            const SizedBox(height: AppSizes.s24),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s24,
                children: <Widget>[
                  Expanded(flex: 5, child: workZone),
                  Expanded(flex: 4, child: moneyZone),
                ],
              )
            else
              // One column: money to take comes right after what to do now.
              _Zone(
                key: const ValueKey<String>('desk_zone_work'),
                title: DeskStrings.deskZoneWork.tr(),
                icon: AppIcons.tasks,
                child: _column(<Widget>[
                  work.first,
                  money.first,
                  ...work.skip(1),
                  ...money.skip(1),
                ]),
              ),
          ],
        );
      },
    );
  }

  static const double _twoColumnsFrom = 840;
  static const double _cardMinWidth = 300;
  static const double _cardMaxWidth = 440;

  Widget _column(List<Widget> blocks) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: AppSizes.s16,
    children: blocks,
  );

  /// The doctor saw patients today and no one is inside, waiting or still booked: "Due · Pay" shows.
  bool _dayOver(DeskSnapshot s, DeskState state, String doctorId) {
    final List<DayRow> rows = doctorDay(s, doctorId, rule: state.settingsOf(doctorId).queueRule);
    return rows.any((DayRow r) => r.stage == DayStage.done || r.stage == DayStage.left) &&
        !rows.any(
          (DayRow r) =>
              r.stage == DayStage.inRoom ||
              r.stage == DayStage.called ||
              r.stage == DayStage.waiting ||
              r.stage == DayStage.booked,
        );
  }

  Widget _card(DeskSnapshot s, DeskState state, DoctorLite d) {
    // The doctor's line as the Queue tab shows it: called first, then waiting by the doctor's rule.
    final List<TicketEntity> waiting = planOrder(s, d.id, state.settingsOf(d.id).queueRule);
    final TicketEntity? inRoom = s.inRoomOf(d.id);
    final TicketEntity? called = waiting.firstOrNull?.status == TicketStatus.called
        ? waiting.first
        : null;
    final List<TicketEntity> after = called == null ? waiting : waiting.skip(1).toList();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => unawaited(_openDay(d.id)),
      child: DoctorCard(
        doctorId: d.id,
        name: d.name,
        room: d.room,
        inRoomName: inRoom == null ? null : ticketLabel(inRoom),
        nextTicketNo: after.isEmpty ? null : after.first.ticketNo,
        nextName: after.isEmpty ? null : after.first.patientName,
        nextCalled: after.isNotEmpty && after.first.status == TicketStatus.called,
        calledName: called == null ? null : ticketLabel(called),
        onWentIn: called == null ? null : () => _cubit.wentIn(called.id),
        onNotHere: called == null ? null : () => unawaited(_notHereTicket(called)),
        onUndoInRoom: inRoom == null || !_cubit.canUndoStep
            ? null
            : () => unawaited(_undoStep(inRoom)),
        onUndoCalled: called == null || !_cubit.canUndoStep
            ? null
            : () => unawaited(_undoStep(called)),
        waiting: waiting.length,
        ready: s.signalOf(d.id) != null,
        dayStatus: dayStatusLook(s.dayStatuses[d.id]),
        openConflicts: s.conflicts.where((c) => c.doctorId == d.id).length,
        onOpenConflict: () => _openConflictOf(d.id),
        waitingForServices:
            state.workModeOf(d.id) == kWorkModeDoctorRecords &&
            s.signalOf(d.id) == null &&
            inRoom != null,
        selected: s.doctors.length > 1 && _target == d.id,
        enterHint: _target == d.id,
        onOpenDay: () => unawaited(_openDay(d.id)),
        onOpenQueue: () => context.go(AppRoutes.queueOf(d.id)),
        nextInBlocked: !s.canTakeNext(d.id),
        onNextIn: () => _cubit.nextIn(d.id),
        onOut: () => _cubit.out(d.id),
        menu: DoctorShiftMenu(doctorId: d.id),
        payLine: DoctorDueButton(doctorId: d.id, dayOver: _dayOver(s, state, d.id)),
      ),
    );
  }
}

/// The three things reception starts most often, large and first, each with its key.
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
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Wrap(
          spacing: AppSizes.s12,
          runSpacing: AppSizes.s4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              '${DeskStrings.deskTitle.tr()} · $branchName',
              style: context.type.title.copyWith(color: c.textPrimary),
            ),
            Text(
              AppFormat.weekdayDateYear(date, context.locale.languageCode),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
            ?syncSlot,
          ],
        ),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            AppButton(
              key: const ValueKey<String>('desk_walk_in'),
              label: DeskStrings.deskBarWalkIn.tr(),
              icon: AppIcons.add,
              size: AppButtonSize.lg,
              shortcutHint: 'F2',
              onPressed: onWalkIn,
            ),
            AppButton(
              key: const ValueKey<String>('desk_phone'),
              label: DeskStrings.deskBarPhone.tr(),
              icon: AppIcons.calendar,
              size: AppButtonSize.lg,
              variant: AppButtonVariant.secondary,
              shortcutHint: 'F3',
              onPressed: onPhone,
            ),
            AppButton(
              key: const ValueKey<String>('desk_search'),
              label: DeskStrings.deskBarFind.tr(),
              icon: AppIcons.search,
              size: AppButtonSize.lg,
              variant: AppButtonVariant.secondary,
              shortcutHint: 'Ctrl+F',
              onPressed: onSearch,
            ),
          ],
        ),
      ],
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
              borderRadius: BorderRadius.circular(AppSizes.rLg),
            ),
          ),
      ],
    );
  }
}

/// A named part of the Desk: a clear title over its cards, so the receptionist sees at once where
/// the doctors, her work and the money are.
class _Zone extends StatelessWidget {
  const _Zone({required this.title, required this.icon, required this.child, super.key});

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSizes.s4, bottom: AppSizes.s12),
          child: Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Icon(icon, size: AppSizes.iconDesktop, color: c.primary),
              Text(title, style: context.type.title.copyWith(color: c.textPrimary)),
            ],
          ),
        ),
        child,
      ],
    );
  }
}
