import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/doctor_pay/data/local_doctor_pay_datasource.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_repo.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';

class DoctorPayRepoImpl with RepoExecutor implements DoctorPayRepo {
  const DoctorPayRepoImpl({required this.local});

  final LocalDoctorPayDatasource local;

  @override
  Stream<Either<Failure, List<PayPlan>>> watchPlans(String doctorId) =>
      executeStream(() => local.watchPlans(doctorId));

  @override
  Stream<Either<Failure, List<PayRule>>> watchRules(String doctorId) =>
      executeStream(() => local.watchRules(doctorId));

  @override
  Stream<Either<Failure, List<Earning>>> watchEarnings(PayRange range) =>
      executeStream(() => local.watchEarnings(range));

  @override
  Stream<Either<Failure, List<DoctorMoney>>> watchMoney(PayRange range) =>
      executeStream(() => local.watchMoney(range));

  @override
  Stream<Either<Failure, List<ShiftWorked>>> watchShifts(PayRange range) =>
      executeStream(() => local.watchShifts(range));

  @override
  Stream<Either<Failure, String?>> watchLastPayout(String doctorId) =>
      executeStream(() => local.watchLastPayout(doctorId));

  @override
  Future<Either<Failure, String?>> lastPayout(String doctorId) =>
      execute<String?>(() => local.lastPayout(doctorId));

  @override
  Stream<Either<Failure, PayLedger>> watchLedger(PayRange range) =>
      executeStream(() => local.watchLedger(range));

  @override
  Future<Either<Failure, Unit>> savePlan(PayPlan plan) => execute<Unit>(() async {
    await local.savePlan(plan);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> saveRule(PayRule rule) => execute<Unit>(() async {
    await local.saveRule(rule);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> removeRule(String ruleId) => execute<Unit>(() async {
    await local.removeRule(ruleId);
    return unit;
  });

  @override
  Future<Either<Failure, String>> markShift(ShiftMarkParams params) =>
      execute<String>(() => local.markShift(params));

  @override
  Future<Either<Failure, Unit>> undoShift(String shiftId) => execute<Unit>(() async {
    await local.undoShift(shiftId);
    return unit;
  });

  @override
  Future<Either<Failure, String>> recordMoney(DoctorMoney row) =>
      execute<String>(() => local.recordMoney(row));

  @override
  Future<Either<Failure, int>> writeEarnings(List<Earning> rows) =>
      execute<int>(() => local.writeEarnings(rows));
}
