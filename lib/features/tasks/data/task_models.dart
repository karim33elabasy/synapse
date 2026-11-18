import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/staff_tasks_cols.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';

/// Reads routines and tasks from local rows.
abstract final class TaskModels {
  static int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

  static bool _bool(Object? v, {bool fallback = false}) =>
      v == null ? fallback : (v == 1 || v == true || v == '1' || v == 'true');

  static String? _text(Object? v) => v is String && v.isNotEmpty ? v : null;

  static List<int> weekdays(Object? raw) {
    if (raw is! String || raw.isEmpty) {
      return const <int>[];
    }
    try {
      final Object? v = jsonDecode(raw);
      return v is List
          ? <int>[
              for (final Object? d in v)
                if (d is num && d >= 1 && d <= 7) d.toInt(),
            ]
          : const <int>[];
    } on FormatException {
      return const <int>[];
    }
  }

  static TaskRoutine routine(DbRow r) => TaskRoutine(
    id: r[CommonCols.id]! as String,
    title: (r[TaskCols.title] as String?) ?? '',
    note: _text(r[TaskCols.note]),
    assignTo: TaskAssign.fromWire(r[TaskCols.assignTo]),
    memberId: _text(r[TaskCols.assigneeMemberId]),
    roleId: _text(r[TaskCols.assigneeRoleId]),
    branchId: _text(r[TaskCols.branchId]),
    dueMin: _int(r[TaskCols.dueMin]),
    urgent: _bool(r[TaskCols.urgent]),
    weekdays: weekdays(r[TaskRoutinesCols.weekdays]),
    active: _bool(r[TaskRoutinesCols.isActive], fallback: true),
    startsOn: _text(r[TaskRoutinesCols.startsOn]),
    endsOn: _text(r[TaskRoutinesCols.endsOn]),
  );

  static StaffTask task(DbRow r) => StaffTask(
    id: r[CommonCols.id]! as String,
    title: (r[TaskCols.title] as String?) ?? '',
    dueDate: (r[StaffTasksCols.dueDate] as String?) ?? '',
    note: _text(r[TaskCols.note]),
    assignTo: TaskAssign.fromWire(r[TaskCols.assignTo]),
    memberId: _text(r[TaskCols.assigneeMemberId]),
    roleId: _text(r[TaskCols.assigneeRoleId]),
    branchId: _text(r[TaskCols.branchId]),
    dueMin: _int(r[TaskCols.dueMin]),
    urgent: _bool(r[TaskCols.urgent]),
    routineId: _text(r[StaffTasksCols.routineId]),
    status: TaskStatus.fromWire(r[StaffTasksCols.status]),
    doneBy: _text(r[StaffTasksCols.doneBy]),
    doneAt: DateTime.tryParse((r[StaffTasksCols.doneAt] as String?) ?? ''),
    problemNote: _text(r[StaffTasksCols.problemNote]),
    createdBy: _text(r[CommonCols.createdBy]),
  );
}
