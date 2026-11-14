import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_datasource.dart';
import 'package:synapse/features/catalog/data/datasources/preset_source.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/item_price_overrides_entity.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/price_change_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/apply_preset_params.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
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

  @override
  Future<Either<Failure, Unit>> setBranchPrice({required SetBranchPriceParams params}) {
    return execute<Unit>(() async {
      await datasource.setBranchPrice(
        itemId: params.itemId,
        branchId: params.branchId,
        newMinor: params.newMinor,
      );
      return unit;
    });
  }

  @override
  Stream<Either<Failure, ItemPriceOverrides>> watchItemPrices(String itemId) {
    return executeStream<ItemPriceOverrides>(() => datasource.watchItemPrices(itemId));
  }

  @override
  Future<Either<Failure, Unit>> setDoctorPrice({required SetDoctorPriceParams params}) {
    return execute<Unit>(() async {
      await datasource.setDoctorPrice(
        itemId: params.itemId,
        doctorId: params.doctorId,
        newMinor: params.newMinor,
      );
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> setClinicPrice({required SetClinicPriceParams params}) {
    return execute<Unit>(() async {
      await datasource.setClinicPrice(
        itemId: params.itemId,
        newMinor: params.price?.minor,
        note: params.note,
      );
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> applyBulkChange({required ApplyBulkChangeParams params}) {
    return execute<Unit>(() async {
      await datasource.applyBulkChange(rows: params.rows, note: params.note);
      return unit;
    });
  }

  @override
  Stream<Either<Failure, List<PriceChangeEntity>>> watchPriceHistory(String itemId) {
    return executeStream<List<PriceChangeEntity>>(() => datasource.watchPriceHistory(itemId));
  }

  @override
  Stream<Either<Failure, CurrencyCode>> watchClinicCurrency() {
    return executeStream<CurrencyCode>(datasource.watchClinicCurrency);
  }

  @override
  Future<Either<Failure, String>> saveService({required SaveServiceParams params}) {
    return execute<String>(() async {
      final Object r = await datasource.saveService(params: params);
      if (r is Failure) {
        throw r;
      }
      return r as String;
    });
  }

  @override
  Future<Either<Failure, Unit>> setServiceActive({required SetActiveParams params}) {
    return execute<Unit>(() async {
      await datasource.setServiceActive(id: params.id, active: params.active);
      return unit;
    });
  }

  @override
  Future<Either<Failure, String>> saveDepartment({required SaveDepartmentParams params}) {
    return execute<String>(() => datasource.saveDepartment(params: params));
  }

  @override
  Future<Either<Failure, Unit>> setDepartmentActive({required SetActiveParams params}) {
    return execute<Unit>(() async {
      final ({int doctors, int services}) left = await datasource.setDepartmentActive(
        id: params.id,
        active: params.active,
      );
      if (left.doctors > 0 || left.services > 0) {
        throw DependencyFailure(activeDoctors: left.doctors, activeServices: left.services);
      }
      return unit;
    });
  }

  @override
  Future<Either<Failure, Unit>> setDepartmentFollowUp(String id, Map<String, Object?>? policy) {
    return execute<Unit>(() async {
      await datasource.setDepartmentFollowUp(id: id, policy: policy);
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
