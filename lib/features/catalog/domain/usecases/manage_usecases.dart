import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';

/// Service rules (specs/003 data-model): name 2 to 80 characters, minutes 5 to 480 in steps of 5, a code
/// of up to 12 characters. Refused without catalog.manage.
class SaveServiceUsecase extends MainUsecase<String, SaveServiceParams> {
  const SaveServiceUsecase({required this.repo});

  final CatalogRepo repo;

  static Failure? validate(SaveServiceParams p) {
    final int n = p.name.trim().length;
    if (n < 2 || n > 80) {
      return const ValidationFailure(field: 'name', messageKey: CatalogStrings.nameLengthService);
    }
    if (p.durationMin < 5 || p.durationMin > 480 || p.durationMin % 5 != 0) {
      return const ValidationFailure(field: 'duration', messageKey: CatalogStrings.durationInvalid);
    }
    if ((p.code ?? '').trim().length > 12) {
      return const ValidationFailure(field: 'code', messageKey: CatalogStrings.codeLength);
    }
    return null;
  }

  @override
  Future<Either<Failure, String>> call({required SaveServiceParams params}) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    final Failure? invalid = validate(params);
    if (invalid != null) {
      return Left<Failure, String>(invalid);
    }
    return repo.saveService(params: params);
  }
}

class SetServiceActiveUsecase extends MainUsecase<Unit, SetActiveParams> {
  const SetServiceActiveUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetActiveParams params}) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.setServiceActive(params: params);
  }
}

/// Specialty rules: name 2 to 60 characters. Refused without catalog.manage.
class SaveDepartmentUsecase extends MainUsecase<String, SaveDepartmentParams> {
  const SaveDepartmentUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Future<Either<Failure, String>> call({required SaveDepartmentParams params}) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    final int n = params.name.trim().length;
    if (n < 2 || n > 60) {
      return const Left<Failure, String>(
        ValidationFailure(field: 'name', messageKey: CatalogStrings.nameLengthDepartment),
      );
    }
    return repo.saveDepartment(params: params);
  }
}

/// Turning a specialty off is refused (DependencyFailure) while doctors or services still work in it.
class SetDepartmentActiveUsecase extends MainUsecase<Unit, SetActiveParams> {
  const SetDepartmentActiveUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetActiveParams params}) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.setDepartmentActive(params: params);
  }
}

/// Sets a specialty's own follow-up policy, or clears it so the specialty follows the clinic.
class SetDepartmentFollowUpUsecase
    extends MainUsecase<Unit, ({String id, Map<String, Object?>? policy, CurrentMember? member})> {
  const SetDepartmentFollowUpUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Future<Either<Failure, Unit>> call({
    required ({String id, Map<String, Object?>? policy, CurrentMember? member}) params,
  }) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.setDepartmentFollowUp(params.id, params.policy);
  }
}
