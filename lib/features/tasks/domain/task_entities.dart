import 'package:equatable/equatable.dart';

/// Who a task is for: one person, everyone with a role (e.g. all receptionists), or everyone at
/// the branch.
enum TaskAssign {
  member('member'),
  role('role'),
  branch('branch');

  const TaskAssign(this.value);
  final String value;

  static TaskAssign fromWire(Object? v) {
    for (final TaskAssign a in values) {
      if (a.value == v) {
        return a;
      }
    }
    return TaskAssign.role;
  }
}

enum TaskStatus {
  open('open'),
  done('done'),
  problem('problem'),
  cancelled('cancelled');

  const TaskStatus(this.value);
  final String value;

  static TaskStatus fromWire(Object? v) {
    for (final TaskStatus s in values) {
      if (s.value == v) {
        return s;
      }
    }
    return TaskStatus.open;
  }
}

/// The member looking at their tasks: who they are, their role and the branch they work at.
class TaskViewer extends Equatable {
  const TaskViewer({required this.memberId, required this.branchId, this.roleId});

  final String memberId;
  final String branchId;
  final String? roleId;

  @override
  List<Object?> get props => <Object?>[memberId, branchId, roleId];
}

/// What a routine and a task share: the words, for whom, when and how urgent.
abstract class TaskBase extends Equatable {
  const TaskBase({
    required this.id,
    required this.title,
    this.note,
    this.assignTo = TaskAssign.role,
    this.memberId,
    this.roleId,
    this.branchId,
    this.dueMin,
    this.urgent = false,
  });

  final String id;
  final String title;
  final String? note;
  final TaskAssign assignTo;
  final String? memberId;
  final String? roleId;

  /// Only at this branch; null = every branch.
  final String? branchId;

  /// Minutes since midnight; null = any time that day.
  final int? dueMin;
  final bool urgent;

  /// Assigned to [v]: to them, to their role, or to everyone, and at their branch.
  bool isFor(TaskViewer v) {
    if (branchId != null && branchId != v.branchId) {
      return false;
    }
    return switch (assignTo) {
      TaskAssign.member => memberId == v.memberId,
      TaskAssign.role => roleId != null && roleId == v.roleId,
      TaskAssign.branch => true,
    };
  }
}

/// A task done every day (or on some weekdays), with or without a time.
class TaskRoutine extends TaskBase {
  const TaskRoutine({
    required super.id,
    required super.title,
    super.note,
    super.assignTo,
    super.memberId,
    super.roleId,
    super.branchId,
    super.dueMin,
    super.urgent,
    this.weekdays = const <int>[],
    this.active = true,
    this.startsOn,
    this.endsOn,
  });

  /// ISO weekdays (1 Monday .. 7 Sunday); empty = every day.
  final List<int> weekdays;
  final bool active;

  /// yyyy-MM-dd, both optional.
  final String? startsOn;
  final String? endsOn;

  /// Whether the routine is due on [date] (yyyy-MM-dd) that is an ISO [weekday].
  bool occursOn(String date, int weekday) {
    if (!active) {
      return false;
    }
    if (startsOn != null && date.compareTo(startsOn!) < 0) {
      return false;
    }
    if (endsOn != null && date.compareTo(endsOn!) > 0) {
      return false;
    }
    return weekdays.isEmpty || weekdays.contains(weekday);
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    title,
    note,
    assignTo,
    memberId,
    roleId,
    branchId,
    dueMin,
    urgent,
    weekdays,
    active,
    startsOn,
    endsOn,
  ];
}

/// A one-off task, or one day of a routine once someone marked it.
class StaffTask extends TaskBase {
  const StaffTask({
    required super.id,
    required super.title,
    required this.dueDate,
    super.note,
    super.assignTo,
    super.memberId,
    super.roleId,
    super.branchId,
    super.dueMin,
    super.urgent,
    this.routineId,
    this.status = TaskStatus.open,
    this.doneBy,
    this.doneAt,
    this.problemNote,
    this.createdBy,
  });

  /// yyyy-MM-dd.
  final String dueDate;
  final String? routineId;
  final TaskStatus status;
  final String? doneBy;
  final DateTime? doneAt;
  final String? problemNote;
  final String? createdBy;

  @override
  List<Object?> get props => <Object?>[
    id,
    title,
    note,
    assignTo,
    memberId,
    roleId,
    branchId,
    dueMin,
    urgent,
    dueDate,
    routineId,
    status,
    doneBy,
    doneAt,
    problemNote,
    createdBy,
  ];
}

/// A routine's day, ready to mark: the routine and, when someone marked it, its row.
class RoutineDay {
  const RoutineDay({required this.routine, required this.date, this.marked});

  final TaskRoutine routine;
  final String date;
  final StaffTask? marked;
}
