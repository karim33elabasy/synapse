import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_datasource.dart';
import 'package:synapse/features/catalog/data/datasources/preset_source.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/apply_preset_params.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/catalog/domain/repo/preset_repo.dart';

class CatalogRepoImpl with RepoExecutor implements CatalogRepo {
  const CatalogRepoImpl({required this.datasource});

  final LocalCatalogDatasource datasource;

  @override
  Stream<Either<Failure, List<DepartmentEntity>>> watchDepartments() {
    return executeStream<List<DepartmentEntity>>(datasource.watchDepartments);
  }

  @override
  Stream<Either<Failure, List<ServiceEntity>>> watchServices({
    String query = '',
    String? departmentId,
    bool onlyNeedingPrice = false,
    bool includeInactive = false,
  }) {
    return executeStream<List<ServiceEntity>>(
      () => datasource.watchServices(
        query: query,
        departmentId: departmentId,
        onlyNeedingPrice: onlyNeedingPrice,
        includeInactive: includeInactive,
      ),
    );
  }

  @override
  Stream<Either<Failure, int>> watchNeedingPriceCount() {
    return executeStream<int>(datasource.watchNeedingPriceCount);
  }

  @override
  Future<Either<Failure, Unit>> applyPreset({required ApplyPresetParams params}) {
    return execute<Unit>(() async {
      await datasource.applyPreset(
        specialties: params.specialties,
        chosenServiceKeys: params.chosenServiceKeys,
        languageCode: params.languageCode,
      );
      return unit;
    });
  }
}

class PresetRepoImpl with RepoExecutor implements PresetRepo {
  const PresetRepoImpl({required this.source});

  final PresetSource source;

  @override
  Future<Either<Failure, PresetCatalog>> loadPreset() => execute<PresetCatalog>(source.read);
}
