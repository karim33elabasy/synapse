import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/doctors/domain/entities/clinic_calendar_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_week_entry_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/widgets/today_tab.dart';
import 'package:synapse/features/doctors/presentation/widgets/week_tab.dart';

import '../../../helpers/fake_catalog.dart';
import '../../../helpers/fake_clock.dart';
import '../../../helpers/pump_app.dart';

/// One doctor, Monday 17:00 to 23:00 at the main branch (regular week).
final DoctorEntity _doctor = DoctorEntity.fake(id: 'd1', name: 'Hala Samir', departmentId: 'dent');
const ScheduleEntity _regular = ScheduleEntity(
  id: 'reg',
  doctorId: 'd1',
  kind: ScheduleKind.regular,
);
const PeriodEntity _monday = PeriodEntity(
  id: 'p1',
  scheduleId: 'reg',
  doctorId: 'd1',
  branchId: 'b1',
  weekday: 1,
  startsMin: 17 * 60,
  endsMin: 23 * 60,
);

class _ViewDoctorsRepo implements DoctorsRepo {
  @override
  Stream<Either<Failure, List<DoctorBranchEntity>>> watchBranches() =>
      Stream<Either<Failure, List<DoctorBranchEntity>>>.value(
        const Right<Failure, List<DoctorBranchEntity>>(<DoctorBranchEntity>[
          DoctorBranchEntity(id: 'b1', name: 'Main branch'),
        ]),
      );

  @override
  Stream<Either<Failure, List<DoctorWeekEntry>>> watchBranchWeek(String branchId) =>
      Stream<Either<Failure, List<DoctorWeekEntry>>>.value(
        Right<Failure, List<DoctorWeekEntry>>(<DoctorWeekEntry>[
          DoctorWeekEntry(
            doctor: _doctor,
            schedules: const <ScheduleEntity>[_regular],
            periods: const <PeriodEntity>[_monday],
          ),
        ]),
      );

  @override
  Stream<Either<Failure, ClinicCalendarEntity>> watchClinicCalendar() =>
      Stream<Either<Failure, ClinicCalendarEntity>>.value(
        const Right<Failure, ClinicCalendarEntity>(
          ClinicCalendarEntity(timezone: 'Africa/Cairo', weekStart: 6),
        ),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('not used by the today and week views');
}

DoctorActions _actions(_ViewDoctorsRepo repo, ClockService clock) {
  final FakeCatalogRepo catalog = FakeCatalogRepo();
  return DoctorActions(
    canManageDoctors: false,
    canManagePrices: false,
    member: const CurrentMember(
      memberId: 'recep',
      displayName: 'Mona',
      roleKey: RoleKey.receptionist,
      permissions: <Permission>{},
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
    watchTodayUsecase: WatchTodayUsecase(repo: repo, clock: clock),
    watchBranchWeekUsecase: WatchBranchWeekUsecase(repo: repo),
    watchSyncStatusUsecase: null,
  );
}

// Monday 16 Nov 2026, 18:00 in Cairo (UTC+2 in November).
final ClockService _monday6pm = FakeClockService(DateTime.utc(2026, 11, 16, 16));

void main() {
  testWidgets('Today: the doctor on shift at 18:00 is in "Working now", until 11:00 pm', (
    WidgetTester tester,
  ) async {
    final _ViewDoctorsRepo repo = _ViewDoctorsRepo();
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Material(
            child: TodayTab(actions: _actions(repo, _monday6pm), onSeeWeek: () {}),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Working now'), findsOneWidget);
    expect(find.text('Hala Samir'), findsOneWidget);
    expect(find.textContaining('until'), findsOneWidget);
    expect(find.text('Later today'), findsNothing);
  });

  testWidgets('This week: the Monday block shows 5:00 pm – 11:00 pm in the doctor\'s row', (
    WidgetTester tester,
  ) async {
    final _ViewDoctorsRepo repo = _ViewDoctorsRepo();
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) =>
              Material(child: WeekTab(actions: _actions(repo, _monday6pm))),
        ),
      ],
    );
    await pumpApp(
      tester,
      router: router,
      providers: <SingleChildWidget>[RepositoryProvider<ClockService>.value(value: _monday6pm)],
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Hala Samir'), findsOneWidget);
    expect(find.text('5:00 pm – 11:00 pm'), findsOneWidget);
  });
}
