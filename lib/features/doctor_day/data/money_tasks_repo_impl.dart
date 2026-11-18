import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/doctor_day/data/local_money_tasks_datasource.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/money_task.dart';
import 'package:synapse/features/doctor_day/domain/repo/money_tasks_repo.dart';

class MoneyTasksRepoImpl with RepoExecutor implements MoneyTasksRepo {
  const MoneyTasksRepoImpl({required this.datasource});

  final LocalMoneyTasksDatasource datasource;

  @override
  Stream<Either<Failure, List<MoneyTask>>> watchBranch(String branchId) =>
      executeStream<List<MoneyTask>>(() => datasource.watchBranch(branchId));

  @override
  Stream<Either<Failure, List<MoneyTask>>> watchPatient(String contactId) =>
      executeStream<List<MoneyTask>>(() => datasource.watchPatient(contactId));

  @override
  Future<Either<Failure, MoneyTask?>> get(String id) =>
      execute<MoneyTask?>(() => datasource.get(id));

  @override
  Future<Either<Failure, Unit>> save(MoneyTask task) => execute<Unit>(() async {
    await datasource.save(task);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> mark(String id, MoneyTaskStatus status) =>
      execute<Unit>(() async {
        await datasource.mark(id, status);
        return unit;
      });

  @override
  Future<Either<Failure, Set<String>>> existing(List<String> ids) =>
      execute<Set<String>>(() => datasource.existing(ids));

  @override
  Future<Either<Failure, List<PaidPayment>>> payments(List<String> ids) =>
      execute<List<PaidPayment>>(() => datasource.payments(ids));
}
