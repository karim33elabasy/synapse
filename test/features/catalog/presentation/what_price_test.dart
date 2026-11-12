import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/item_price_overrides_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/catalog/domain/rules/price_resolver.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/resolve_price_usecase.dart';
import 'package:synapse/features/catalog/presentation/manager/what_price_cubit.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';

/// The catalog reads the what-price view uses, as plain values (the shared fake's live stream does not
/// suit a one-shot view). Every other call is refused.
class _Catalog implements CatalogRepo {
  _Catalog(this.services, this.currency);

  final List<ServiceEntity> services;
  final String currency;

  @override
  Stream<Either<Failure, List<ServiceEntity>>> watchServices({
    String query = '',
    String? departmentId,
    bool onlyNeedingPrice = false,
    bool includeInactive = false,
  }) => Stream<Either<Failure, List<ServiceEntity>>>.value(
    Right<Failure, List<ServiceEntity>>(services),
  );

  @override
  Stream<Either<Failure, CurrencyCode>> watchClinicCurrency() =>
      Stream<Either<Failure, CurrencyCode>>.value(
        Right<Failure, CurrencyCode>(CurrencyCode.of(currency)),
      );

  @override
  Stream<Either<Failure, ItemPriceOverrides>> watchItemPrices(String itemId) =>
      Stream<Either<Failure, ItemPriceOverrides>>.value(
        const Right<Failure, ItemPriceOverrides>(ItemPriceOverrides.none),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('not used by the what-price view');
}

/// The doctor side the what-price view reads: one branch, one doctor who offers every service of the
/// specialty, and no exceptions. Every other call is refused.
class _Doctors implements DoctorsRepo {
  @override
  Stream<Either<Failure, List<DoctorBranchEntity>>> watchBranches() =>
      Stream<Either<Failure, List<DoctorBranchEntity>>>.value(
        const Right<Failure, List<DoctorBranchEntity>>(<DoctorBranchEntity>[
          DoctorBranchEntity(id: 'b1', name: 'Main'),
        ]),
      );

  @override
  Stream<Either<Failure, List<DoctorServiceRuleEntity>>> watchAllServiceRules() =>
      Stream<Either<Failure, List<DoctorServiceRuleEntity>>>.value(
        const Right<Failure, List<DoctorServiceRuleEntity>>(<DoctorServiceRuleEntity>[]),
      );

  @override
  Stream<Either<Failure, List<DoctorEntity>>> watchDoctors({
    String query = '',
    bool includeInactive = false,
  }) => Stream<Either<Failure, List<DoctorEntity>>>.value(
    Right<Failure, List<DoctorEntity>>(<DoctorEntity>[
      DoctorEntity.fake(id: 'd1', name: 'Hala Samir', departmentId: 'dent'),
    ]),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('not used by the what-price view');
}

void main() {
  test(
    'what will the patient pay: the cubit resolves the clinic price and its reason for a service',
    () async {
      final CurrencyCode egp = CurrencyCode.of('EGP');
      final ServiceEntity scaling = ServiceEntity.fake(
        id: 's1',
        name: 'Scaling',
        price: Money(5000, egp),
        departmentId: 'dent',
      );
      final _Catalog catalog = _Catalog(<ServiceEntity>[scaling], 'EGP');
      final _Doctors doctors = _Doctors();
      final WhatPriceCubit cubit = WhatPriceCubit(
        watchServicesUsecase: WatchServicesUsecase(repo: catalog),
        watchBranchesUsecase: WatchBranchesUsecase(repo: doctors),
        watchDoctorsUsecase: WatchDoctorsUsecase(repo: doctors),
        watchRulesUsecase: WatchAllServiceRulesUsecase(repo: doctors),
        watchCurrencyUsecase: WatchClinicCurrencyUsecase(repo: catalog),
        resolveUsecase: ResolvePriceUsecase(repo: catalog),
        setClinicPriceUsecase: SetClinicPriceUsecase(repo: catalog),
        member: null,
      )..watch();
      cubit.chooseService('s1');
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.applied?.reason, PriceReason.clinic);
      expect(cubit.state.applied?.price?.minor, 5000);
      // The dental doctor offers every dental service, so the doctor picker lists her.
      expect(cubit.state.doctors.map((DoctorEntity d) => d.id), <String>['d1']);
      await cubit.close();
    },
  );
}
