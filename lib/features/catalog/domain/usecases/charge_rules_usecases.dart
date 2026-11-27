import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/catalog/domain/entities/visit_charge_rule.dart';
import 'package:synapse/features/catalog/domain/repo/charge_rules_repo.dart';

class WatchChargeRulesUsecase extends StreamUsecase<List<VisitChargeRule>, NoParams> {
  const WatchChargeRulesUsecase({required this.repo});

  final ChargeRulesRepo repo;

  @override
  Stream<Either<Failure, List<VisitChargeRule>>> call({required NoParams params}) =>
      repo.watchRules();
}

class SetChargeRuleParams {
  const SetChargeRuleParams({
    required this.itemId,
    required this.member,
    this.departmentId,
    this.doctorId,
    this.appliesOn,
    this.off = false,
  });

  final String itemId;
  final String? departmentId;
  final String? doctorId;
  final AutoCharge? appliesOn;
  final bool off;
  final CurrentMember? member;
}

/// Ticks (or unticks) «بيتحسب تلقائي» on a service, for a specialty or one doctor (`catalog.manage`; the
/// server checks it again in merge_row).
class SetChargeRuleUsecase extends MainUsecase<Unit, SetChargeRuleParams> {
  const SetChargeRuleUsecase({required this.repo});

  final ChargeRulesRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetChargeRuleParams params}) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if ((params.departmentId == null) == (params.doctorId == null) ||
        (params.off && params.doctorId == null)) {
      return const Left<Failure, Unit>(
        Failure(errorMessage: 'bad_scope', messageKey: 'errors.not_found'),
      );
    }
    return repo.setRule(
      departmentId: params.departmentId,
      doctorId: params.doctorId,
      itemId: params.itemId,
      appliesOn: params.appliesOn,
      off: params.off,
    );
  }
}
