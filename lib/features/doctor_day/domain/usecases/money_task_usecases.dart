import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/money_task.dart';
import 'package:synapse/features/doctor_day/domain/repo/money_tasks_repo.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';

/// Who may finish a waiting money step, and with which approvals. Pure.
abstract class MoneyTaskRules {
  /// The permissions the step's money rows need when no approval stands in.
  static Set<Permission> needs(MoneyTask t) => <Permission>{
    if (t.paid.payments.any((PaidPayment p) => p.netMinor > 0) ||
        t.choice == MoneyChoice.refundDifference)
      Permission.billingRefund,
    if (t.paid.invoiceIds.isNotEmpty) Permission.billingVoid,
    if (t.choice == MoneyChoice.collectDifference && t.differenceMinor > 0)
      Permission.billingCollect,
  };

  /// The member who asked uses the manager's approvals; anyone else needs every permission.
  static bool usesApprovals(CurrentMember? m, MoneyTask t) =>
      m != null && m.memberId == t.requestedBy && t.answer == MoneyAnswer.approved;

  /// The step is approved, still waiting, and [m] can finish it now.
  static bool canFinish(CurrentMember? m, MoneyTask t) {
    if (m == null || !t.isReady) {
      return false;
    }
    return usesApprovals(m, t) || needs(t).every(m.can);
  }

  /// The words of a "Do now" row: give money back, or take the difference.
  static bool collects(MoneyTask t) => t.choice == MoneyChoice.collectDifference;
}

/// Keeps the money step of a patient while a manager is asked, so it can be finished anywhere.
class SaveMoneyTaskUsecase extends MainUsecase<Unit, MoneyTask> {
  const SaveMoneyTaskUsecase({required this.repo});

  final MoneyTasksRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required MoneyTask params}) => repo.save(params);
}

class WatchBranchMoneyTasksUsecase extends StreamUsecase<List<MoneyTask>, String> {
  const WatchBranchMoneyTasksUsecase({required this.repo});

  final MoneyTasksRepo repo;

  @override
  Stream<Either<Failure, List<MoneyTask>>> call({required String params}) =>
      repo.watchBranch(params);
}

class WatchPatientMoneyTasksUsecase extends StreamUsecase<List<MoneyTask>, String> {
  const WatchPatientMoneyTasksUsecase({required this.repo});

  final MoneyTasksRepo repo;

  @override
  Stream<Either<Failure, List<MoneyTask>>> call({required String params}) =>
      repo.watchPatient(params);
}

/// "Finish": runs the money step once approved (the asker with the manager's approvals, or a member
/// with the permissions), then marks it done. Every money row has its own id from the step, so a
/// second run (another PC, a double tap) writes nothing new.
class FinishMoneyTaskUsecase
    extends MainUsecase<Unit, ({CurrentMember? member, String taskId})> {
  const FinishMoneyTaskUsecase({required this.repo, required this.settle});

  final MoneyTasksRepo repo;
  final SettleMoneyUsecase settle;

  @override
  Future<Either<Failure, Unit>> call({
    required ({CurrentMember? member, String taskId}) params,
  }) async {
    final Either<Failure, MoneyTask?> got = await repo.get(params.taskId);
    if (got.isLeft()) {
      return got.map((_) => unit);
    }
    final MoneyTask? t = got.getOrElse(() => null);
    if (t == null) {
      return const Left<Failure, Unit>(NotFoundFailure());
    }
    if (!t.isWaiting) {
      return const Right<Failure, Unit>(unit);
    }
    if (!MoneyTaskRules.canFinish(params.member, t)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    final Either<Failure, Unit> r = await settle(
      params: SettleMoneyParams(
        member: params.member,
        paid: t.paid,
        choice: t.choice,
        reasonText: t.reasonText,
        differenceMinor: t.differenceMinor,
        approvals: MoneyTaskRules.usesApprovals(params.member, t)
            ? t.approvals
            : const <String, String>{},
        ids: t.ids,
      ),
    );
    if (r.isLeft()) {
      return r;
    }
    return repo.mark(t.id, MoneyTaskStatus.done);
  }
}

/// "Leave it": the manager said no, or the money was settled another way.
class DropMoneyTaskUsecase extends MainUsecase<Unit, String> {
  const DropMoneyTaskUsecase({required this.repo});

  final MoneyTasksRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required String params}) =>
      repo.mark(params, MoneyTaskStatus.dropped);
}
