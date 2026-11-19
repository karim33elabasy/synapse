import 'dart:async';
import 'dart:math' as math;

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/staff_tasks_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/region/call_reminders.dart';
import 'package:synapse/core/region/clinic_rules_repo_impl.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/call_items/data/call_items_sql.dart';
import 'package:synapse/features/desk/data/desk_sql.dart';
import 'package:synapse/features/desk/domain/duties.dart';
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
  };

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
}
