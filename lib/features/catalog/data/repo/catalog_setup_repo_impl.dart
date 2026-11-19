import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_setup_datasource.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';
import 'package:synapse/features/catalog/domain/entities/specialty_change.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_setup_repo.dart';

class CatalogSetupRepoImpl with RepoExecutor implements CatalogSetupRepo {
  const CatalogSetupRepoImpl({required this.datasource});

  final LocalCatalogSetupDatasource datasource;

  @override
  Stream<Either<Failure, PresetExisting>> watchSetup() =>
      executeStream<PresetExisting>(datasource.watchSetup);

  @override
  Future<Either<Failure, SpecialtyChange>> tickSpecialty({
    required PresetCatalog preset,
    required String specialtyKey,
  }) => execute<SpecialtyChange>(
    () => datasource.tickSpecialty(preset: preset, specialtyKey: specialtyKey),
  );

  @override
  Future<Either<Failure, SpecialtyChange>> untickSpecialty({
    required PresetCatalog preset,
    required String departmentId,
  }) => execute<SpecialtyChange>(
    () => datasource.untickSpecialty(preset: preset, departmentId: departmentId),
  );

  @override
  Future<Either<Failure, SpecialtyChange>> turnOnDepartment(String departmentId) =>
      execute<SpecialtyChange>(() => datasource.turnOnDepartment(departmentId));

  @override
  Future<Either<Failure, Unit>> renameItem({
    required String id,
    required String languageCode,
    required String name,
  }) => execute<Unit>(() async {
    await datasource.renameItem(id: id, languageCode: languageCode, name: name);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setItemActive({required String id, required bool active}) =>
      execute<Unit>(() async {
        await datasource.setItemActive(id: id, active: active);
        return unit;
      });

  @override
  Future<Either<Failure, String>> addDiagnosis({
    required String departmentId,
    required String languageCode,
    required String name,
  }) => execute<String>(
    () =>
        datasource.addDiagnosis(departmentId: departmentId, languageCode: languageCode, name: name),
  );

  @override
  Stream<Either<Failure, Map<String, int>>> watchExceptionCounts() =>
      executeStream<Map<String, int>>(datasource.watchExceptionCounts);
}
