import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';
import 'package:synapse/features/tasks/domain/task_people.dart';

/// Staff tasks and daily routines (local first; synced through merge_row).
abstract class TasksRepo {
  Stream<Either<Failure, List<TaskRoutine>>> watchRoutines();

  /// Open one-off tasks, and everything marked since [since] (yyyy-MM-dd).
  Stream<Either<Failure, List<StaffTask>>> watchTasks(String since);

  Stream<Either<Failure, TaskPeople>> watchPeople();

  Future<Either<Failure, Unit>> saveTask(StaffTask task);

  Future<Either<Failure, Unit>> saveRoutine(TaskRoutine routine);

  Future<Either<Failure, Unit>> setRoutineActive(String id, {required bool active});

  Future<Either<Failure, Unit>> cancelTask(String id);

  Future<Either<Failure, Unit>> markTask(String id, TaskStatus status, {String? note});

  Future<Either<Failure, Unit>> markRoutineDay(
    TaskRoutine routine,
    String date,
    TaskStatus status, {
    String? note,
  });
}
