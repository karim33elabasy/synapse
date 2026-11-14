import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/item_price_overrides_entity.dart';
import 'package:synapse/features/catalog/domain/entities/price_change_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/apply_preset_params.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';

/// An in-memory catalog for widget tests: records what it was asked to write.
class FakeCatalogRepo implements CatalogRepo {
  FakeCatalogRepo({List<ServiceEntity>? services, this.currency = 'EGP'})
    : services = services ?? <ServiceEntity>[];

  List<ServiceEntity> services;
  final String currency;
  final List<SetClinicPriceParams> priceWrites = <SetClinicPriceParams>[];
  final List<ApplyBulkChangeParams> bulkWrites = <ApplyBulkChangeParams>[];
  final List<ApplyPresetParams> presetWrites = <ApplyPresetParams>[];

  final StreamController<Either<Failure, List<ServiceEntity>>> _services =
      StreamController<Either<Failure, List<ServiceEntity>>>.broadcast();

  void _push() => _services.add(Right<Failure, List<ServiceEntity>>(services));

  @override
  Stream<Either<Failure, List<ServiceEntity>>> watchServices({
    String query = '',
    String? departmentId,
    bool onlyNeedingPrice = false,
    bool includeInactive = false,
  }) async* {
    yield Right<Failure, List<ServiceEntity>>(services);
    yield* _services.stream;
  }

  @override
  Stream<Either<Failure, List<DepartmentEntity>>> watchDepartments() =>
      Stream<Either<Failure, List<DepartmentEntity>>>.value(
        const Right<Failure, List<DepartmentEntity>>(<DepartmentEntity>[]),
      );

  @override
  Stream<Either<Failure, int>> watchNeedingPriceCount() => Stream<Either<Failure, int>>.value(
    Right<Failure, int>(services.where((ServiceEntity s) => s.needsPrice).length),
  );

  @override
  Future<Either<Failure, Unit>> applyPreset({required ApplyPresetParams params}) async {
    presetWrites.add(params);
    return const Right<Failure, Unit>(unit);
  }

  @override
  Future<Either<Failure, Unit>> setBranchPrice({required SetBranchPriceParams params}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Stream<Either<Failure, ItemPriceOverrides>> watchItemPrices(String itemId) =>
      Stream<Either<Failure, ItemPriceOverrides>>.value(
        const Right<Failure, ItemPriceOverrides>(ItemPriceOverrides.none),
      );

  @override
  Future<Either<Failure, Unit>> setDoctorPrice({required SetDoctorPriceParams params}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, Unit>> setClinicPrice({required SetClinicPriceParams params}) async {
    priceWrites.add(params);
    services = <ServiceEntity>[
      for (final ServiceEntity s in services)
        if (s.id == params.itemId)
          ServiceEntity(
            id: s.id,
            departmentId: s.departmentId,
            serviceType: s.serviceType,
            name: s.name,
            nameI18n: s.nameI18n,
            durationMin: s.durationMin,
            isActive: s.isActive,
            clinicPrice: params.price,
          )
        else
          s,
    ];
    _push();
    return const Right<Failure, Unit>(unit);
  }

  @override
  Future<Either<Failure, Unit>> applyBulkChange({required ApplyBulkChangeParams params}) async {
    bulkWrites.add(params);
    return const Right<Failure, Unit>(unit);
  }

  @override
  Stream<Either<Failure, List<PriceChangeEntity>>> watchPriceHistory(String itemId) =>
      Stream<Either<Failure, List<PriceChangeEntity>>>.value(
        const Right<Failure, List<PriceChangeEntity>>(<PriceChangeEntity>[]),
      );

  @override
  Stream<Either<Failure, CurrencyCode>> watchClinicCurrency() =>
      Stream<Either<Failure, CurrencyCode>>.value(
        Right<Failure, CurrencyCode>(CurrencyCode.of(currency)),
      );

  @override
  Future<Either<Failure, String>> saveService({required SaveServiceParams params}) async =>
      Right<Failure, String>(params.id ?? 'new-service');

  @override
  Future<Either<Failure, Unit>> setServiceActive({required SetActiveParams params}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, String>> saveDepartment({required SaveDepartmentParams params}) async =>
      Right<Failure, String>(params.id ?? 'new-dept');

  @override
  Future<Either<Failure, Unit>> setDepartmentActive({required SetActiveParams params}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, Unit>> setDepartmentFollowUp(
    String id,
    Map<String, Object?>? policy,
  ) async => const Right<Failure, Unit>(unit);
}
