import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';
import 'package:synapse/features/queue/presentation/manager/walk_in_cubit.dart';
import 'package:synapse/features/queue/presentation/walk_in_sheet.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/pump_app.dart';
import '../../booking/presentation/picker_fakes.dart';

class _Busy extends Fake implements WatchDoctorBusyUsecase {
  @override
  Stream<Either<Failure, DoctorBusy>> call({required DoctorBusyParams params}) =>
      one(const DoctorBusy(waiting: 0, stillBooked: 0));
}

class _Add extends Fake implements AddWalkInUsecase {
  int calls = 0;

  @override
  Future<Either<Failure, TicketEntity>> call({required WalkInParams params}) async {
    calls++;
    return const Left<Failure, TicketEntity>(WalkInOffDayFailure());
  }
}

/// Hours on Tuesdays only (the clock is Monday), or none at all.
class _Hours extends Fake implements WatchDoctorHoursUsecase {
  _Hours({required this.tuesdays});

  final bool tuesdays;

  @override
  Stream<Either<Failure, DoctorHours>> call({required String params}) => one(
    DoctorHours(
      schedules: <ScheduleEntity>[
        ScheduleEntity(id: 's', doctorId: params, kind: ScheduleKind.regular),
      ],
      periods: <PeriodEntity>[
        if (tuesdays)
          PeriodEntity(
            id: 'p',
            scheduleId: 's',
            doctorId: params,
            branchId: 'b1',
            weekday: 2,
            startsMin: 9 * 60,
            endsMin: 17 * 60,
          ),
      ],
    ),
  );
}

WalkInCubit _cubit(_Add add, {required bool tuesdays}) => WalkInCubit(
  branchId: 'b1',
  member: null,
  clock: FakeClockService(pickerNow),
  watchPatientsUsecase: FakeWatchPatients(),
  watchDoctorsUsecase: FakeWatchDoctors(),
  watchBookingSettingsUsecase: FakeWatchSettings(),
  watchDoctorBusyUsecase: _Busy(),
  addWalkInUsecase: add,
  watchDoctorHoursUsecase: _Hours(tuesdays: tuesdays),
  adviseVisitKindUsecase: FakeAdvise(),
  watchDayChoicesUsecase: FakeWatchDayChoices(),
  watchWaitingCountsUsecase: FakeWatchWaiting(const <String, int>{'d1': 1, 'd2': 4}),
  watchDepartmentsUsecase: FakeWatchDepartments(),
  watchClinicRulesUsecase: FakeWatchClinicRules(),
);

Future<void> _open(WidgetTester tester, WalkInCubit Function() make) async {
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, _) => Scaffold(
          body: TextButton(
            key: const ValueKey<String>('open'),
            onPressed: () => showWalkInSheet(context, createCubit: make),
            child: const Text('open'),
          ),
        ),
      ),
    ],
  );
  await pumpApp(tester, router: router, settle: false);
  await tester.tap(find.byKey(const ValueKey<String>('open')));
  for (int i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  await tester.enterText(
    find.descendant(
      of: find.byKey(const ValueKey<String>('walk_in_search')),
      matching: find.byType(TextField),
    ),
    'Ahmed',
  );
  await tester.pump(const Duration(milliseconds: 250));
  await tester.tap(find.byKey(const ValueKey<String>('walk_in_patient_c1')));
  await tester.pump(const Duration(milliseconds: 250));
  await tester.tap(find.byKey(const ValueKey<String>('walk_in_specialty_den')));
  for (int i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  testWidgets(
    'a doctor off today: the sheet says so at once and Add is disabled for non-managers',
    (WidgetTester tester) async {
      final _Add add = _Add();
      await _open(tester, () => _cubit(add, tuesdays: true));
      expect(find.byKey(const ValueKey<String>('walk_in_off_day_notice')), findsOneWidget);
      expect(find.textContaining('is off today'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('walk_in_off_day_ask')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('walk_in_add')), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 250));
      expect(add.calls, 0, reason: 'nothing is sent; the press never reaches the server check');
    },
  );

  testWidgets('a doctor with no hours at all is not marked off', (WidgetTester tester) async {
    final _Add add = _Add();
    await _open(tester, () => _cubit(add, tuesdays: false));
    expect(find.byKey(const ValueKey<String>('walk_in_off_day_notice')), findsNothing);
  });
}
