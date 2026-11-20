import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/guide/domain/guide_card.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/registry/guide_keys.dart';
import 'package:synapse/features/guide/domain/today_entities.dart';

/// Trigger key → the subjects a flow shows a card for (specs/013 contracts/flow-definition.md).
abstract class GuideTriggers {
  /// A patient's arrival card stays this long at most (an evening's wait included).
  static const Duration arrivedWindow = Duration(hours: 4);

  /// Attention kinds shown by a flow card of their own instead of a line.
  static const Set<DoNowKind> merged = <DoNowKind>{
    DoNowKind.absenceDecide,
    DoNowKind.absenceCalls,
    DoNowKind.cashNotOpened,
  };

  static List<GuideSubject> of(String trigger, GuideFacts f) {
    if (trigger.startsWith(GuideKeys.attentionPrefix)) {
      final String kind = trigger.substring(GuideKeys.attentionPrefix.length);
      return <GuideSubject>[
        for (final DoNowItem i in f.attention)
          if (i.kind.value == kind && !(merged.contains(i.kind) && _hasCardFor(i, f))) _item(i, f),
      ];
    }
    switch (trigger) {
      case GuideKeys.ticketsArrived:
        return <GuideSubject>[
          for (final TodayTicket t in f.today.tickets)
            if (_arrivedRecently(t, f) &&
                (t.status == 'waiting' || t.status == 'called' || t.status == 'in_room'))
              _ticket(t, f),
        ];
      case GuideKeys.ticketsLeft:
        return <GuideSubject>[
          for (final TodayTicket t in f.today.tickets)
            if (t.status == 'done') _ticket(t, f, since: t.doneAt),
        ];
      case GuideKeys.absencesOpen:
        return _absences(f);
      case GuideKeys.dayStart:
        if (!f.cash.known || f.cash.open) {
          return const <GuideSubject>[];
        }
        return <GuideSubject>[
          GuideSubject(
            id: '${f.access.memberId ?? 'pc'}:${_day(f.now)}',
            since: f.now,
            branchId: f.branchId,
            count: _openCalls(f),
            values: <String, String>{'count': '${_openCalls(f)}'},
          ),
        ];
      case GuideKeys.shiftTakeover:
        final String? me = f.access.memberId;
        if (!f.cash.open ||
            f.cash.dayId == null ||
            me == null ||
            f.cash.openedBy == null ||
            f.cash.openedBy == me) {
          return const <GuideSubject>[];
        }
        return <GuideSubject>[
          GuideSubject(
            id: '${f.cash.dayId}~$me',
            since: f.now,
            branchId: f.branchId,
            values: <String, String>{'name': f.cash.openedByName},
          ),
        ];
      case GuideKeys.dayEnd:
        final int? close = f.settings.closeAt ?? f.today.lastWorkingEndMinutes;
        if (!f.cash.open ||
            f.cash.dayId == null ||
            close == null ||
            f.today.nowMinutes < close - f.settings.closeWarnMin) {
          return const <GuideSubject>[];
        }
        final int waiting = f.today.waitingTotal;
        final int unpaid = f.attention.where((DoNowItem i) => i.kind == DoNowKind.toPay).length;
        return <GuideSubject>[
          GuideSubject(
            id: f.cash.dayId!,
            since: f.now,
            branchId: f.branchId,
            count: waiting,
            values: <String, String>{'count': '$waiting', 'unpaid': '$unpaid'},
          ),
        ];
      case GuideKeys.pcOffline:
        final DateTime? last = f.lastContactAt;
        if (last == null) {
          return const <GuideSubject>[];
        }
        final int hours = f.now.toUtc().difference(last.toUtc()).inHours;
        if (hours < f.settings.offlineWarnH) {
          return const <GuideSubject>[];
        }
        return <GuideSubject>[
          GuideSubject(id: 'pc', since: last, values: <String, String>{'hours': '$hours'}),
        ];
      case GuideKeys.licenceEnding:
        final int? days = f.licenceDaysLeft;
        if (days == null || days > 7 || days < 0) {
          return const <GuideSubject>[];
        }
        return <GuideSubject>[
          GuideSubject(id: 'licence', since: f.now, values: <String, String>{'days': '$days'}),
        ];
      case GuideKeys.syncSetAside:
        if (f.openSyncIssues <= 0) {
          return const <GuideSubject>[];
        }
        return <GuideSubject>[
          GuideSubject(
            id: 'sync',
            since: f.now,
            count: f.openSyncIssues,
            values: <String, String>{'count': '${f.openSyncIssues}'},
          ),
        ];
      case GuideKeys.doctorLate:
        return <GuideSubject>[
          for (final GuideLateDoctor d in f.lateDoctors)
            GuideSubject(
              id: d.id,
              since: d.since,
              branchId: f.branchId,
              doctorId: d.id,
              values: <String, String>{'doctor': d.name, 'minutes': '${d.lateMinutes}'},
            ),
        ];
      case GuideKeys.practice:
        final GuidePracticeFacts? p = f.practice;
        if (p == null || p.ended) {
          return const <GuideSubject>[];
        }
        return <GuideSubject>[GuideSubject(id: 'practice', since: f.now, branchId: f.branchId)];
      case GuideKeys.expensesDue:
        // Shown only to members who can record it (FR-017); one card per bill and month.
        if (!f.access.can('expenses.record')) {
          return const <GuideSubject>[];
        }
        return <GuideSubject>[
          for (final ({String id, String name, int amountMinor}) e in f.dueExpenses)
            GuideSubject(
              id: '${e.id}$expenseSubjectSeparator${_month(f.now)}',
              since: f.now,
              branchId: f.branchId,
              amountMinor: e.amountMinor,
              values: <String, String>{'name': e.name, 'amount': f.money(e.amountMinor)},
            ),
        ];
      case GuideKeys.doctorsWithoutPlan:
        // One card while any working doctor has no pay set, for whoever may set it.
        if (!f.access.can('doctors.manage') || f.doctorsWithoutPlan.isEmpty) {
          return const <GuideSubject>[];
        }
        return <GuideSubject>[
          GuideSubject(
            id: 'doctor_pay_setup',
            since: f.now,
            branchId: f.branchId,
            doctorId: f.doctorsWithoutPlan.first.id,
            count: f.doctorsWithoutPlan.length,
            values: <String, String>{
              'count': '${f.doctorsWithoutPlan.length}',
              'doctor': f.doctorsWithoutPlan.first.name,
            },
          ),
        ];
    }
    return const <GuideSubject>[];
  }

  static bool _hasCardFor(DoNowItem i, GuideFacts f) => switch (i.kind) {
    // The absence card shows these, unless the absence flow is turned off.
    DoNowKind.absenceDecide || DoNowKind.absenceCalls => !f.settings.flowOff('doctor_absent'),
    DoNowKind.cashNotOpened => f.cash.known && !f.settings.flowOff('day_start'),
    _ => false,
  };

  static bool _arrivedRecently(TodayTicket t, GuideFacts f) =>
      t.arrivedAt != null && f.now.toUtc().difference(t.arrivedAt!.toUtc()) <= arrivedWindow;

  static GuideSubject _ticket(TodayTicket t, GuideFacts f, {DateTime? since}) => GuideSubject(
    id: t.id,
    since: since ?? t.arrivedAt ?? f.now,
    branchId: f.branchId,
    contactId: t.contactId,
    doctorId: t.doctorId,
    appointmentId: t.appointmentId,
    ticketId: t.id,
    urgent: f.urgentTickets.contains(t.id),
    amountMinor: t.owedMinor > 0 ? t.owedMinor : 0,
    values: <String, String>{
      'patient': t.patientName,
      'doctor': t.doctorName,
      'ticket_no': t.ticketNo,
      'amount': f.money(t.owedMinor > 0 ? t.owedMinor : 0),
    },
  );

  static GuideSubject _item(DoNowItem i, GuideFacts f) => GuideSubject(
    id: i.id,
    since: i.since,
    branchId: f.branchId,
    doctorId: i.doctorId,
    items: <DoNowItem>[i],
    values: <String, String>{
      if (i.label != null) 'patient': i.label!,
      if (i.count != null) 'count': '${i.count}',
    },
  );

  /// One subject per absence with patients to decide or to call (both desk lines merged).
  static List<GuideSubject> _absences(GuideFacts f) {
    final Map<String, List<DoNowItem>> by = <String, List<DoNowItem>>{};
    for (final DoNowItem i in f.attention) {
      if (i.kind == DoNowKind.absenceDecide || i.kind == DoNowKind.absenceCalls) {
        by.putIfAbsent(i.subjectId, () => <DoNowItem>[]).add(i);
      }
    }
    return <GuideSubject>[
      for (final MapEntry<String, List<DoNowItem>> e in by.entries)
        GuideSubject(
          id: e.key,
          since: e.value
              .map((DoNowItem i) => i.since)
              .reduce((DateTime a, DateTime b) => a.isBefore(b) ? a : b),
          branchId: f.branchId,
          doctorId: e.value.first.doctorId,
          items: e.value,
          values: <String, String>{
            'doctor': e.value.first.label ?? '',
            'count':
                '${e.value.where((DoNowItem i) => i.kind == DoNowKind.absenceDecide).fold<int>(0, (int a, DoNowItem i) => a + (i.count ?? 0))}',
            'calls':
                '${e.value.where((DoNowItem i) => i.kind == DoNowKind.absenceCalls).fold<int>(0, (int a, DoNowItem i) => a + (i.count ?? 0))}',
          },
        ),
    ];
  }

  /// Calls still open this morning (reminder and change calls on the desk).
  static int _openCalls(GuideFacts f) => f.attention
      .where((DoNowItem i) => i.kind == DoNowKind.reminderCall || i.kind == DoNowKind.changeCall)
      .length;

  /// Between a bill's template id and the month in an `expense_due` subject id.
  static const String expenseSubjectSeparator = '@';

  /// The template id an `expense_due` subject names.
  static String expenseTemplateOf(GuideSubject s) => s.id.split(expenseSubjectSeparator).first;

  static String _month(DateTime t) {
    final DateTime d = t.toLocal();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}';
  }

  static String _day(DateTime t) {
    final DateTime d = t.toLocal();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
