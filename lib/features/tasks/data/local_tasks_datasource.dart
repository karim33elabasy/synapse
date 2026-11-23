import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/staff_tasks_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/tasks/data/task_models.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';
import 'package:synapse/features/tasks/domain/task_people.dart';

/// Staff tasks and routines in local SQLite. Every write is synced through `merge_row`, which
/// checks the same rules again (tasks.manage to write, the assignee to mark).
class LocalTasksDatasource {
  const LocalTasksDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  /// The row of one routine's day: the same id on every PC, so two PCs never make two rows.
  String occurrenceId(String routineId, String date) =>
      DeterministicId.of(identity.orgId, 'task:$routineId:$date');

  Stream<List<TaskRoutine>> watchRoutines() => db
      .watch(
        'SELECT * FROM ${Tables.taskRoutines} WHERE deleted_at IS NULL '
        'ORDER BY is_active DESC, COALESCE(due_min, 9999), title COLLATE NOCASE',
      )
      .map((List<DbRow> rows) => rows.map(TaskModels.routine).toList());

  /// Open one-off tasks (any day) and everything marked since [since] (yyyy-MM-dd).
  Stream<List<StaffTask>> watchTasks(String since) => db
      .watch(
        'SELECT * FROM ${Tables.staffTasks} WHERE deleted_at IS NULL AND '
        "((status = 'open' AND routine_id IS NULL) OR due_date >= ?) "
        'ORDER BY due_date DESC, COALESCE(due_min, 9999)',
        parameters: <Object?>[since],
      )
      .map((List<DbRow> rows) => rows.map(TaskModels.task).toList());

  /// Roles and active members, for "assign to" and for showing who did a task.
  Stream<TaskPeople> watchPeople() {
    return db
        .watch(
          'SELECT r.id, r.key, r.name, NULL AS role_id, 0 AS is_member, 0 AS is_system '
          'FROM ${Tables.roles} r WHERE r.deleted_at IS NULL AND ${SystemMember.rolesSql('r')} '
          'UNION ALL '
          'SELECT m.id, NULL, ${SystemMember.nameSql('m')}, m.role_id, 1, COALESCE(m.is_system, 0) '
          'FROM ${Tables.members} m WHERE m.is_active = 1 '
          'UNION ALL '
          'SELECT b.id, NULL, b.name, NULL, 2, 0 FROM ${Tables.branches} b WHERE b.is_active = 1',
        )
        .map((List<DbRow> rows) {
          final List<TaskRole> roles = <TaskRole>[];
          final List<TaskMember> members = <TaskMember>[];
          final List<TaskBranch> branches = <TaskBranch>[];
          for (final DbRow r in rows) {
            final String id = r['id']! as String;
            final String name = (r['name'] as String?) ?? '';
            if (r['is_member'] == 2) {
              branches.add(TaskBranch(id: id, name: name));
            } else if (r['is_member'] == 1) {
              members.add(
                TaskMember(
                  id: id,
                  name: name,
                  roleId: r['role_id'] as String?,
                  isSystem: r['is_system'] == 1,
                ),
              );
            } else {
              roles.add(TaskRole(id: id, key: r['key'] as String?, name: name));
            }
          }
          branches.sort((TaskBranch a, TaskBranch b) => a.name.compareTo(b.name));
          return TaskPeople(roles: roles, members: members, branches: branches);
        });
  }

  Map<String, Object?> _base(TaskBase t) => <String, Object?>{
    TaskCols.title: t.title.trim(),
    TaskCols.note: (t.note ?? '').trim().isEmpty ? null : t.note!.trim(),
    TaskCols.assignTo: t.assignTo.value,
    TaskCols.assigneeMemberId: t.assignTo == TaskAssign.member ? t.memberId : null,
    TaskCols.assigneeRoleId: t.assignTo == TaskAssign.role ? t.roleId : null,
    TaskCols.branchId: t.branchId,
    TaskCols.dueMin: t.dueMin,
    TaskCols.urgent: t.urgent ? 1 : 0,
  };

  Future<bool> _exists(DbTransaction tx, String table, String id) async =>
      await tx.getOptional('SELECT id FROM $table WHERE id = ?', <Object?>[id]) != null;

  /// Adds or changes a one-off task (an empty id = new).
  Future<String> saveTask(StaffTask t) => db.writeTransaction((DbTransaction tx) async {
    final Map<String, Object?> row = <String, Object?>{
      ..._base(t),
      StaffTasksCols.dueDate: t.dueDate,
    };
    if (t.id.isNotEmpty && await _exists(tx, Tables.staffTasks, t.id)) {
      await tx.update(Tables.staffTasks, t.id, row);
      return t.id;
    }
    return tx.insert(Tables.staffTasks, <String, Object?>{
      ...row,
      StaffTasksCols.status: TaskStatus.open.value,
    });
  });

  /// Adds or changes a routine (an empty id = new).
  Future<String> saveRoutine(TaskRoutine r) => db.writeTransaction((DbTransaction tx) async {
    final Map<String, Object?> row = <String, Object?>{
      ..._base(r),
      TaskRoutinesCols.weekdays: jsonEncode(r.weekdays),
      TaskRoutinesCols.isActive: r.active ? 1 : 0,
      TaskRoutinesCols.startsOn: r.startsOn,
      TaskRoutinesCols.endsOn: r.endsOn,
    };
    if (r.id.isNotEmpty && await _exists(tx, Tables.taskRoutines, r.id)) {
      await tx.update(Tables.taskRoutines, r.id, row);
      return r.id;
    }
    return tx.insert(Tables.taskRoutines, row);
  });

  /// Turns a routine off (or on again). Nothing is deleted.
  Future<void> setRoutineActive(String id, {required bool active}) => db.writeTransaction(
    (DbTransaction tx) => tx.update(Tables.taskRoutines, id, <String, Object?>{
      TaskRoutinesCols.isActive: active ? 1 : 0,
    }),
  );

  /// Takes a one-off task off the list (kept, marked cancelled).
  Future<void> cancelTask(String id) => db.writeTransaction(
    (DbTransaction tx) => tx.update(Tables.staffTasks, id, <String, Object?>{
      StaffTasksCols.status: TaskStatus.cancelled.value,
    }),
  );

  Map<String, Object?> _mark(TaskStatus status, String? note) => <String, Object?>{
    StaffTasksCols.status: status.value,
    StaffTasksCols.doneBy: status == TaskStatus.open ? null : identity.memberId,
    StaffTasksCols.doneAt: status == TaskStatus.open ? null : clock.now().toUtc().toIso8601String(),
    StaffTasksCols.problemNote: status == TaskStatus.problem ? note?.trim() : null,
  };

  /// Marks a one-off task done or a problem (with what happened).
  Future<void> markTask(String id, TaskStatus status, {String? note}) => db.writeTransaction(
    (DbTransaction tx) => tx.update(Tables.staffTasks, id, _mark(status, note)),
  );

  /// Marks one day of a routine: its row is made the first time (same id on every PC).
  Future<void> markRoutineDay(TaskRoutine r, String date, TaskStatus status, {String? note}) =>
      db.writeTransaction((DbTransaction tx) async {
        final String id = occurrenceId(r.id, date);
        if (await _exists(tx, Tables.staffTasks, id)) {
          await tx.update(Tables.staffTasks, id, _mark(status, note));
          return;
        }
        await tx.insert(Tables.staffTasks, <String, Object?>{
          CommonCols.id: id,
          ..._base(r),
          StaffTasksCols.routineId: r.id,
          StaffTasksCols.dueDate: date,
          ..._mark(status, note),
        });
      });
}
