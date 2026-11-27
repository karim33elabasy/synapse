import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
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
      one(const DoctorBusy(waiting: 1, stillBooked: 2, nextFreeMin: 19 * 60));
}

/// Keeps who was added to the queue.
class _Add extends Fake implements AddWalkInUsecase {
  WalkInParams? added;

  @override
  Future<Either<Failure, TicketEntity>> call({required WalkInParams params}) async {
    added = params;
    return Right<Failure, TicketEntity>(
      TicketEntity(
        id: 't1',
        appointmentId: 'a1',
        branchId: params.branchId,
        doctorId: params.doctorId,
        contactId: params.contactId,
        date: '2026-11-16',
        ticketNo: 'A-1',
        dueKey: 0,
        status: TicketStatus.waiting,
      ),
    );
  }
}

/// Hala has 1 patient waiting, Omar has 4: a dental walk-in goes to Hala.
WalkInCubit _cubit(_Add add) => WalkInCubit(
  branchId: 'b1',
  member: null,
  clock: FakeClockService(pickerNow),
  watchPatientsUsecase: FakeWatchPatients(),
  watchDoctorsUsecase: FakeWatchDoctors(),
  watchBookingSettingsUsecase: FakeWatchSettings(),
  watchDoctorBusyUsecase: _Busy(),
  addWalkInUsecase: add,
  adviseVisitKindUsecase: FakeAdvise(),
  watchDayChoicesUsecase: FakeWatchDayChoices(),
  watchWaitingCountsUsecase: FakeWatchWaiting(const <String, int>{'d1': 1, 'd2': 4}),
  watchDepartmentsUsecase: FakeWatchDepartments(),
  watchClinicRulesUsecase: FakeWatchClinicRules(),
);

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  group('WalkInCubit: walk-in by specialty', () {
    test('the specialty picks the doctor on shift with the fewest waiting, then Add', () async {
      final _Add add = _Add();
      final WalkInCubit c = _cubit(add)..start();
      await _settle();
      expect(c.state.doctor, isNull);
      // On shift today first (shortest queue first); Sara is off today, so she is last.
      expect(c.state.picker.rows.map((o) => o.doctor.id), <String>['d1', 'd2', 'd3']);

      c.choosePatient(pickerPatient);
      c.chooseDepartment('den');
      await _settle();
      expect(c.state.doctor?.id, 'd1');
      expect(c.state.doctorByApp, isTrue);

      await c.add();
      expect(add.added?.doctorId, 'd1');
      expect(add.added?.contactId, 'c1');
      expect(c.state.added?.ticketNo, 'A-1');
      await c.close();
    });

    test(
      'nobody of the specialty works today: the app picks nobody and marks the doctor',
      () async {
        final WalkInCubit c = _cubit(_Add())..start();
        await _settle();
        c.chooseDepartment('skin');
        await _settle();
        expect(c.state.doctor, isNull);
        expect(c.state.picker.rows.single.worksToday, isFalse);
        // Reception can still add the patient to that doctor herself.
        c.chooseDoctor(sara);
        expect(c.state.doctor?.id, 'd3');
        expect(c.state.doctorByApp, isFalse);
        await c.close();
      },
    );

    test("today's doctors hides the doctors who are off", () async {
      final WalkInCubit c = _cubit(_Add())..start();
      await _settle();
      c.chooseTodayOnly(true);
      await _settle();
      expect(c.state.picker.rows.map((o) => o.doctor.id), <String>['d1', 'd2']);
      await c.close();
    });

    test('Add says what is missing instead of doing nothing', () async {
      final _Add add = _Add();
      final WalkInCubit c = _cubit(add)..start();
      await _settle();
      await c.add();
      expect(c.state.missing, WalkInMissing.patient);
      c.choosePatient(pickerPatient);
      await c.add();
      expect(c.state.missing, WalkInMissing.doctor);
      expect(add.added, isNull);
      await c.close();
    });

    test('a doctor given by the caller is kept', () async {
      final WalkInCubit c = _cubit(_Add())..start(doctorId: 'd2');
      await _settle();
      expect(c.state.doctor?.id, 'd2');
      expect(c.state.doctorByApp, isFalse);
      await c.close();
    });
  });

  testWidgets('Walk-in sheet: tap the specialty, the doctor is chosen, Add gives the ticket', (
    WidgetTester tester,
  ) async {
    final _Add add = _Add();
    TicketEntity? ticket;
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey<String>('open'),
                onPressed: () async {
                  ticket = await showWalkInSheet(context, createCubit: () => _cubit(add));
                },
                child: const Text('open'),
              ),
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

    // Add too early: one plain sentence says what is missing.
    await tester.tap(find.byKey(const ValueKey<String>('walk_in_add')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Choose the patient first.'), findsOneWidget);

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

    // Sara is off today: she is listed last and marked.
    expect(find.text('Not working today'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('walk_in_specialty_den')));
    for (int i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(find.text('First free'), findsOneWidget);
    expect(find.textContaining('1 waiting now'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('walk_in_add')));
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(add.added?.doctorId, 'd1');
    expect(ticket?.ticketNo, 'A-1');
  });

  testWidgets('Walk-in: "New patient" carries the search text (review A item 1)', (
    WidgetTester tester,
  ) async {
    String? asked;
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey<String>('open'),
                onPressed: () => showWalkInSheet(
                  context,
                  createCubit: () => _cubit(_Add()),
                  onNewPatient: (BuildContext _, {String? query}) async {
                    asked = query;
                    return null;
                  },
                ),
                child: const Text('open'),
              ),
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
      '01001234567',
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byKey(const ValueKey<String>('walk_in_new_patient')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(asked, '01001234567');
  });
}
