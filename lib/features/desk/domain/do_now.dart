import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/message_duties.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';

/// The kinds, in rank order (research R11; the message lines of specs/016 US5 rank just below
/// money and arrivals, the rest after the calls).
enum DoNowKind {
  doctorReady('doctor_ready'),
  roomEmpty('room_empty'),

  /// Phase 2 attendance card: «Did Dr X arrive?» before (and after) the doctor's start.
  doctorArrival('doctor_arrival'),
  toPay('to_pay'),
  longWait('long_wait'),
  lateArrival('late_arrival'),
  completeOnArrival('complete_on_arrival'),

  /// specs/016 US5: a person has waited past the clinic's reply limit.
  reply('reply'),

  /// specs/016 US5: a hot lead nobody reached out to for two hours.
  hotLead('hot_lead'),

  /// specs/017: a call a flow asked for ("Call Ali about the crown (Crown after root canal)").
  flowCall('flow_call'),

  /// specs/024: a booking request from the clinic's website («طلب من الموقع»).
  webRequest('web_request'),
  conflictOpen('conflict_open'),
  approvalPending('approval_pending'),

  /// QA fix B, F31: money entries wait in "To review" for someone who can decide (aged ones are urgent).
  reviewWaiting('review_waiting'),

  /// A manager approved a moved patient's money: give it back now (a synced money step).
  finishRefund('finish_refund'),

  /// A manager approved taking the difference of a moved patient now.
  collectDifference('collect_difference'),

  /// specs/011 R16: "N patients need a decision about Dr X's absence" (one line per absence).
  absenceDecide('absence_decide'),

  /// specs/011 R16: "Call N patients about Dr X's absence" (one line per absence).
  absenceCalls('absence_calls'),

  /// Tell a patient what changed (the doctor is not available): a synced call item.
  changeCall('change_call'),

  /// A call the clinic asked for around a booking (Settings → reminder calls).
  reminderCall('reminder_call'),

  /// specs/016 US5: "Is 0100… Omar's number?" (a number typed in the chat).
  confirmNumber('confirm_number'),

  /// specs/016 US5: our message is unanswered and the free window ends within 5 hours.
  windowClosing('window_closing'),

  /// specs/016 US5: messages do not reach the number (Meta said it has no WhatsApp).
  updateNumber('update_number'),

  /// specs/016 US6: a message written to send by hand, not sent yet (specs/017: named after its flow).
  sendByHand('send_by_hand'),

  /// specs/017: the AI rated a conversation with low confidence; reception checks it.
  checkRating('check_rating'),

  /// A task for this member (one-off, or a routine's day).
  task('task'),

  /// Phase 2: a booking of today to confirm in the morning (the doctor confirms the same day).
  confirmToday('confirm_today'),
  confirmTomorrow('confirm_tomorrow'),
  cashNotOpened('cash_not_opened');

  const DoNowKind(this.value);
  final String value;
}

/// The one thing the receptionist taps for an item.
enum DoNowAction {
  nextIn,

  /// Take the money of a visit that is already billed.
  collect,

  /// Enter the visit (diagnosis, services) and take the money in one sheet.
  checkout,

  /// Phone the patient (late for today, or tomorrow's booking to confirm).
  call,

  /// Show the doctor's queue: someone has waited too long.
  seeQueue,
  arrived,
  completeProfile,
  openConflict,
  openApproval,

  /// Open Settings > To review.
  openReview,
  confirm,
  openCash,

  /// Mark a task done (its row also offers "Problem…").
  taskDone,

  /// Run a money step a manager approved (give back, or take the difference) in one tap.
  finishMoney,

  /// Open an absence's list to decide for its patients (specs/011).
  openAbsence,

  /// Open an absence's call list (specs/011).
  openCalls,

  /// Open the conversation in the Inbox (specs/016 US5).
  openConversation,

  /// "Call done…": what came of a call to a hot lead (the outcomes dialog).
  callDone,

  /// "Yes": the number typed in the chat is the person's.
  confirmNumber,

  /// Open the person's profile (to update the number).
  openProfile,

  /// "Open in WhatsApp" for a message sent by hand, then "Sent" or "Has no WhatsApp".
  sendByHand,

  /// «وصل»: reception confirms the doctor arrived (the attendance card).
  doctorArrived,

  /// "Call done…" on a flow's call: the outcome goes to the flow (specs/017 `flow_tasks.outcome`).
  flowCallDone,

  /// Book a website request: the Book sheet opens with what the person asked for (specs/024).
  webRequestBook,

  /// Confirm a website request that already holds a place: it becomes a booking (specs/024 FR-034a).
  webRequestConfirm,
}

class DoNowItem {
  const DoNowItem({
    required this.kind,
    required this.subjectId,
    required this.action,
    required this.since,
    this.label,
    this.amount,
    this.doctorId,
    this.startsMin,
    this.endsMin,
    this.overdue = false,
    this.detail,
    this.date,
    this.count,
    this.until,
    this.topic,
    this.flow,
    this.suggestion,
    this.urgent = false,
    this.web,
  });

  final DoNowKind kind;
  final String subjectId;
  final DoNowAction action;
  final DateTime since;
  final String? label;

  /// Money owed, in minor units (to-pay items that are already billed).
  final num? amount;

  /// The doctor the item belongs to, when it has one.
  final String? doctorId;

  /// The booked time (late arrivals), minutes since midnight.
  final int? startsMin;

  /// The end of the doctor's hours (the attendance card's «مواعيده 6–10م»).
  final int? endsMin;

  /// A task: its time has passed. A reminder call: tried before and nobody answered.
  final bool overdue;

  /// A second line of words: the task's note, the call's reason.
  final String? detail;

  /// The booking's day (yyyy-MM-dd) when it is not today (reminder calls).
  final String? date;

  /// How many patients a summary line stands for (an absence's decisions or calls).
  final int? count;

  /// When something ends (a free window closing).
  final DateTime? until;

  /// What a flow's call is about, and the flow that asked for the line (specs/017).
  final BothNames? topic;
  final BothNames? flow;

  /// A call task made from a Growth suggestion: its rule key (specs/019 FR-037).
  final String? suggestion;

  /// A website request for the urgent visit today (specs/024 US10): the line is marked «مستعجل».
  final bool urgent;

  /// A website request: who the phone belongs to, the typed name against the file, repeats (specs/030).
  final WebRequestDuty? web;

  /// Stable: the same cause keeps the same id, so the list does not flicker.
  String get id => '${kind.value}:$subjectId';
}

/// What to do now, derived from the snapshot (research R11). An item vanishes with its cause.
List<DoNowItem> doNow(
  DeskSnapshot s,
  BookingSettings settings, {
  String Function(String doctorId)? workModeOf,
  BookingSettings Function(String doctorId)? settingsOf,
}) {
  BookingSettings of(String doctorId) => settingsOf?.call(doctorId) ?? settings;
  final List<DoNowItem> out = <DoNowItem>[];
  final Set<String> readyDoctors = <String>{};

  for (final DoctorLite d in s.doctors) {
    // Called patients count: they are still to go in (the same line as the Queue tab).
    final bool waiting = QueueLine.count(s.tickets, d.id) > 0;
    final signal = s.signalOf(d.id);
    if (signal != null && waiting) {
      readyDoctors.add(d.id);
      out.add(
        DoNowItem(
          kind: DoNowKind.doctorReady,
          subjectId: d.id,
          action: DoNowAction.nextIn,
          since: signal.readyAt,
          label: d.name,
        ),
      );
    }
  }
  for (final DoctorLite d in s.doctors) {
    if (readyDoctors.contains(d.id) || s.inRoomOf(d.id) != null) {
      continue;
    }
    // Nobody inside and someone still to go in (waiting, or called by the Queue tab).
    final List<TicketEntity> waiting = <TicketEntity>[
      ...s.ticketsOf(d.id, TicketStatus.called),
      ...s.ticketsOf(d.id, TicketStatus.waiting),
    ];
    if (waiting.isNotEmpty) {
      out.add(
        DoNowItem(
          kind: DoNowKind.roomEmpty,
          subjectId: d.id,
          action: DoNowAction.nextIn,
          since: _earliestArrival(waiting) ?? s.now,
          label: d.name,
        ),
      );
    }
  }
  for (final UnpaidVisit v in toPayVisits(s)) {
    final bool billed = v.recorded && v.hasInvoice;
    if (!v.recorded && workModeOf?.call(v.doctorId) == 'doctor_records') {
      // The doctor enters the services first: nothing for reception to do yet.
      continue;
    }
    out.add(
      DoNowItem(
        kind: DoNowKind.toPay,
        subjectId: v.key,
        action: billed ? DoNowAction.collect : DoNowAction.checkout,
        since: v.endedAt ?? s.now,
        label: v.patientName,
        amount: billed ? v.balance : null,
        doctorId: v.doctorId,
      ),
    );
  }
  for (final TicketEntity t in s.tickets) {
    if (t.status != TicketStatus.waiting || t.arrivedAt == null) {
      continue;
    }
    if (s.now.difference(t.arrivedAt!).inMinutes > of(t.doctorId).waitLimitMin) {
      out.add(
        DoNowItem(
          kind: DoNowKind.longWait,
          subjectId: t.id,
          action: DoNowAction.seeQueue,
          since: t.arrivedAt!,
          label: t.patientName,
          doctorId: t.doctorId,
        ),
      );
    }
  }
  for (final AppointmentEntity a in s.appts) {
    final int? start = a.startsMin;
    if ((a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed) &&
        start != null &&
        s.clinicMinute > start + of(a.doctorId).lateAfterMin) {
      out.add(
        DoNowItem(
          kind: DoNowKind.lateArrival,
          subjectId: a.id,
          action: DoNowAction.call,
          since: s.now.subtract(Duration(minutes: s.clinicMinute - start)),
          label: a.patientName,
          doctorId: a.doctorId,
          startsMin: start,
        ),
      );
    }
  }
  for (final TicketEntity t in s.tickets) {
    if (t.status == TicketStatus.waiting && s.needsCompletion.contains(t.contactId)) {
      out.add(
        DoNowItem(
          kind: DoNowKind.completeOnArrival,
          subjectId: t.contactId,
          action: DoNowAction.completeProfile,
          since: t.arrivedAt ?? s.now,
          label: t.patientName,
        ),
      );
    }
  }
  for (final c in s.conflicts) {
    out.add(
      DoNowItem(
        kind: DoNowKind.conflictOpen,
        subjectId: c.id,
        action: DoNowAction.openConflict,
        since: s.now,
      ),
    );
  }
  for (final a in s.approvals) {
    out.add(
      DoNowItem(
        kind: DoNowKind.approvalPending,
        subjectId: a.id,
        action: DoNowAction.openApproval,
        since: a.createdAt,
        label: a.subject,
      ),
    );
  }
  // Phase 2 attendance card: from an hour before the doctor's start (or a late start) until he is marked
  // arrived or sees a patient; urgent once he is later than the doctor's "late after".
  for (final DoctorLite d in s.doctors) {
    final BookingSettings ds = of(d.id);
    final DoctorDayStatus? day = s.dayStatuses[d.id];
    final int? start = day?.startMin ?? d.startMin;
    if (!ds.attendanceCheck || start == null || day?.arrivedAt != null) {
      continue;
    }
    if ((day?.isAbsent ?? false) && !(day?.hasWindow ?? false)) {
      continue;
    }
    final bool seen =
        s.inRoomOf(d.id) != null ||
        s.ticketsOf(d.id, TicketStatus.done).isNotEmpty ||
        s.signalOf(d.id) != null;
    final int end = day?.dayEndMin ?? d.endMin ?? start + 60;
    if (seen || s.clinicMinute < start - 60 || s.clinicMinute >= end) {
      continue;
    }
    out.add(
      DoNowItem(
        kind: DoNowKind.doctorArrival,
        subjectId: d.id,
        action: DoNowAction.doctorArrived,
        since: s.now,
        label: d.name,
        doctorId: d.id,
        startsMin: start,
        endsMin: end,
        overdue: s.clinicMinute > start + ds.lateAfterMin,
      ),
    );
  }
  // Phase 2: doctors who confirm the same day — today's bookings still unconfirmed, before their time.
  for (final AppointmentEntity a in s.appts) {
    final int? at = a.startsMin ?? a.periodStartsMin;
    if (a.confirmState != ConfirmState.none ||
        a.status != AppointmentStatus.booked ||
        a.isWalkIn ||
        of(a.doctorId).confirmBookings != ConfirmBookings.sameDay ||
        (at != null && at <= s.clinicMinute)) {
      continue;
    }
    out.add(
      DoNowItem(
        kind: DoNowKind.confirmToday,
        subjectId: a.id,
        action: DoNowAction.call,
        since: s.now,
        label: a.patientName,
        doctorId: a.doctorId,
        startsMin: at,
      ),
    );
  }
  // After 12:00 clinic time the unconfirmed bookings of tomorrow are worth a call (doctors who confirm
  // the day before: the default).
  if (s.clinicMinute >= 12 * 60) {
    for (final String id in s.unconfirmedTomorrow) {
      AppointmentEntity? a;
      for (final AppointmentEntity x in s.tomorrowAppts) {
        if (x.id == id) {
          a = x;
        }
      }
      if (a != null && of(a.doctorId).confirmBookings != ConfirmBookings.dayBefore) {
        continue;
      }
      out.add(
        DoNowItem(
          kind: DoNowKind.confirmTomorrow,
          subjectId: id,
          // With the row at hand the receptionist phones from the Desk; without it, the calendar.
          action: a == null ? DoNowAction.confirm : DoNowAction.call,
          since: s.now,
          label: a?.patientName,
          doctorId: a?.doctorId,
          startsMin: a?.startsMin,
        ),
      );
    }
  }
  if (s.cashNotOpened && s.feeDue) {
    out.add(
      DoNowItem(
        kind: DoNowKind.cashNotOpened,
        subjectId: 'drawer',
        action: DoNowAction.openCash,
        since: s.now,
      ),
    );
  }
  out.sort(doNowOrder);
  return out;
}

/// Kind rank first, then the oldest cause.
int doNowOrder(DoNowItem a, DoNowItem b) {
  final int r = a.kind.index.compareTo(b.kind.index);
  return r != 0 ? r : a.since.compareTo(b.since);
}

DateTime? _earliestArrival(List<TicketEntity> l) {
  DateTime? best;
  for (final TicketEntity t in l) {
    final DateTime? a = t.arrivedAt;
    if (a != null && (best == null || a.isBefore(best))) {
      best = a;
    }
  }
  return best;
}

/// Patients to settle: the visit is not recorded yet, or it has services with no invoice, or an
/// invoice with a balance.
List<UnpaidVisit> toPayVisits(DeskSnapshot s) => s.unpaidVisits
    .where((UnpaidVisit v) => !v.recorded || (v.total > 0 && (!v.hasInvoice || v.balance > 0)))
    .toList();
