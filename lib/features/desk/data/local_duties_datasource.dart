import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/staff_tasks_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/core/db/request_hold.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/region/call_reminders.dart';
import 'package:synapse/core/region/clinic_rules_repo_impl.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/call_items/data/call_items_sql.dart';
import 'package:synapse/features/desk/data/desk_sql.dart';
import 'package:synapse/features/desk/data/message_duties_sql.dart';
import 'package:synapse/features/desk/domain/duties.dart';
import 'package:synapse/features/desk/domain/message_duties.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/tasks/data/task_models.dart';

/// Reads the member's tasks and the reminder calls for the Desk, and records a call's outcome.
class LocalDutiesDatasource {
  const LocalDutiesDatasource({required this.db, required this.clock, required this.identity});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  /// The bookings a reminder can be due for: from the day after-visit calls still show, up to the
  /// furthest day a before-booking call already starts.
  static (DateTime, DateTime)? reminderRange(List<CallReminder> reminders, DateTime day) {
    if (reminders.isEmpty) {
      return null;
    }
    int ahead = 0;
    int back = 0;
    for (final CallReminder r in reminders) {
      final int days = (r.offset.inMinutes / (24 * 60)).ceil();
      if (r.when == ReminderWhen.before) {
        ahead = math.max(ahead, days + 1);
      } else {
        back = math.max(back, days + (kAfterCallKeepMin / (24 * 60)).ceil() + 1);
      }
    }
    return (day.subtract(Duration(days: back)), day.add(Duration(days: ahead)));
  }

  Stream<DeskDuties> watch({
    required String branchId,
    required String memberId,
    required DateTime day,
  }) {
    final String today = ScheduleModel.formatDate(day);
    final Map<String, List<DbRow>> latest = <String, List<DbRow>>{};
    final StreamController<DeskDuties> out = StreamController<DeskDuties>();
    final Map<String, StreamSubscription<List<DbRow>>> subs =
        <String, StreamSubscription<List<DbRow>>>{};
    List<CallReminder> reminders = const <CallReminder>[];
    (DateTime, DateTime)? range;

    void emit() {
      if (out.isClosed || !latest.keys.toSet().containsAll(_fixed)) {
        return;
      }
      if (reminders.isNotEmpty && (latest['appts'] == null || latest['calls'] == null)) {
        return;
      }
      final String? role = latest['role']!.isEmpty
          ? null
          : latest['role']!.first['role_id'] as String?;
      out.add(
        DeskDuties(
          tasks: latest['tasks']!.map(TaskModels.task).toList(),
          routines: latest['routines']!.map(TaskModels.routine).toList(),
          myRoleId: role,
          reminders: reminders,
          reminderAppts: reminders.isEmpty
              ? const <AppointmentEntity>[]
              : latest['appts']!.map(AppointmentModel.fromRow).toList(),
          calls: reminders.isEmpty
              ? const <ReminderCallLite>[]
              : <ReminderCallLite>[
                  for (final DbRow c in latest['calls']!)
                    ReminderCallLite(
                      appointmentId: c['appointment_id']! as String,
                      ruleKey: (c['rule_key'] as String?) ?? '',
                      outcome: (c['outcome'] as String?) ?? '',
                      calledAt: DateTime.tryParse((c['called_at'] as String?) ?? '') ?? clock.now(),
                    ),
                ],
          callItems: CallItemsSql.items(latest['items']!, latest['tries']!, now: clock.now()),
          absenceNeeds: <AbsenceNeed>[
            for (final DbRow r in latest['needs']!)
              AbsenceNeed(
                absenceId: r['absence_id']! as String,
                doctorId: (r['doctor_id'] as String?) ?? '',
                doctorName: (r['doctor_name'] as String?) ?? '',
                undecided: (r['n'] as num?)?.toInt() ?? 0,
              ),
          ],
          messages: messageDuties(
            conversations: latest['conv']!,
            hot: latest['hot']!,
            unreachable: latest['unreach']!,
            manual: latest['manual']!,
            limit: latest['limit']!,
            flowCalls: latest['flowcalls']!,
            webRequests: latest['webreq']!,
            ratingChecks: latest['ratings']!,
          ),
        ),
      );
    }

    void listen(String key, String sql, List<Object?> params) {
      unawaited(subs.remove(key)?.cancel());
      latest.remove(key);
      subs[key] = db.watch(sql, parameters: params).listen((List<DbRow> rows) {
        latest[key] = rows;
        emit();
      }, onError: out.addError);
    }

    void onSettings(List<DbRow> rows) {
      final Map<String, dynamic> settings = rows.isEmpty
          ? const <String, dynamic>{}
          : ClinicRulesRepoImpl.parseSettings(rows.first['settings'] as String?);
      final List<CallReminder> next = CallReminder.listFrom(settings['call_reminders']);
      final (DateTime, DateTime)? nextRange = reminderRange(next, day);
      reminders = next;
      if (nextRange == null) {
        range = null;
        for (final String k in <String>['appts', 'calls']) {
          unawaited(subs.remove(k)?.cancel());
          latest.remove(k);
        }
      } else if (range != nextRange) {
        range = nextRange;
        final String from = ScheduleModel.formatDate(nextRange.$1);
        final String to = ScheduleModel.formatDate(nextRange.$2);
        listen('appts', DeskSql.reminderAppointments, <Object?>[branchId, from, to]);
        listen('calls', DeskSql.reminderCalls, <Object?>[branchId, branchId, from, to]);
      }
      latest['settings'] = rows;
      emit();
    }

    out.onListen = () {
      subs['settings'] = db.watch(DeskSql.orgSettings).listen(onSettings, onError: out.addError);
      listen('role', DeskSql.myRole, <Object?>[memberId]);
      listen('routines', DeskSql.routines, const <Object?>[]);
      listen('tasks', DeskSql.tasks, <Object?>[today, today]);
      // Call items of the last two days and later (the change may be for a coming day).
      final String from = ScheduleModel.formatDate(day.subtract(const Duration(days: 2)));
      listen('items', CallItemsSql.openOfBranch, <Object?>[branchId, from]);
      listen('tries', CallItemsSql.triesOfBranch, <Object?>[branchId, from]);
      // specs/011 R16: the absences with patients still without a choice.
      listen('needs', DeskSql.absenceNeeds, <Object?>[today, branchId, today]);
      // specs/016 US5: the message lines (the Inbox tables are empty where the member cannot see
      // them).
      listen('conv', MessageDutiesSql.conversations, const <Object?>[]);
      listen('hot', MessageDutiesSql.hotLeads, const <Object?>[]);
      listen('unreach', MessageDutiesSql.unreachable, const <Object?>[]);
      listen('manual', MessageDutiesSql.manual, const <Object?>[]);
      listen('limit', MessageDutiesSql.replyLimit, const <Object?>[]);
      // specs/017: the flows' calls and the ratings to check.
      listen('flowcalls', MessageDutiesSql.flowCalls, const <Object?>[]);
      listen('ratings', MessageDutiesSql.ratingChecks, const <Object?>[]);
      // specs/024: booking requests from the website (rows only reach holders of appointments.manage).
      listen('webreq', MessageDutiesSql.webRequests, const <Object?>[]);
    };
    out.onCancel = () async {
      for (final StreamSubscription<List<DbRow>> s in subs.values) {
        await s.cancel();
      }
      await out.close();
    };
    return out.stream;
  }

  static const Set<String> _fixed = <String>{
    'settings',
    'role',
    'routines',
    'tasks',
    'items',
    'tries',
    'needs',
    'conv',
    'hot',
    'unreach',
    'manual',
    'limit',
    'flowcalls',
    'webreq',
    'ratings',
  };

  /// A time from SQLite (`datetime()` text is UTC without a zone) or an ISO stamp, as UTC.
  static DateTime? utc(Object? v) {
    if (v is! String || v.isEmpty) {
      return null;
    }
    final bool bare = RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}(:\d{2})?$').hasMatch(v);
    return DateTime.tryParse(bare ? '${v.replaceFirst(' ', 'T')}Z' : v)?.toUtc();
  }

  static DateTime? _later(DateTime? a, DateTime? b) =>
      a == null ? b : (b == null || a.isAfter(b) ? a : b);

  /// The rows of [MessageDutiesSql] as the Desk's message duties.
  static MessageDuties messageDuties({
    required List<DbRow> conversations,
    required List<DbRow> hot,
    required List<DbRow> unreachable,
    required List<DbRow> manual,
    required List<DbRow> limit,
    List<DbRow> flowCalls = const <DbRow>[],
    List<DbRow> webRequests = const <DbRow>[],
    List<DbRow> ratingChecks = const <DbRow>[],
  }) => MessageDuties(
    replyLimitMinutes: limit.isEmpty
        ? kDefaultReplyLimitMinutes
        : ((limit.first['n'] as num?)?.toInt() ?? kDefaultReplyLimitMinutes),
    conversations: <ConversationDuty>[
      for (final DbRow r in conversations)
        ConversationDuty(
          conversationId: r['id']! as String,
          address: (r['address'] as String?) ?? '',
          contactId: r['contact_id'] as String?,
          name: r['full_name'] as String?,
          waitingSince: utc(r['waiting_since']),
          windowEndsAt: utc(r['window_ends_at']),
          freeEndsAt: utc(r['free_ends_at']),
          lastOurs: r['last_direction'] == 'out',
          lastMessageAt: utc(r['last_message_at']),
          pendingPhone: r['pending_phone'] as String?,
        ),
    ],
    hotLeads: <HotLeadDuty>[
      for (final DbRow r in hot)
        HotLeadDuty(
          contactId: r['id']! as String,
          name: (r['full_name'] as String?) ?? '',
          conversationId: r['conversation_id'] as String?,
          hotSince: utc(r['hot_since']),
          lastContactAt: _later(utc(r['last_out']), utc(r['last_outcome'])),
        ),
    ],
    unreachable: <UnreachableDuty>[
      for (final DbRow r in unreachable)
        UnreachableDuty(
          contactId: r['id']! as String,
          name: (r['full_name'] as String?) ?? '',
          phone: (r['phone'] as String?) ?? '',
          since: utc(r['since']),
        ),
    ],
    manual: <ManualDuty>[
      for (final DbRow r in manual)
        if (r['contact_id'] is String)
          ManualDuty(
            messageId: r['id']! as String,
            contactId: r['contact_id']! as String,
            name: (r['full_name'] as String?) ?? '',
            phone: (r['phone'] as String?) ?? '',
            text: (r['body'] as String?) ?? '',
            createdAt: utc(r['occurred_at']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
            flow: BothNames.of(r['flow_en'] as String?, r['flow_ar'] as String?),
          ),
    ],
    flowCalls: <FlowCallDuty>[
      for (final DbRow r in flowCalls)
        FlowCallDuty(
          taskId: r['id']! as String,
          contactId: r['contact_id']! as String,
          name: (r['full_name'] as String?) ?? '',
          phone: r['phone'] as String?,
          dueAt: utc(r['due_at']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
          topic: BothNames.of(r['title_en'] as String?, r['title_ar'] as String?),
          note: r['note'] as String?,
          roleId: r['role_id'] as String?,
          flow: BothNames.of(r['flow_en'] as String?, r['flow_ar'] as String?),
          suggestionKey: r['suggestion_key'] as String?,
        ),
    ],
    webRequests: <WebRequestDuty>[for (final DbRow r in webRequests) _webRequest(r)],
    ratingChecks: <RatingCheckDuty>[
      for (final DbRow r in ratingChecks)
        RatingCheckDuty(
          conversationId: r['id']! as String,
          who: ((r['full_name'] as String?) ?? '').trim().isEmpty
              ? (r['address'] as String?) ?? ''
              : r['full_name']! as String,
          ratedAt: utc(r['rating_at']),
        ),
    ],
  );

  /// One open website request: what the person asked for is in the task's `data` (specs/024).
  static WebRequestDuty _webRequest(DbRow r) {
    Map<String, dynamic> data = const <String, dynamic>{};
    final Object? raw = r['data'];
    if (raw is String && raw.isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          data = decoded;
        }
      } on FormatException {
        data = const <String, dynamic>{};
      }
    }
    String? text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
    return WebRequestDuty(
      taskId: r['id']! as String,
      contactId: r['contact_id']! as String,
      name: (r['full_name'] as String?) ?? text(data['name']) ?? '',
      phone: (r['phone'] as String?) ?? text(data['phone']),
      createdAt: utc(r['created_at']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      note: text(r['note']),
      doctorId: text(data['doctor_id']),
      doctorName: text(r['doctor_name']),
      serviceName: text(r['item_name']),
      day: text(data['day']),
      heldId: text(r['held_id']),
      heldDate: text(r['held_date']),
      heldStarts: text(r['held_starts']),
      urgent: data['urgent'] == true,
      typedName: text(data['name']),
      person: text(data['person']),
      fileName: text(data['file_name']),
      nameDiffers: data['name_differs'] == true,
      samePhone: data['same_phone'] is num ? (data['same_phone'] as num).toInt() : 0,
      repeat: data['repeat'] is num ? (data['repeat'] as num).toInt() : 1,
      upcomingDate: data['upcoming'] is Map<String, dynamic>
          ? text((data['upcoming'] as Map<String, dynamic>)['date'])
          : null,
      forOther: data['for_other'] == true,
      relation: text(data['relation']),
      ownerName: text(data['owner_name']),
      askReception: data['ask_reception'] == true,
    );
  }

  /// Keeps one call attempt: who phoned, when, what came of it.
  Future<void> recordCall({
    required AppointmentEntity appointment,
    required String ruleKey,
    required String outcome,
    String? note,
  }) => db.writeTransaction((DbTransaction tx) async {
    final String n = (note ?? '').trim();
    await tx.insert(Tables.reminderCalls, <String, Object?>{
      ReminderCallsCols.branchId: appointment.branchId,
      ReminderCallsCols.appointmentId: appointment.id,
      ReminderCallsCols.contactId: appointment.contactId,
      ReminderCallsCols.ruleKey: ruleKey,
      ReminderCallsCols.outcome: outcome,
      ReminderCallsCols.note: n.isEmpty ? null : n,
      ReminderCallsCols.calledAt: clock.now().toUtc().toIso8601String(),
      ReminderCallsCols.calledBy: identity.memberId,
    });
  });

  /// Keeps what came of a message task. A flow's call ([flowTaskId], specs/017) writes the task's
  /// outcome, which uploads through `merge_row`; the server then moves the flow on (`engine_task_outcome`)
  /// and records the event itself. Any other line keeps an event on the person (insert-only, uploaded with
  /// the other history rows): the person's timeline shows it and the hot-lead line leaves.
  Future<void> recordMessageOutcome({
    required String contactId,
    required String task,
    required String outcome,
    String? note,
    String? conversationId,
    String? flowTaskId,
  }) => db.writeTransaction((DbTransaction tx) async {
    final String n = (note ?? '').trim();
    if (flowTaskId != null) {
      await tx.update(Tables.flowTasks, flowTaskId, <String, Object?>{
        FlowTasksCols.status: 'done',
        FlowTasksCols.outcome: outcome,
        FlowTasksCols.outcomeNote: n.isEmpty ? null : n,
        FlowTasksCols.doneBy: identity.memberId,
        FlowTasksCols.doneAt: clock.now().toUtc().toIso8601String(),
      });
      // A website request that holds a place (specs/024 FR-034a): confirmed it is a booking, declined the
      // place is free, at once on this PC (the server settles the hold from the task).
      if (outcome == 'booked' || outcome == 'declined') {
        await RequestHold.settleOfTask(
          tx,
          taskId: flowTaskId,
          booked: outcome == 'booked',
          reason: n.isEmpty ? null : n,
          now: clock.now().toUtc(),
        );
      }
      return;
    }
    await tx.insertEvent(
      contactId: contactId,
      typeKey: EventKeys.messageTaskOutcome,
      data: <String, Object?>{
        'task': task,
        'outcome': outcome,
        if (n.isNotEmpty) 'note': n,
        'conversation_id': ?conversationId,
      },
    );
  });
}
