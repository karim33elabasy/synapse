import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/tasks/data/local_tasks_datasource.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';
import 'package:synapse/features/tasks/domain/task_people.dart';
import 'package:synapse/features/tasks/domain/tasks_repo.dart';

class TasksRepoImpl with RepoExecutor implements TasksRepo {
  const TasksRepoImpl(this.local);

  final LocalTasksDatasource local;

  @override
  Stream<Either<Failure, List<TaskRoutine>>> watchRoutines() =>
      executeStream<List<TaskRoutine>>(local.watchRoutines);

  @override
  Stream<Either<Failure, List<StaffTask>>> watchTasks(String since) =>
      executeStream<List<StaffTask>>(() => local.watchTasks(since));

  @override
  Stream<Either<Failure, TaskPeople>> watchPeople() => executeStream<TaskPeople>(local.watchPeople);

  @override
  Future<Either<Failure, Unit>> saveTask(StaffTask task) => execute<Unit>(() async {
    await local.saveTask(task);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> saveRoutine(TaskRoutine routine) => execute<Unit>(() async {
    await local.saveRoutine(routine);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setRoutineActive(String id, {required bool active}) =>
      execute<Unit>(() async {
        await local.setRoutineActive(id, active: active);
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> cancelTask(String id) => execute<Unit>(() async {
    await local.cancelTask(id);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> markTask(String id, TaskStatus status, {String? note}) =>
      execute<Unit>(() async {
        await local.markTask(id, status, note: note);
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> markRoutineDay(
    TaskRoutine routine,
    String date,
    TaskStatus status, {
    String? note,
  }) => execute<Unit>(() async {
    await local.markRoutineDay(routine, date, status, note: note);
    return unit;
  });
}
