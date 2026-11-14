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

abstract class CatalogRepo {
  /// The clinic's active specialties, live.
  Stream<Either<Failure, List<DepartmentEntity>>> watchDepartments();

  /// The services that match the filters, live (the query is already normalised).
  Stream<Either<Failure, List<ServiceEntity>>> watchServices({
    String query = '',
    String? departmentId,
    bool onlyNeedingPrice = false,
    bool includeInactive = false,
  });

  /// How many active services still need a price, live.
  Stream<Either<Failure, int>> watchNeedingPriceCount();

  /// Adds the chosen specialties and services (one transaction, nothing twice).
  Future<Either<Failure, Unit>> applyPreset({required ApplyPresetParams params});

  /// Sets (or removes) the clinic's price of a service and records it in the history.
  Future<Either<Failure, Unit>> setClinicPrice({required SetClinicPriceParams params});

  /// Sets (or removes, null) one doctor's own price of a service and records it in the history.
  Future<Either<Failure, Unit>> setDoctorPrice({required SetDoctorPriceParams params});

  /// Sets (or removes, null) a branch's own price of a service and records it in the history.
  Future<Either<Failure, Unit>> setBranchPrice({required SetBranchPriceParams params});

  /// The branch and doctor price overrides of one service, live.
  Stream<Either<Failure, ItemPriceOverrides>> watchItemPrices(String itemId);

  /// Applies the rows of a bulk change in one transaction, all with one bulk id.
  Future<Either<Failure, Unit>> applyBulkChange({required ApplyBulkChangeParams params});

  /// The price history of one service, newest first, live.
  Stream<Either<Failure, List<PriceChangeEntity>>> watchPriceHistory(String itemId);

  /// The clinic's currency, live (EGP until the clinic says otherwise).
  Stream<Either<Failure, CurrencyCode>> watchClinicCurrency();

  /// Creates or changes a service; returns its id. Asks for confirmation on a duplicate name.
  Future<Either<Failure, String>> saveService({required SaveServiceParams params});

  Future<Either<Failure, Unit>> setServiceActive({required SetActiveParams params});

  /// Creates or changes a specialty; returns its id.
  Future<Either<Failure, String>> saveDepartment({required SaveDepartmentParams params});

  /// Turns a specialty off; refused (DependencyFailure) while doctors or services still work in it.
  Future<Either<Failure, Unit>> setDepartmentActive({required SetActiveParams params});

  /// Sets or clears (null) a specialty's own follow-up policy.
  Future<Either<Failure, Unit>> setDepartmentFollowUp(String id, Map<String, Object?>? policy);
}
