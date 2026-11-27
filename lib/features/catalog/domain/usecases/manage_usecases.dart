import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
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

/// «سعر الكشف» on the specialty form (review B item 2): sets the clinic price of the specialty's consultation,
/// or creates the consultation with that price when the specialty has none. Doctor and branch prices of the
/// consultation are untouched (they keep winning where set).
class SetSpecialtyConsultPriceUsecase
    extends
        MainUsecase<
          Unit,
          ({String departmentId, String serviceName, Money price, CurrentMember? member})
        > {
  const SetSpecialtyConsultPriceUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Future<Either<Failure, Unit>> call({
    required ({String departmentId, String serviceName, Money price, CurrentMember? member}) params,
  }) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if (params.price.minor < 0 || params.price.minor > params.price.currency.ceilingMinor) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'price', messageKey: CatalogStrings.priceTooHigh),
      );
    }
    final Either<Failure, List<ServiceEntity>> found = await repo
        .watchServices(departmentId: params.departmentId)
        .first;
    return found.fold(Left<Failure, Unit>.new, (List<ServiceEntity> list) async {
      final ServiceEntity? consult = list
          .where((ServiceEntity s) => s.serviceType == ServiceType.consultation)
          .firstOrNull;
      if (consult != null) {
        return repo.setClinicPrice(
          params: SetClinicPriceParams(
            itemId: consult.id,
            price: params.price,
            member: params.member,
          ),
        );
      }
      final Either<Failure, String> made = await repo.saveService(
        params: SaveServiceParams(
          departmentId: params.departmentId,
          serviceType: ServiceType.consultation,
          name: params.serviceName,
          nameI18n: const <String, String>{},
          durationMin: 30,
          price: params.price,
          confirmedDuplicate: true,
          member: params.member,
        ),
      );
      return made.map((_) => unit);
    });
  }
}
