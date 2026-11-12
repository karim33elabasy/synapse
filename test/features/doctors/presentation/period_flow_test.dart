import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/widgets/period_dialog.dart';

import '../../../helpers/fake_catalog.dart';
import '../../../helpers/pump_app.dart';

/// Records the periods that were saved; every other repo call is refused (this flow only saves periods).
class _PeriodRepo implements DoctorsRepo {
  final List<SavePeriodParams> saved = <SavePeriodParams>[];

  @override
  Future<Either<Failure, Unit>> savePeriod({required SavePeriodParams params}) async {
    saved.add(params);
    return const Right<Failure, Unit>(unit);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used by the period flow');
}

DoctorActions _actions(_PeriodRepo repo) {
  final FakeCatalogRepo catalog = FakeCatalogRepo();
  return DoctorActions(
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

const ScheduleEntity _regular = ScheduleEntity(
  id: 'reg',
  doctorId: 'doc',
  kind: ScheduleKind.regular,
);

Future<void> _pumpDialog(
  WidgetTester tester, {
  required _PeriodRepo repo,
  List<PeriodEntity> existing = const <PeriodEntity>[],
}) async {
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (BuildContext _, GoRouterState _) => Material(
          child: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () => showPeriodDialog(
                context,
                actions: _actions(repo),
                doctorId: 'doc',
                schedule: _regular,
                existing: existing,
                branches: const <PeriodBranch>[PeriodBranch(id: 'b1', name: 'Main branch')],
                today: DateTime(2026, 11, 16),
                weekday: 1,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ],
  );
  await pumpApp(tester, router: router);
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _typeTime(WidgetTester tester, String keyName, String text) async {
  final Finder field = find.descendant(
    of: find.byKey(ValueKey<String>(keyName)),
    matching: find.byType(TextField),
  );
  await tester.enterText(field, text);
  await tester.pump();
}

void main() {
  testWidgets('add 17:00-23:00 on Monday: saved', (WidgetTester tester) async {
    final _PeriodRepo repo = _PeriodRepo();
    await _pumpDialog(tester, repo: repo);

    await _typeTime(tester, 'period_start', '17:00');
    await _typeTime(tester, 'period_end', '23:00');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(repo.saved, hasLength(1));
    final PeriodEntity p = repo.saved.single.period;
    expect(p.weekday, 1);
    expect(p.startsMin, 17 * 60);
    expect(p.endsMin, 23 * 60);
    expect(find.text('Add period'), findsNothing);
  });

  testWidgets(
    'add 22:00-23:30 on Monday when 17:00-23:00 is there: overlap message, nothing saved',
    (WidgetTester tester) async {
      final _PeriodRepo repo = _PeriodRepo();
      await _pumpDialog(
        tester,
        repo: repo,
        existing: const <PeriodEntity>[
          PeriodEntity(
            id: 'p1',
            scheduleId: 'reg',
            doctorId: 'doc',
            branchId: 'b1',
            weekday: 1,
            startsMin: 17 * 60,
            endsMin: 23 * 60,
          ),
        ],
      );

      await _typeTime(tester, 'period_start', '22:00');
      await _typeTime(tester, 'period_end', '23:30');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(repo.saved, isEmpty);
      expect(find.textContaining('overlaps'), findsOneWidget);
    },
  );
}
