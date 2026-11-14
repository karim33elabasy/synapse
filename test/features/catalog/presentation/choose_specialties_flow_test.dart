import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/currency_code.dart';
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
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/presentation/choose_specialties_screen.dart';
import 'package:synapse/features/catalog/presentation/manager/choose_specialties_cubit.dart';

import '../../../helpers/pump_app.dart';

class _PresetRepo implements PresetRepo {
  _PresetRepo(this.catalog);

  final PresetCatalog catalog;

  @override
  Future<Either<Failure, PresetCatalog>> loadPreset() async =>
      Right<Failure, PresetCatalog>(catalog);
}

class _CatalogRepo implements CatalogRepo {
  final List<ApplyPresetParams> applied = <ApplyPresetParams>[];

  @override
  Stream<Either<Failure, List<ServiceEntity>>> watchServices({
    String query = '',
    String? departmentId,
    bool onlyNeedingPrice = false,
    bool includeInactive = false,
  }) => Stream<Either<Failure, List<ServiceEntity>>>.value(
    const Right<Failure, List<ServiceEntity>>(<ServiceEntity>[]),
  );

  @override
  Stream<Either<Failure, List<DepartmentEntity>>> watchDepartments() =>
      Stream<Either<Failure, List<DepartmentEntity>>>.value(
        const Right<Failure, List<DepartmentEntity>>(<DepartmentEntity>[]),
      );

  @override
  Stream<Either<Failure, int>> watchNeedingPriceCount() =>
      Stream<Either<Failure, int>>.value(const Right<Failure, int>(0));

  @override
  Future<Either<Failure, Unit>> applyPreset({required ApplyPresetParams params}) async {
    applied.add(params);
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
  Future<Either<Failure, Unit>> setClinicPrice({required SetClinicPriceParams params}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, Unit>> applyBulkChange({required ApplyBulkChangeParams params}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Stream<Either<Failure, List<PriceChangeEntity>>> watchPriceHistory(String itemId) =>
      Stream<Either<Failure, List<PriceChangeEntity>>>.value(
        const Right<Failure, List<PriceChangeEntity>>(<PriceChangeEntity>[]),
      );

  @override
  Stream<Either<Failure, CurrencyCode>> watchClinicCurrency() =>
      Stream<Either<Failure, CurrencyCode>>.value(
        Right<Failure, CurrencyCode>(CurrencyCode.of('EGP')),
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

PresetCatalog _catalog() {
  final String raw = File('assets/presets/clinic_catalog.json').readAsStringSync();
  return PresetCatalog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// Step 1 of the first-run flow: pick dentistry, untick one service, add the rest (specs/003 T064).
void main() {
  final CurrentMember owner = const CurrentMember(
    memberId: 'owner',
    displayName: 'Sara',
    roleKey: RoleKey.owner,
    permissions: <Permission>{Permission.catalogManage},
  );

  testWidgets('pick dentistry, untick one service, add: the other services are sent', (
    WidgetTester tester,
  ) async {
    final _CatalogRepo catalog = _CatalogRepo();
    final PresetCatalog preset = _catalog();
    final int dentistryCount = preset.specialties
        .firstWhere((PresetSpecialty s) => s.key == 'dentistry')
        .services
        .length;
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Material(
            child: BlocProvider<ChooseSpecialtiesCubit>(
              create: (_) => ChooseSpecialtiesCubit(
                loadPresetUsecase: LoadPresetUsecase(repo: _PresetRepo(preset)),
                watchServicesUsecase: WatchServicesUsecase(repo: catalog),
                applyPresetUsecase: ApplyPresetUsecase(repo: catalog),
                member: owner,
              )..load(),
              child: ChooseSpecialtiesScreen(languageCode: 'en', onDone: () {}),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router);
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byKey(const ValueKey<String>('specialty_dentistry')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('choose_next')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey<String>('service_dentistry.xray')));
    await tester.pump();
    expect(find.text('Add ${dentistryCount - 1} services'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('choose_add')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(catalog.applied, hasLength(1));
    final ApplyPresetParams sent = catalog.applied.single;
    expect(sent.chosenCount, dentistryCount - 1);
    expect(sent.chosenServiceKeys['dentistry'], isNot(contains('dentistry.xray')));
    expect(sent.specialties.map((PresetSpecialty s) => s.key), <String>['dentistry']);
  });

  testWidgets('without catalog.manage the add is refused and nothing is sent', (
    WidgetTester tester,
  ) async {
    final _CatalogRepo catalog = _CatalogRepo();
    final CurrentMember receptionist = const CurrentMember(
      memberId: 'recep',
      displayName: 'Mona',
      roleKey: RoleKey.receptionist,
      permissions: <Permission>{Permission.patientsView},
    );
    final ChooseSpecialtiesCubit cubit = ChooseSpecialtiesCubit(
      loadPresetUsecase: LoadPresetUsecase(repo: _PresetRepo(_catalog())),
      watchServicesUsecase: WatchServicesUsecase(repo: catalog),
      applyPresetUsecase: ApplyPresetUsecase(repo: catalog),
      member: receptionist,
    );
    addTearDown(cubit.close);
    await cubit.load();
    cubit.toggleSpecialty('dentistry');
    await cubit.apply('en');
    expect(catalog.applied, isEmpty);
    expect(cubit.state.failure, isNotNull);
  });
}
