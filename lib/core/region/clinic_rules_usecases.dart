import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_repo.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

class WatchClinicRulesUsecase extends StreamUsecase<ClinicRules, NoParams> {
  const WatchClinicRulesUsecase({required this.repo});

  final ClinicRulesRepo repo;

  @override
  Stream<Either<Failure, ClinicRules>> call({required NoParams params}) => repo.watchClinicRules();
}

class SaveClinicRulesParams {
  const SaveClinicRulesParams({required this.patch, required this.member});

  final Map<String, dynamic> patch;
  final CurrentMember? member;
}

/// Needs `settings.clinic`; the server checks it again and validates every key.
class SaveClinicRulesUsecase extends MainUsecase<Unit, SaveClinicRulesParams> {
  const SaveClinicRulesUsecase({required this.repo});

  final ClinicRulesRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SaveClinicRulesParams params}) async {
    if (params.member == null || !params.member!.can(Permission.settingsClinic)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.saveClinicRules(patch: params.patch);
  }
}
