import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/item_price_overrides_entity.dart';
import 'package:synapse/features/catalog/domain/entities/price_change_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/catalog/domain/rules/bulk_plan.dart';

/// Sets the clinic's price of a service. Needs catalog.manage; the amount stays within the
/// currency's ceiling.
class SetClinicPriceUsecase extends MainUsecase<Unit, SetClinicPriceParams> {
  const SetClinicPriceUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required SetClinicPriceParams params}) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    final Money? price = params.price;
    if (price != null) {
      if (price.minor < 0) {
        return const Left<Failure, Unit>(
          ValidationFailure(field: 'price', messageKey: CatalogStrings.priceNegative),
        );
      }
      if (price.minor > price.currency.ceilingMinor) {
        return const Left<Failure, Unit>(
          ValidationFailure(field: 'price', messageKey: CatalogStrings.priceTooHigh),
        );
      }
    }
    return repo.setClinicPrice(params: params);
  }
}

class PlanBulkParams {
  const PlanBulkParams({required this.services, required this.percent, required this.step});

  final List<ServiceEntity> services;
  final double percent;
  final RoundingStep step;
}

/// The preview of a bulk change: nothing is written here.
class PlanBulkChangeUsecase extends MainUsecase<List<BulkRow>, PlanBulkParams> {
  const PlanBulkChangeUsecase();

  @override
  Future<Either<Failure, List<BulkRow>>> call({required PlanBulkParams params}) async {
    return BulkChangePlan.build(
      services: params.services,
      percent: params.percent,
      step: params.step,
    );
  }
}

class PlanSetAllParams {
  const PlanSetAllParams({required this.services, required this.price, required this.step});

  final List<ServiceEntity> services;
  final Money price;
  final RoundingStep step;
}

/// The preview of "Set all to…": every service of the group gets the same price. Nothing is
/// written here.
class PlanSetAllUsecase extends MainUsecase<List<BulkRow>, PlanSetAllParams> {
  const PlanSetAllUsecase();

  @override
  Future<Either<Failure, List<BulkRow>>> call({required PlanSetAllParams params}) async {
    return BulkChangePlan.setAll(services: params.services, price: params.price, step: params.step);
  }
}

/// Applies a previewed bulk change. Needs catalog.manage.
class ApplyBulkChangeUsecase extends MainUsecase<Unit, ApplyBulkChangeParams> {
  const ApplyBulkChangeUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required ApplyBulkChangeParams params}) async {
    if (params.member == null || !params.member!.can(Permission.catalogManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if (!params.rows.any((BulkRow r) => r.applies)) {
      return const Right<Failure, Unit>(unit);
    }
    return repo.applyBulkChange(params: params);
  }
}

class WatchPriceHistoryUsecase extends StreamUsecase<List<PriceChangeEntity>, String> {
  const WatchPriceHistoryUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Stream<Either<Failure, List<PriceChangeEntity>>> call({required String params}) =>
      repo.watchPriceHistory(params);
}

class WatchClinicCurrencyUsecase extends StreamUsecase<CurrencyCode, NoParams> {
  const WatchClinicCurrencyUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Stream<Either<Failure, CurrencyCode>> call({required NoParams params}) =>
      repo.watchClinicCurrency();
}

/// The branch and doctor price overrides of one service, live (specs/003 T112).
class WatchItemPricesUsecase extends StreamUsecase<ItemPriceOverrides, String> {
  const WatchItemPricesUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Stream<Either<Failure, ItemPriceOverrides>> call({required String params}) =>
      repo.watchItemPrices(params);
}
