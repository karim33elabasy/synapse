import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/item_price_overrides_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/price_params.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/catalog/domain/rules/price_resolver.dart';

/// What the patient pays for one service at a branch and with a doctor (specs/003 T112). Live: it follows
/// price changes on this PC.
class ResolvePriceUsecase extends StreamUsecase<AppliedPrice, ResolvePriceParams> {
  const ResolvePriceUsecase({required this.repo});

  final CatalogRepo repo;

  @override
  Stream<Either<Failure, AppliedPrice>> call({required ResolvePriceParams params}) {
    return combineLatest3<
      Either<Failure, List<ServiceEntity>>,
      Either<Failure, ItemPriceOverrides>,
      Either<Failure, CurrencyCode>,
      Either<Failure, AppliedPrice>
    >(
      repo.watchServices(includeInactive: true),
      repo.watchItemPrices(params.itemId),
      repo.watchClinicCurrency(),
      (
        Either<Failure, List<ServiceEntity>> services,
        Either<Failure, ItemPriceOverrides> overrides,
        Either<Failure, CurrencyCode> currency,
      ) {
        final Failure? failure =
            services.fold((Failure f) => f, (_) => null) ??
            overrides.fold((Failure f) => f, (_) => null) ??
            currency.fold((Failure f) => f, (_) => null);
        if (failure != null) {
          return Left<Failure, AppliedPrice>(failure);
        }
        ServiceEntity? service;
        for (final ServiceEntity s in services.getOrElse(() => const <ServiceEntity>[])) {
          if (s.id == params.itemId) {
            service = s;
          }
        }
        if (service == null) {
          return const Left<Failure, AppliedPrice>(NotFoundFailure());
        }
        final ItemPriceOverrides o = overrides.getOrElse(() => ItemPriceOverrides.none);
        final CurrencyCode code = currency.getOrElse(() => CurrencyCode.of('EGP'));
        return Right<Failure, AppliedPrice>(
          PriceResolver.resolve(
            service,
            branchPrices: <String, Money>{
              for (final MapEntry<String, int> e in o.branchMinor.entries)
                e.key: Money(e.value, code),
            },
            doctorPrices: <String, Money>{
              for (final MapEntry<String, int> e in o.doctorMinor.entries)
                e.key: Money(e.value, code),
            },
            branchId: params.branchId,
            doctorId: params.doctorId,
          ),
        );
      },
    );
  }
}
