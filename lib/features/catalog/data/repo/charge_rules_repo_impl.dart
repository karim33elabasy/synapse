import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/catalog/data/datasources/local_charge_rules_datasource.dart';
import 'package:synapse/features/catalog/domain/entities/visit_charge_rule.dart';
import 'package:synapse/features/catalog/domain/repo/charge_rules_repo.dart';

class ChargeRulesRepoImpl with RepoExecutor implements ChargeRulesRepo {
  const ChargeRulesRepoImpl({required this.datasource});

  final LocalChargeRulesDatasource datasource;

  @override
  Stream<Either<Failure, List<VisitChargeRule>>> watchRules() =>
      executeStream<List<VisitChargeRule>>(datasource.watchRules);

  @override
  Future<Either<Failure, Unit>> setRule({
    String? departmentId,
    String? doctorId,
    required String itemId,
    AutoCharge? appliesOn,
    bool off = false,
  }) => execute<Unit>(() async {
    await datasource.setRule(
      departmentId: departmentId,
      doctorId: doctorId,
      itemId: itemId,
      appliesOn: appliesOn,
      off: off,
    );
    return unit;
  });
}
