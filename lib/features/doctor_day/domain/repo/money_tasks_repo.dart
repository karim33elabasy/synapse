import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/money_task.dart';

/// The money of moved or sent-home patients kept until a manager approves it (`money_tasks`), and
/// what the money step needs to run only once.
abstract class MoneyTasksRepo {
  /// The waiting steps of a branch, with the manager's answer, live.
  Stream<Either<Failure, List<MoneyTask>>> watchBranch(String branchId);

  /// The waiting steps of one patient, live.
  Stream<Either<Failure, List<MoneyTask>>> watchPatient(String contactId);

  /// One step as it is now (null when it is not on this PC).
  Future<Either<Failure, MoneyTask?>> get(String id);

  /// Keeps a new step, or the new choice of a waiting one.
  Future<Either<Failure, Unit>> save(MoneyTask task);

  /// Done by this member now, or dropped.
  Future<Either<Failure, Unit>> mark(String id, MoneyTaskStatus status);

  /// Which of [ids] (payment or bill-void ids) are already written on this PC.
  Future<Either<Failure, Set<String>>> existing(List<String> ids);

  /// The payments of [ids] written on this PC, with what was given back from each.
  Future<Either<Failure, List<PaidPayment>>> payments(List<String> ids);
}
