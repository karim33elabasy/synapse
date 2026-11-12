import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/apply_preset_params.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/catalog/domain/repo/preset_repo.dart';

class WatchDepartmentsUsecase extends StreamUsecase<List<DepartmentEntity>, NoParams> {
  const WatchDepartmentsUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Stream<Either<Failure, List<DepartmentEntity>>> call({required NoParams params}) =>
      repo.watchDepartments();
}

class WatchServicesParams {
  const WatchServicesParams({
    this.query = '',
    this.departmentId,
    this.onlyNeedingPrice = false,
    this.includeInactive = false,
  });

  final String query;
  final String? departmentId;
  final bool onlyNeedingPrice;
  final bool includeInactive;
}

class WatchServicesUsecase extends StreamUsecase<List<ServiceEntity>, WatchServicesParams> {
  const WatchServicesUsecase({required this.repo});

  final CatalogRepo repo;

  /// The typed query is normalised here, the same way the stored search text is.
  @override
  Stream<Either<Failure, List<ServiceEntity>>> call({required WatchServicesParams params}) =>
      repo.watchServices(
        query: SearchNormalizer.normalize(params.query),
        departmentId: params.departmentId,
        onlyNeedingPrice: params.onlyNeedingPrice,
        includeInactive: params.includeInactive,
      );
}

class WatchNeedingPriceCountUsecase extends StreamUsecase<int, NoParams> {
  const WatchNeedingPriceCountUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Stream<Either<Failure, int>> call({required NoParams params}) => repo.watchNeedingPriceCount();
}

class LoadPresetUsecase extends MainUsecase<PresetCatalog, NoParams> {
  const LoadPresetUsecase({required this.repo});

  final PresetRepo repo;

  @override
  Future<Either<Failure, PresetCatalog>> call({required NoParams params}) => repo.loadPreset();
}

class ApplyPresetUsecase extends MainUsecase<Unit, ApplyPresetParams> {
  const ApplyPresetUsecase({required this.repo});

  final CatalogRepo repo;

  /// Refused (as "not allowed") unless the member working now may manage the catalog. The server
  /// checks the same permission again for every row.
  @override
  Future<Either<Failure, Unit>> call({required ApplyPresetParams params}) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if (params.chosenCount == 0) {
      return const Right<Failure, Unit>(unit);
    }
    return repo.applyPreset(params: params);
  }
}
