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
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/doctor_profile_screen.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_cubits.dart';

import '../../../helpers/fake_catalog.dart';
import '../../../helpers/fake_clock.dart';
import '../../../helpers/pump_app.dart';

/// One doctor who offers every service of the dental specialty; no exceptions, no own prices.
class _Doctors implements DoctorsRepo {
  _Doctors(this.doctor);

  final DoctorEntity doctor;

  @override
  Stream<Either<Failure, DoctorEntity?>> watchDoctor(String id) =>
      Stream<Either<Failure, DoctorEntity?>>.value(Right<Failure, DoctorEntity?>(doctor));

  @override
  Stream<Either<Failure, List<DoctorServiceRuleEntity>>> watchServiceRules(String doctorId) =>
      Stream<Either<Failure, List<DoctorServiceRuleEntity>>>.value(
        const Right<Failure, List<DoctorServiceRuleEntity>>(<DoctorServiceRuleEntity>[]),
      );

  @override
  Stream<Either<Failure, Map<String, int>>> watchOwnPrices(String doctorId) =>
      Stream<Either<Failure, Map<String, int>>>.value(
        const Right<Failure, Map<String, int>>(<String, int>{}),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used by the profile test');
}

void main() {
  testWidgets('the profile shows the doctor, and the services tab lists what the doctor offers', (
    WidgetTester tester,
  ) async {
    final DoctorEntity doctor = DoctorEntity.fake(
      id: 'd1',
      name: 'Hala Samir',
      departmentId: 'dent',
    );
    final FakeCatalogRepo catalog = FakeCatalogRepo(
      services: <ServiceEntity>[
        ServiceEntity.fake(
          id: 's1',
          name: 'Scaling',
          price: Money(5000, CurrencyCode.of('EGP')),
          departmentId: 'dent',
        ),
      ],
    );
    final _Doctors doctors = _Doctors(doctor);
    final DoctorActions actions = DoctorActions(
      canManageDoctors: false,
      canManagePrices: false,
      member: const CurrentMember(
        memberId: 'recep',
        displayName: 'Mona',
        roleKey: RoleKey.receptionist,
        permissions: <Permission>{Permission.doctorsManage},
      ),
      saveUsecase: SaveDoctorUsecase(repo: doctors),
      setActiveUsecase: SetDoctorActiveUsecase(repo: doctors),
      setRuleUsecase: SetServiceRuleUsecase(repo: doctors),
      setPriceUsecase: SetDoctorPriceUsecase(repo: catalog),
      savePeriodUsecase: SavePeriodUsecase(repo: doctors),
      endPeriodUsecase: EndPeriodUsecase(repo: doctors),
      copyPeriodUsecase: CopyPeriodUsecase(repo: doctors),
      saveDatedScheduleUsecase: SaveDatedScheduleUsecase(repo: doctors),
      watchSchedulesUsecase: WatchSchedulesUsecase(repo: doctors),
      watchPeriodsUsecase: WatchPeriodsUsecase(repo: doctors),
      watchCalendarUsecase: WatchClinicCalendarUsecase(repo: doctors),
      watchBranchesUsecase: WatchBranchesUsecase(repo: doctors),
      watchTodayUsecase: WatchTodayUsecase(
        repo: doctors,
        clock: FakeClockService(DateTime.utc(2026, 11, 16, 16)),
      ),
      watchBranchWeekUsecase: WatchBranchWeekUsecase(repo: doctors),
      watchSyncStatusUsecase: null,
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Material(
            child: BlocProvider<DoctorProfileCubit>(
              create: (_) => DoctorProfileCubit(
                watchDoctorUsecase: WatchDoctorUsecase(repo: doctors),
                watchOfferedUsecase: WatchOfferedServicesUsecase(
                  doctorsRepo: doctors,
                  catalogRepo: catalog,
                ),
                watchServicesUsecase: WatchServicesUsecase(repo: catalog),
                watchCurrencyUsecase: WatchClinicCurrencyUsecase(repo: catalog),
                watchOwnPricesUsecase: WatchOwnPricesUsecase(repo: doctors),
              )..watch('d1'),
              child: DoctorProfileScreen(doctorId: 'd1', actions: actions),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Hala Samir'), findsOneWidget);
    await tester.tap(find.text('Services and prices'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Scaling'), findsOneWidget);
  });
}
