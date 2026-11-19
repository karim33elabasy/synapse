import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';
import 'package:synapse/features/catalog/domain/entities/specialty_change.dart';
import 'package:synapse/features/catalog/domain/params/catalog_setup_params.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_setup_repo.dart';

bool _mayManage(CurrentMember? m) => m != null && m.can(Permission.catalogManage);

/// The same limits as the server: a name of 2 to 80 characters.
ValidationFailure? _checkName(String name, PresetItemKind kind) {
  final int n = name.trim().length;
  if (n >= 2 && n <= 80) {
    return null;
  }
  return ValidationFailure(
    field: 'name',
    messageKey: kind == PresetItemKind.diagnosis
        ? CatalogStrings.diagNameInvalid
        : CatalogStrings.nameLengthService,
  );
}

/// The clinic's departments, services and diagnoses as the setup guide shows them, live.
class WatchCatalogSetupUsecase extends StreamUsecase<PresetExisting, NoParams> {
  const WatchCatalogSetupUsecase({required this.repo});

  final CatalogSetupRepo repo;

  @override
  Stream<Either<Failure, PresetExisting>> call({required NoParams params}) => repo.watchSetup();
}

/// Ticking a specialty brings its department, services and diagnoses once (specs/012 T036).
class TickSpecialtyUsecase extends MainUsecase<SpecialtyChange, TickSpecialtyParams> {
  const TickSpecialtyUsecase({required this.repo});

  final CatalogSetupRepo repo;

  @override
  Future<Either<Failure, SpecialtyChange>> call({required TickSpecialtyParams params}) async {
    if (!_mayManage(params.member)) {
      return const Left<Failure, SpecialtyChange>(NotAllowedFailure());
    }
    return repo.tickSpecialty(preset: params.preset, specialtyKey: params.specialtyKey);
  }
}

/// Unticking turns items off and never deletes; used items are kept and counted.
class UntickSpecialtyUsecase extends MainUsecase<SpecialtyChange, UntickSpecialtyParams> {
  const UntickSpecialtyUsecase({required this.repo});

  final CatalogSetupRepo repo;

  @override
  Future<Either<Failure, SpecialtyChange>> call({required UntickSpecialtyParams params}) async {
    if (!_mayManage(params.member)) {
      return const Left<Failure, SpecialtyChange>(NotAllowedFailure());
    }
    return repo.untickSpecialty(preset: params.preset, departmentId: params.departmentId);
  }
}

/// Ticks a department the clinic named itself again (it was unticked).
class TurnOnDepartmentUsecase
    extends MainUsecase<SpecialtyChange, ({String id, CurrentMember? member})> {
  const TurnOnDepartmentUsecase({required this.repo});

  final CatalogSetupRepo repo;

  @override
  Future<Either<Failure, SpecialtyChange>> call({
    required ({String id, CurrentMember? member}) params,
  }) async {
    if (!_mayManage(params.member)) {
      return const Left<Failure, SpecialtyChange>(NotAllowedFailure());
    }
    return repo.turnOnDepartment(params.id);
  }
}

/// Renames a service or diagnosis in the language being shown.
class RenameCatalogItemUsecase extends MainUsecase<Unit, RenameItemParams> {
  const RenameCatalogItemUsecase({required this.repo});

  final CatalogSetupRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required RenameItemParams params}) async {
    if (!_mayManage(params.member)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    final ValidationFailure? bad = _checkName(params.name, params.kind);
    if (bad != null) {
      return Left<Failure, Unit>(bad);
    }
    return repo.renameItem(
      id: params.id,
      languageCode: params.languageCode,
      name: params.name.trim(),
    );
  }
}

/// Turns one service or diagnosis on or off (kept either way).
class SetCatalogItemActiveUsecase extends MainUsecase<Unit, SetActiveParams> {
  const SetCatalogItemActiveUsecase({required this.repo});

  final CatalogSetupRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetActiveParams params}) async {
    if (!_mayManage(params.member)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.setItemActive(id: params.id, active: params.active);
  }
}

/// "+ Add" on the Diagnoses tab: a diagnosis in that department.
class AddDiagnosisUsecase extends MainUsecase<String, AddDiagnosisParams> {
  const AddDiagnosisUsecase({required this.repo});

  final CatalogSetupRepo repo;

  @override
  Future<Either<Failure, String>> call({required AddDiagnosisParams params}) async {
    if (!_mayManage(params.member)) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    final ValidationFailure? bad = _checkName(params.name, PresetItemKind.diagnosis);
    if (bad != null) {
      return Left<Failure, String>(bad);
    }
    return repo.addDiagnosis(
      departmentId: params.departmentId,
      languageCode: params.languageCode,
      name: params.name.trim(),
    );
  }
}

/// Service id → its number of branch and doctor prices ("Exceptions (n)"), live.
class WatchPriceExceptionCountsUsecase extends StreamUsecase<Map<String, int>, NoParams> {
  const WatchPriceExceptionCountsUsecase({required this.repo});

  final CatalogSetupRepo repo;

  @override
  Stream<Either<Failure, Map<String, int>>> call({required NoParams params}) =>
      repo.watchExceptionCounts();
}
