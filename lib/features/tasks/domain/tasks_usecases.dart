import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';
import 'package:synapse/features/tasks/domain/task_people.dart';
import 'package:synapse/features/tasks/domain/tasks_repo.dart';

/// Why a task cannot be saved.
abstract final class TaskErrors {
  static const String titleMissing = 'tasks.errors.title_missing';
  static const String assigneeMissing = 'tasks.errors.assignee_missing';
  static const String noteMissing = 'tasks.errors.note_missing';
}

bool _manager(CurrentMember? m) => m == null || m.can(Permission.tasksManage);

Failure? _check(TaskBase t) {
  if (t.title.trim().isEmpty || t.title.trim().length > 120) {
    return const ValidationFailure(field: 'title', messageKey: TaskErrors.titleMissing);
  }
  if ((t.assignTo == TaskAssign.member && t.memberId == null) ||
      (t.assignTo == TaskAssign.role && t.roleId == null)) {
    return const ValidationFailure(field: 'assignee', messageKey: TaskErrors.assigneeMissing);
  }
  return null;
}

class WatchRoutinesUsecase extends StreamUsecase<List<TaskRoutine>, NoParams> {
  const WatchRoutinesUsecase({required this.repo});
  final TasksRepo repo;

  @override
  Stream<Either<Failure, List<TaskRoutine>>> call({required NoParams params}) =>
      repo.watchRoutines();
}

/// Open tasks and the history marked since the given day (yyyy-MM-dd).
class WatchStaffTasksUsecase extends StreamUsecase<List<StaffTask>, String> {
  const WatchStaffTasksUsecase({required this.repo});
  final TasksRepo repo;

  @override
  Stream<Either<Failure, List<StaffTask>>> call({required String params}) =>
      repo.watchTasks(params);
}

class WatchTaskPeopleUsecase extends StreamUsecase<TaskPeople, NoParams> {
  const WatchTaskPeopleUsecase({required this.repo});
  final TasksRepo repo;

  @override
  Stream<Either<Failure, TaskPeople>> call({required NoParams params}) => repo.watchPeople();
}

class TaskEditParams<T extends TaskBase> {
  const TaskEditParams({required this.member, required this.item});
  final CurrentMember? member;
  final T item;
}

/// Needs tasks.manage (the server checks it again).
class SaveStaffTaskUsecase extends MainUsecase<Unit, TaskEditParams<StaffTask>> {
  const SaveStaffTaskUsecase({required this.repo});
  final TasksRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required TaskEditParams<StaffTask> params}) async {
    if (!_manager(params.member)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    final Failure? f = _check(params.item);
    return f != null ? Left<Failure, Unit>(f) : repo.saveTask(params.item);
  }
}

/// Needs tasks.manage (the server checks it again).
class SaveRoutineUsecase extends MainUsecase<Unit, TaskEditParams<TaskRoutine>> {
  const SaveRoutineUsecase({required this.repo});
  final TasksRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required TaskEditParams<TaskRoutine> params}) async {
    if (!_manager(params.member)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    final Failure? f = _check(params.item);
    return f != null ? Left<Failure, Unit>(f) : repo.saveRoutine(params.item);
  }
}

class RoutineActiveParams {
  const RoutineActiveParams({required this.member, required this.id, required this.active});
  final CurrentMember? member;
  final String id;
  final bool active;
}

class SetRoutineActiveUsecase extends MainUsecase<Unit, RoutineActiveParams> {
  const SetRoutineActiveUsecase({required this.repo});
  final TasksRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required RoutineActiveParams params}) async =>
      _manager(params.member)
      ? repo.setRoutineActive(params.id, active: params.active)
      : const Left<Failure, Unit>(NotAllowedFailure());
}

class CancelTaskParams {
  const CancelTaskParams({required this.member, required this.id});
  final CurrentMember? member;
  final String id;
}

class CancelStaffTaskUsecase extends MainUsecase<Unit, CancelTaskParams> {
  const CancelStaffTaskUsecase({required this.repo});
  final TasksRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required CancelTaskParams params}) async =>
      _manager(params.member)
      ? repo.cancelTask(params.id)
      : const Left<Failure, Unit>(NotAllowedFailure());
}

/// Done, or a problem with what happened. A one-off task by its id, or a routine's day.
class MarkTaskParams {
  const MarkTaskParams({required this.status, this.taskId, this.routine, this.date, this.note});

  final TaskStatus status;
  final String? taskId;
  final TaskRoutine? routine;
  final String? date;
  final String? note;
}

class MarkTaskUsecase extends MainUsecase<Unit, MarkTaskParams> {
  const MarkTaskUsecase({required this.repo});
  final TasksRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required MarkTaskParams params}) async {
    final String note = (params.note ?? '').trim();
    if (params.status == TaskStatus.problem && (note.isEmpty || note.length > 500)) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'note', messageKey: TaskErrors.noteMissing),
      );
    }
    if (params.status == TaskStatus.cancelled) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if (params.taskId != null) {
      return repo.markTask(params.taskId!, params.status, note: note);
    }
    if (params.routine != null && params.date != null) {
      return repo.markRoutineDay(params.routine!, params.date!, params.status, note: note);
    }
    return const Left<Failure, Unit>(NotFoundFailure());
  }
}
