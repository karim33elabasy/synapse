import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/doctor_sheet.dart';

import '../../../helpers/pump_app.dart';

/// Saves what it is given and records the calls (the sheet's only writes here).
class _Doctors implements DoctorsRepo {
  final List<SaveDoctorParams> saved = <SaveDoctorParams>[];

  @override
  Future<Either<Failure, String>> saveDoctor({required SaveDoctorParams params}) async {
    saved.add(params);
    return Right<Failure, String>(params.id ?? 'new');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used by the doctor sheet');
}

DoctorActions _actions(
  _Doctors repo, {
  Future<DepartmentEntity?> Function(BuildContext context)? addSpecialty,
}) => DoctorActions(
  addSpecialty: addSpecialty,
  canManageDoctors: true,
  canManagePrices: false,
  member: const CurrentMember(
    memberId: 'owner',
    displayName: 'Sara',
    roleKey: RoleKey.owner,
    permissions: <Permission>{Permission.doctorsManage},
  ),
  saveUsecase: SaveDoctorUsecase(repo: repo),
  setActiveUsecase: SetDoctorActiveUsecase(repo: repo),
  setRuleUsecase: SetServiceRuleUsecase(repo: repo),
  setPriceUsecase: SetDoctorPriceUsecase(repo: _NoCatalog()),
  savePeriodUsecase: SavePeriodUsecase(repo: repo),
  endPeriodUsecase: EndPeriodUsecase(repo: repo),
  copyPeriodUsecase: CopyPeriodUsecase(repo: repo),
  saveDatedScheduleUsecase: SaveDatedScheduleUsecase(repo: repo),
  watchSchedulesUsecase: WatchSchedulesUsecase(repo: repo),
  watchPeriodsUsecase: WatchPeriodsUsecase(repo: repo),
  watchCalendarUsecase: WatchClinicCalendarUsecase(repo: repo),
  watchBranchesUsecase: WatchBranchesUsecase(repo: repo),
  watchTodayUsecase: WatchTodayUsecase(repo: repo, clock: const _FixedClock()),
  watchBranchWeekUsecase: WatchBranchWeekUsecase(repo: repo),
  watchSyncStatusUsecase: null,
);

void main() {
  testWidgets('editing a doctor and saving returns that doctor\'s id and writes the change', (
    WidgetTester tester,
  ) async {
    final _Doctors repo = _Doctors();
    final DoctorActions actions = _actions(repo);
    final DoctorEntity doctor = DoctorEntity.fake(
      id: 'd1',
      name: 'Hala Samir',
      departmentId: 'dent',
    );
    final List<DepartmentEntity> departments = <DepartmentEntity>[
      const DepartmentEntity(
        id: 'dent',
        name: 'Dental',
        nameI18n: <String, String>{},
        colorIndex: 0,
        isActive: true,
      ),
    ];
    String? result;
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Material(
            child: Builder(
              builder: (BuildContext context) => TextButton(
                onPressed: () async {
                  result = await showDoctorSheet(
                    context,
                    departments: departments,
                    actions: actions,
                    doctor: doctor,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Edit doctor'), findsOneWidget);

    // The form is a side sheet: let it finish sliding in before tapping Save.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.byKey(const ValueKey<String>('doctor_save')));
    await tester.pump(const Duration(milliseconds: 600));

    expect(result, 'd1');
    expect(repo.saved, hasLength(1));
    expect(repo.saved.single.id, 'd1');
    expect(repo.saved.single.name, 'Hala Samir');
  });

  testWidgets('a specialty added from the doctor form shows its real name, and the picker follows '
      'the live list (review B item 2)', (WidgetTester tester) async {
    final _Doctors repo = _Doctors();
    final StreamController<List<DepartmentEntity>> live =
        StreamController<List<DepartmentEntity>>.broadcast();
    addTearDown(live.close);
    final DoctorActions actions = _actions(
      repo,
      addSpecialty: (BuildContext _) async => const DepartmentEntity(
        id: 'cardio',
        name: 'قلب',
        nameI18n: <String, String>{'ar': 'قلب', 'en': 'Cardiology'},
        colorIndex: 2,
        isActive: true,
      ),
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Material(
            child: Builder(
              builder: (BuildContext context) => TextButton(
                onPressed: () => showDoctorSheet(
                  context,
                  departments: const <DepartmentEntity>[],
                  actions: actions,
                  departmentsLive: live.stream,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 900));
    // "Add a specialty" in the specialty picker.
    tester
        .widget<AppSelect<DepartmentEntity>>(find.byKey(const ValueKey<String>('doctor_specialty')))
        .onAddNew!();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Cardiology'), findsWidgets);
    expect(
      tester
          .widget<AppSelect<DepartmentEntity>>(
            find.byKey(const ValueKey<String>('doctor_specialty')),
          )
          .value
          ?.id,
      'cardio',
    );

    // Renamed on another screen: the live list replaces the name here at once.
    live.add(const <DepartmentEntity>[
      DepartmentEntity(
        id: 'cardio',
        name: 'قلب',
        nameI18n: <String, String>{'ar': 'قلب', 'en': 'Heart clinic'},
        colorIndex: 2,
        isActive: true,
      ),
    ]);
    await tester.pump();
    expect(find.text('Heart clinic'), findsWidgets);
  });
}

class _NoCatalog implements CatalogRepo {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used by the doctor sheet');
}

class _FixedClock implements ClockService {
  const _FixedClock();

  @override
  DateTime now() => DateTime.utc(2026, 11, 16, 16);
}
