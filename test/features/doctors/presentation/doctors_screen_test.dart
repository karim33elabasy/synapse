import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/clinic_calendar_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_week_entry_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/doctors_screen.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_cubits.dart';

import '../../../helpers/fake_catalog.dart';
import '../../../helpers/pump_app.dart';

/// In-memory doctors for the list screen test (specs/003 T091).
class _DoctorsRepo implements DoctorsRepo {
  _DoctorsRepo(this.doctors);

  final List<DoctorEntity> doctors;

  @override
  Stream<Either<Failure, List<DoctorEntity>>> watchDoctors({
    String query = '',
    bool includeInactive = false,
  }) => Stream<Either<Failure, List<DoctorEntity>>>.value(
    Right<Failure, List<DoctorEntity>>(
      doctors.where((DoctorEntity d) => includeInactive || d.isActive).toList(),
    ),
  );

  @override
  Stream<Either<Failure, DoctorEntity?>> watchDoctor(String id) =>
      Stream<Either<Failure, DoctorEntity?>>.value(const Right<Failure, DoctorEntity?>(null));

  @override
  Stream<Either<Failure, Map<String, int>>> watchOwnPrices(String doctorId) =>
      Stream<Either<Failure, Map<String, int>>>.value(
        const Right<Failure, Map<String, int>>(<String, int>{}),
      );

  @override
  Stream<Either<Failure, List<DoctorServiceRuleEntity>>> watchServiceRules(String doctorId) =>
      Stream<Either<Failure, List<DoctorServiceRuleEntity>>>.value(
        const Right<Failure, List<DoctorServiceRuleEntity>>(<DoctorServiceRuleEntity>[]),
      );

  @override
  Future<Either<Failure, String>> saveDoctor({required SaveDoctorParams params}) async =>
      Right<Failure, String>(params.id ?? 'new');

  @override
  Future<Either<Failure, Unit>> setDoctorActive({required SetDoctorActiveParams params}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, Unit>> setDoctorFollowUp({
    required SetDoctorFollowUpParams params,
  }) async => const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, Unit>> setServiceRule({required SetServiceRuleParams params}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Stream<Either<Failure, List<DoctorServiceRuleEntity>>> watchAllServiceRules() =>
      Stream<Either<Failure, List<DoctorServiceRuleEntity>>>.value(
        const Right<Failure, List<DoctorServiceRuleEntity>>(<DoctorServiceRuleEntity>[]),
      );

  @override
  Stream<Either<Failure, List<DoctorWeekEntry>>> watchBranchWeek(String branchId) =>
      Stream<Either<Failure, List<DoctorWeekEntry>>>.value(
        const Right<Failure, List<DoctorWeekEntry>>(<DoctorWeekEntry>[]),
      );

  @override
  Stream<Either<Failure, List<DoctorBranchEntity>>> watchBranches() =>
      Stream<Either<Failure, List<DoctorBranchEntity>>>.value(
        const Right<Failure, List<DoctorBranchEntity>>(<DoctorBranchEntity>[]),
      );

  @override
  Stream<Either<Failure, ClinicCalendarEntity>> watchClinicCalendar() =>
      Stream<Either<Failure, ClinicCalendarEntity>>.value(
        const Right<Failure, ClinicCalendarEntity>(
          ClinicCalendarEntity(timezone: 'Africa/Cairo', weekStart: 6),
        ),
      );

  @override
  Stream<Either<Failure, List<ScheduleEntity>>> watchSchedules(String doctorId) =>
      Stream<Either<Failure, List<ScheduleEntity>>>.value(
        const Right<Failure, List<ScheduleEntity>>(<ScheduleEntity>[]),
      );

  @override
  Stream<Either<Failure, List<PeriodEntity>>> watchPeriods(String scheduleId) =>
      Stream<Either<Failure, List<PeriodEntity>>>.value(
        const Right<Failure, List<PeriodEntity>>(<PeriodEntity>[]),
      );

  @override
  Future<Either<Failure, String>> saveDatedSchedule({
    required SaveDatedScheduleParams params,
  }) async => const Right<Failure, String>('dated');

  @override
  Future<Either<Failure, Unit>> savePeriod({required SavePeriodParams params}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, Unit>> endPeriod({required EndPeriodParams params}) async =>
      const Right<Failure, Unit>(unit);
}

DoctorActions _actions({
  required bool canManage,
  required _DoctorsRepo repo,
  required FakeCatalogRepo catalog,
}) {
  return DoctorActions(
    canManageDoctors: canManage,
    canManagePrices: false,
    member: CurrentMember(
      memberId: 'owner',
      displayName: 'Sara',
      roleKey: RoleKey.owner,
      permissions: canManage ? <Permission>{Permission.doctorsManage} : const <Permission>{},
    ),
    saveUsecase: SaveDoctorUsecase(repo: repo),
    setActiveUsecase: SetDoctorActiveUsecase(repo: repo),
    setRuleUsecase: SetServiceRuleUsecase(repo: repo),
    setPriceUsecase: SetDoctorPriceUsecase(repo: catalog),
    savePeriodUsecase: SavePeriodUsecase(repo: repo),
    endPeriodUsecase: EndPeriodUsecase(repo: repo),
    copyPeriodUsecase: CopyPeriodUsecase(repo: repo),
    saveDatedScheduleUsecase: SaveDatedScheduleUsecase(repo: repo),
    watchSchedulesUsecase: WatchSchedulesUsecase(repo: repo),
    watchPeriodsUsecase: WatchPeriodsUsecase(repo: repo),
    watchCalendarUsecase: WatchClinicCalendarUsecase(repo: repo),
    watchBranchesUsecase: WatchBranchesUsecase(repo: repo),
    watchTodayUsecase: WatchTodayUsecase(repo: repo, clock: const SystemClockService()),
    watchBranchWeekUsecase: WatchBranchWeekUsecase(repo: repo),
    watchSyncStatusUsecase: null,
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required _DoctorsRepo repo,
  required bool canManage,
}) async {
  final FakeCatalogRepo catalog = FakeCatalogRepo();
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (_, _) => Material(
          child: BlocProvider<DepartmentsCubit>(
            create: (_) =>
                DepartmentsCubit(watchUsecase: WatchDepartmentsUsecase(repo: catalog))..watch(),
            child: BlocProvider<DoctorsListCubit>(
              create: (_) =>
                  DoctorsListCubit(watchUsecase: WatchDoctorsUsecase(repo: repo))..watch(),
              child: DoctorsScreen(
                actions: _actions(canManage: canManage, repo: repo, catalog: catalog),
              ),
            ),
          ),
        ),
      ),
    ],
  );
  await pumpApp(tester, router: router);
  await tester.pump(const Duration(milliseconds: 200));
}

void main() {
  testWidgets('the list shows each working doctor with the new-doctor action for doctors.manage', (
    WidgetTester tester,
  ) async {
    final _DoctorsRepo repo = _DoctorsRepo(<DoctorEntity>[
      DoctorEntity.fake(id: 'd1', name: 'Hala Samir'),
      DoctorEntity.fake(id: 'd2', name: 'Omar Fathy'),
    ]);
    await _pump(tester, repo: repo, canManage: true);
    await tester.tap(find.text('All doctors'));
    await tester.pumpAndSettle();

    expect(find.text('Hala Samir'), findsOneWidget);
    expect(find.text('Omar Fathy'), findsOneWidget);
    expect(find.text('New doctor'), findsOneWidget);
  });

  testWidgets('without doctors.manage the new-doctor action is not shown', (
    WidgetTester tester,
  ) async {
    final _DoctorsRepo repo = _DoctorsRepo(<DoctorEntity>[
      DoctorEntity.fake(id: 'd1', name: 'Hala Samir'),
    ]);
    await _pump(tester, repo: repo, canManage: false);
    await tester.tap(find.text('All doctors'));
    await tester.pumpAndSettle();

    expect(find.text('Hala Samir'), findsOneWidget);
    expect(find.text('New doctor'), findsNothing);
  });

  testWidgets('an empty clinic shows the empty state', (WidgetTester tester) async {
    await _pump(tester, repo: _DoctorsRepo(<DoctorEntity>[]), canManage: true);
    await tester.tap(find.text('All doctors'));
    await tester.pumpAndSettle();

    expect(find.text('No doctors yet'), findsOneWidget);
  });
}
