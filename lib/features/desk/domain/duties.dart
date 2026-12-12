import 'package:equatable/equatable.dart';
import 'package:synapse/core/region/call_reminders.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/call_items/domain/call_grouping.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/domain/message_duties.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';

/// One phone call made for a booking reminder.
class ReminderCallLite extends Equatable {
  const ReminderCallLite({
    required this.appointmentId,
    required this.ruleKey,
    required this.outcome,
    required this.calledAt,
  });

  final String appointmentId;
  final String ruleKey;

  /// `reached`, `no_answer`, `changed` or `cancelled`.
  final String outcome;
  final DateTime calledAt;

  @override
  List<Object?> get props => <Object?>[appointmentId, ruleKey, outcome, calledAt];
}

/// An open absence at the branch with bookings still without a choice (specs/011 R16).
class AbsenceNeed extends Equatable {
  const AbsenceNeed({
    required this.absenceId,
    required this.doctorId,
    required this.doctorName,
    required this.undecided,
  });

  final String absenceId;
  final String doctorId;
  final String doctorName;
  final int undecided;

  @override
  List<Object?> get props => <Object?>[absenceId, doctorId, doctorName, undecided];
}

/// The member's own work on the Desk besides the patients: tasks, routines and reminder calls.
class DeskDuties extends Equatable {
  const DeskDuties({
    this.tasks = const <StaffTask>[],
    this.routines = const <TaskRoutine>[],
    this.myRoleId,
    this.reminders = const <CallReminder>[],
    this.reminderAppts = const <AppointmentEntity>[],
    this.calls = const <ReminderCallLite>[],
    this.callItems = const <CallItem>[],
    this.absenceNeeds = const <AbsenceNeed>[],
    this.messages = MessageDuties.none,
  });

  /// Open one-off tasks up to today, and today's marked routine days.
  final List<StaffTask> tasks;
  final List<TaskRoutine> routines;
  final String? myRoleId;

  /// The clinic's reminder calls; empty = off (the Desk keeps "confirm tomorrow").
  final List<CallReminder> reminders;

  /// Bookings a reminder may be due for (cancelled ones are not here).
  final List<AppointmentEntity> reminderAppts;
  final List<ReminderCallLite> calls;

  /// Patients to tell about a change (a doctor not available), open at the branch.
  final List<CallItem> callItems;

  /// Open absences at the branch with patients still without a choice.
  final List<AbsenceNeed> absenceNeeds;

  /// What the synced conversations ask of reception (specs/016 US5).
  final MessageDuties messages;

  CallItem? callItem(String id) {
    for (final CallItem c in callItems) {
      if (c.id == id) {
        return c;
      }
    }
    return null;
  }

  /// Calls before the booking are set: they replace "confirm tomorrow's bookings".
  bool get hasBeforeCalls => reminders.any((CallReminder r) => r.when == ReminderWhen.before);

  AppointmentEntity? appt(String id) {
    for (final AppointmentEntity a in reminderAppts) {
      if (a.id == id) {
        return a;
      }
    }
    return null;
  }

  TaskRoutine? routine(String id) {
    for (final TaskRoutine r in routines) {
      if (r.id == id) {
        return r;
      }
    }
    return null;
  }

  CallReminder? reminder(String key) {
    for (final CallReminder r in reminders) {
      if (r.key == key) {
        return r;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[
    tasks,
    routines,
    myRoleId,
    reminders,
    reminderAppts,
    calls,
    callItems,
    absenceNeeds,
    messages,
  ];
}

/// What is due now and what comes later today.
class DutyLists {
  const DutyLists({this.now = const <DoNowItem>[], this.upcoming = const <DoNowItem>[]});

  final List<DoNowItem> now;
  final List<DoNowItem> upcoming;
}

/// A routine's day on the Desk: `r:<routine id>`.
const String kRoutinePrefix = 'r:';

/// A reminder call on the Desk: `<appointment id>|<rule key>`.
String reminderSubject(String appointmentId, String ruleKey) => '$appointmentId|$ruleKey';

/// A task is late once its time is this far behind.
const int kTaskLateAfterMin = 15;

/// A "no answer" call comes back after this long, at most [kMaxNoAnswer] times.
const int kRetryAfterMin = 60;
const int kMaxNoAnswer = 3;

/// An after-visit call stays on the list this long after it was due.
const int kAfterCallKeepMin = 3 * 24 * 60;

/// Minutes since 1970-01-01 of a clinic day (yyyy-MM-dd) and minute: easy to compare.
int clinicAbs(String date, int minute) {
  final DateTime? d = DateTime.tryParse(date);
  if (d == null) {
    return minute;
  }
  return DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 60000 + minute;
}

/// The member's tasks and the reminder calls, split into "now" and "later today". The calls
/// (reminders and changes) are only for who [phones] the patients: a member who can manage the
/// bookings (the same permission the bell rings calls for); tasks follow their assignment.
///
/// An absence's calls are not listed one by one: for who works the call list ([absences]) each
/// absence gives two summary lines (specs/011 R16), "N patients need a decision" and "Call N
/// patients".
///
/// The message lines (specs/016 US5) are for who sees the Inbox ([inbox]); the ones that ask for
/// a reply or a message sent by hand also need [reply] (`inbox.reply`).
DutyLists dutyItems(
  DeskDuties d, {
  required DateTime now,
  required int clinicMinute,
  required String today,
  required int weekday,
  required TaskViewer viewer,
  required bool phones,
  bool absences = false,
  bool inbox = false,
  bool reply = false,
}) {
  final int nowAbs = clinicAbs(today, clinicMinute);
  final int endOfToday = clinicAbs(today, 24 * 60);
  DateTime at(int abs) => now.add(Duration(minutes: abs - nowAbs));
  final List<DoNowItem> due = <DoNowItem>[];
  final List<DoNowItem> later = <DoNowItem>[];

  void task({required String subject, required TaskBase t, required String date, String? detail}) {
    final int? m = t.dueMin;
    final bool isToday = date == today;
    // Untimed tasks of today come after the timed ones.
    final int abs = clinicAbs(date, m ?? (isToday ? 24 * 60 - 1 : 0));
    final DoNowItem item = DoNowItem(
      kind: DoNowKind.task,
      subjectId: subject,
      action: DoNowAction.taskDone,
      since: at(abs),
      label: t.title,
      startsMin: m,
      overdue: !isToday || (m != null && clinicMinute - m > kTaskLateAfterMin),
      detail: detail,
      date: isToday ? null : date,
    );
    (isToday && m != null && m > clinicMinute ? later : due).add(item);
  }

  final Set<String> markedRoutines = <String>{};
  for (final StaffTask t in d.tasks) {
    if (t.routineId != null) {
      if (t.dueDate == today && t.status != TaskStatus.open) {
        markedRoutines.add(t.routineId!);
      }
      continue;
    }
    if (t.status != TaskStatus.open || !t.isFor(viewer) || t.dueDate.compareTo(today) > 0) {
      continue;
    }
    task(subject: t.id, t: t, date: t.dueDate, detail: t.note);
  }
  for (final TaskRoutine r in d.routines) {
    if (!r.occursOn(today, weekday) || !r.isFor(viewer) || markedRoutines.contains(r.id)) {
      continue;
    }
    task(subject: '$kRoutinePrefix${r.id}', t: r, date: today, detail: r.note);
  }

  if (phones && d.reminders.isNotEmpty) {
    final Map<String, List<ReminderCallLite>> callsOf = <String, List<ReminderCallLite>>{};
    for (final ReminderCallLite c in d.calls) {
      callsOf.putIfAbsent(reminderSubject(c.appointmentId, c.ruleKey), () => []).add(c);
    }
    for (final AppointmentEntity a in d.reminderAppts) {
      final int start = a.startsMin ?? a.periodStartsMin ?? 12 * 60;
      final int startAbs = clinicAbs(a.date, start);
      for (final CallReminder r in d.reminders) {
        final bool before = r.when == ReminderWhen.before;
        final bool live =
            a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed;
        if (before ? !live || nowAbs >= startAbs : a.status != AppointmentStatus.done) {
          continue;
        }
        final int dueAbs = startAbs + (before ? -1 : 1) * r.offset.inMinutes;
        if (!before && nowAbs > dueAbs + kAfterCallKeepMin) {
          continue;
        }
        final String subject = reminderSubject(a.id, r.key);
        final List<ReminderCallLite> tries = callsOf[subject] ?? const <ReminderCallLite>[];
        if (tries.any((ReminderCallLite c) => c.outcome != 'no_answer') ||
            tries.length >= kMaxNoAnswer) {
          continue;
        }
        int when = dueAbs;
        for (final ReminderCallLite c in tries) {
          final int retry = nowAbs - now.difference(c.calledAt).inMinutes + kRetryAfterMin;
          if (retry > when) {
            when = retry;
          }
        }
        if (when >= endOfToday) {
          continue;
        }
        final DoNowItem item = DoNowItem(
          kind: DoNowKind.reminderCall,
          subjectId: subject,
          action: DoNowAction.call,
          since: at(when),
          label: a.patientName,
          doctorId: a.doctorId,
          startsMin: start,
          detail: r.label,
          date: a.date == today ? null : a.date,
          overdue: tries.isNotEmpty,
        );
        (when <= nowAbs ? due : later).add(item);
      }
    }
  }
  // Patients to tell about a change: due at once, again an hour after a "no answer".
  for (final CallItem c in phones ? d.callItems : const <CallItem>[]) {
    if (!c.needsCall || c.absenceId != null) {
      continue;
    }
    final DateTime when = c.dueAt;
    if (when.isAfter(at(endOfToday))) {
      continue;
    }
    final DoNowItem item = DoNowItem(
      kind: DoNowKind.changeCall,
      subjectId: c.id,
      action: DoNowAction.call,
      since: when,
      label: c.appointment.patientName,
      doctorId: c.doctorId,
      overdue: c.noAnswers > 0,
    );
    (when.isAfter(now) ? later : due).add(item);
  }
  if (absences) {
    due.addAll(absenceSummaries(d, now: now));
  }
  if (phones) {
    due.addAll(webRequestItems(d.messages));
  }
  if (inbox) {
    due.addAll(messageItems(d.messages, now: now, reply: reply, roleId: d.myRoleId));
  }
  later.sort((DoNowItem a, DoNowItem b) => a.since.compareTo(b.since));
  return DutyLists(now: due, upcoming: later);
}

/// The two lines per absence (specs/011 R16): the patients still without a choice, and the
/// patients still to phone (one per patient, not per booking).
List<DoNowItem> absenceSummaries(DeskDuties d, {required DateTime now}) {
  final List<DoNowItem> out = <DoNowItem>[
    for (final AbsenceNeed n in d.absenceNeeds)
      if (n.undecided > 0)
        DoNowItem(
          kind: DoNowKind.absenceDecide,
          subjectId: n.absenceId,
          action: DoNowAction.openAbsence,
          since: now,
          label: n.doctorName,
          doctorId: n.doctorId,
          count: n.undecided,
        ),
  ];
  final Map<String, List<CallGroup>> open = <String, List<CallGroup>>{};
  for (final CallGroup g in CallGrouping.group(
    d.callItems.where((CallItem c) => c.absenceId != null),
  )) {
    if (g.needsCall) {
      open.putIfAbsent(g.absenceId!, () => <CallGroup>[]).add(g);
    }
  }
  for (final MapEntry<String, List<CallGroup>> e in open.entries) {
    DateTime since = now;
    for (final CallGroup g in e.value) {
      for (final CallItem c in g.openItems) {
        if (c.createdAt.isBefore(since)) {
          since = c.createdAt;
        }
      }
    }
    final CallGroup first = e.value.first;
    out.add(
      DoNowItem(
        kind: DoNowKind.absenceCalls,
        subjectId: e.key,
        action: DoNowAction.openCalls,
        since: since,
        label: first.doctorName,
        doctorId: first.doctorId,
        count: e.value.length,
      ),
    );
  }
  return out;
}

/// The latest end of the free windows still open (messages are free while either is), when it is
/// less than [kWindowClosingWithin] away; null otherwise.
DateTime? closingWindowEnd(ConversationDuty c, DateTime now) {
  DateTime? end;
  for (final DateTime? e in <DateTime?>[c.windowEndsAt, c.freeEndsAt]) {
    if (e != null && e.isAfter(now) && (end == null || e.isAfter(end))) {
      end = e;
    }
  }
  return end != null && end.difference(now) <= kWindowClosingWithin ? end : null;
}

/// Minutes after midnight of "HH:mm"; null when empty or malformed.
int? _clockMin(String? hhmm) {
  final List<String> p = (hhmm ?? '').split(':');
  if (p.length != 2) {
    return null;
  }
  final int? h = int.tryParse(p[0]);
  final int? m = int.tryParse(p[1]);
  return h == null || m == null ? null : h * 60 + m;
}

/// The Desk's lines for the clinic's website requests (specs/024): one per open request, shown at once to who
/// books (`appointments.manage`). The second line names what the person picked on the form.
List<DoNowItem> webRequestItems(MessageDuties m) => <DoNowItem>[
  for (final WebRequestDuty w in m.webRequests)
    DoNowItem(
      kind: DoNowKind.webRequest,
      subjectId: w.taskId,
      action: w.heldId == null ? DoNowAction.webRequestBook : DoNowAction.webRequestConfirm,
      since: w.createdAt,
      // The name the visitor typed: the matched file may be a parent's (the same phone).
      label: w.typedName ?? w.name,
      doctorId: w.doctorId,
      date: w.heldDate ?? w.day,
      startsMin: _clockMin(w.heldStarts),
      urgent: w.urgent,
      web: w,
      detail: <String>[
        if ((w.phone ?? '').isNotEmpty) w.phone!,
        ?w.doctorName,
        ?w.serviceName,
        ?w.note,
      ].join(' · '),
    ),
];

/// The Desk's message lines (specs/016 US5), one per reason; each leaves when its reason ends:
/// - **Reply**: the person has waited longer than the clinic's reply limit (gone once answered);
/// - **Hot lead**: hot, and nobody wrote or recorded a call for two hours;
/// - **Confirm number**: a number typed in the chat waits for "Is this their number?";
/// - **Window closing**: our message is unanswered and the free window ends within 5 hours;
/// - **Update number**: Meta says the number has no WhatsApp (not set by hand);
/// - **Send by hand**: a manual message not marked sent yet (named after its flow, specs/017);
/// - **Flow call** (specs/017): a call a flow asked for, due, for everyone who replies or only [roleId]'s role;
/// - **Check rating** (specs/017): an AI rating of low confidence that reception has not checked.
/// No spending line, ever (decision 2 of specs/017: spend alerts go to the Synapse team).
List<DoNowItem> messageItems(
  MessageDuties m, {
  required DateTime now,
  bool reply = false,
  String? roleId,
}) {
  final List<DoNowItem> out = <DoNowItem>[];
  for (final ConversationDuty c in m.conversations) {
    final DateTime? waiting = c.waitingSince;
    if (reply && waiting != null && now.difference(waiting).inMinutes >= m.replyLimitMinutes) {
      out.add(
        DoNowItem(
          kind: DoNowKind.reply,
          subjectId: c.conversationId,
          action: DoNowAction.openConversation,
          since: waiting,
          label: c.who,
        ),
      );
    }
    final String phone = c.pendingPhone ?? '';
    if (phone.isNotEmpty) {
      out.add(
        DoNowItem(
          kind: DoNowKind.confirmNumber,
          subjectId: c.conversationId,
          action: DoNowAction.confirmNumber,
          since: c.lastMessageAt ?? now,
          label: c.who,
          detail: phone,
        ),
      );
    }
    final DateTime? ends = reply && waiting == null && c.lastOurs ? closingWindowEnd(c, now) : null;
    if (ends != null) {
      out.add(
        DoNowItem(
          kind: DoNowKind.windowClosing,
          subjectId: c.conversationId,
          action: DoNowAction.openConversation,
          since: c.lastMessageAt ?? now,
          label: c.who,
          until: ends,
        ),
      );
    }
  }
  for (final HotLeadDuty h in m.hotLeads) {
    final DateTime? last = h.lastContactAt;
    if (last != null && now.difference(last) < kHotLeadQuietFor) {
      continue;
    }
    out.add(
      DoNowItem(
        kind: DoNowKind.hotLead,
        subjectId: h.contactId,
        action: DoNowAction.callDone,
        since: last ?? h.hotSince ?? now,
        label: h.name,
      ),
    );
  }
  for (final UnreachableDuty u in m.unreachable) {
    out.add(
      DoNowItem(
        kind: DoNowKind.updateNumber,
        subjectId: u.contactId,
        action: DoNowAction.openProfile,
        since: u.since ?? now,
        label: u.name,
        detail: u.phone,
      ),
    );
  }
  if (reply) {
    for (final ManualDuty x in m.manual) {
      out.add(
        DoNowItem(
          kind: DoNowKind.sendByHand,
          subjectId: x.messageId,
          action: DoNowAction.sendByHand,
          since: x.createdAt,
          label: x.name,
          detail: x.text,
          flow: x.flow,
        ),
      );
    }
    for (final FlowCallDuty f in m.flowCalls) {
      if (f.dueAt.isAfter(now) || (f.roleId != null && f.roleId != roleId)) {
        continue;
      }
      out.add(
        DoNowItem(
          kind: DoNowKind.flowCall,
          subjectId: f.taskId,
          action: DoNowAction.flowCallDone,
          since: f.dueAt,
          label: f.name,
          detail: f.note,
          topic: f.topic,
          flow: f.flow,
          suggestion: f.suggestionKey,
        ),
      );
    }
  }
  for (final RatingCheckDuty r in m.ratingChecks) {
    out.add(
      DoNowItem(
        kind: DoNowKind.checkRating,
        subjectId: r.conversationId,
        action: DoNowAction.openConversation,
        since: r.ratedAt ?? now,
        label: r.who,
      ),
    );
  }
  return out;
}
