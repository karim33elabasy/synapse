import 'dart:async';

import 'package:dartz/dartz.dart' show Right;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/desk_repository.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/next_in.dart';
import 'package:synapse/features/desk/domain/to_pay.dart';
import 'package:synapse/features/desk/presentation/desk_page.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/pump_app.dart';
import '../domain/desk_fixtures.dart';

class _Repo extends Mock implements DeskRepository {}

class _Policy extends Mock implements PolicyRepository {}

class _Arrive extends Mock implements ArriveUsecase {}

class _FakeParams extends Fake implements ArriveParams {}

class _FakePlan extends Fake implements NextInPlan {}

void main() {
  late _Repo repo;
  late _Arrive arrive;
  final List<String> visited = <String>[];
  final List<({String contactId, String? appointmentId})> arrivalMoney =
      <({String contactId, String? appointmentId})>[];
  final List<ToPayRow> settled = <ToPayRow>[];
  late StreamController<DeskSnapshot> feed;
  late DeskCubit cubit;

  setUpAll(() {
    registerFallbackValue(_FakeParams());
    registerFallbackValue(_FakePlan());
  });

  setUp(() {
    repo = _Repo();
    arrive = _Arrive();
    visited.clear();
    arrivalMoney.clear();
    settled.clear();
    final _Policy policy = _Policy();
    feed = StreamController<DeskSnapshot>.broadcast();
    when(() => repo.watch(any(), any())).thenAnswer((_) => feed.stream);
    when(
      () => policy.watchFor(
        branchId: any(named: 'branchId'),
        doctorId: any(named: 'doctorId'),
      ),
    ).thenAnswer((_) => Stream<BookingSettings>.value(const BookingSettings()));
    cubit = DeskCubit(
      branchId: 'b1',
      member: null,
      clock: FakeClockService(t0),
      repo: repo,
      policy: policy,
      arriveUsecase: arrive,
    )..start();
  });

  tearDown(() async {
    await cubit.close();
    await feed.close();
  });

  Future<void> mount(WidgetTester tester, {Size size = const Size(1400, 1000)}) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => BlocProvider<DeskCubit>.value(
            value: cubit,
            child: DeskPage(
              clock: FakeClockService(t0),
              branchName: 'Main',
              onArrivalMoney:
                  (
                    _, {
                    required String contactId,
                    required String? appointmentId,
                    String? doctorId,
                  }) async =>
                      arrivalMoney.add((contactId: contactId, appointmentId: appointmentId)),
              onSettle: (_, ToPayRow row, _) async => settled.add(row),
            ),
          ),
        ),
        // Anything that leaves the Desk for the patient file lands here and is counted.
        GoRoute(
          path: '/patients/:id',
          builder: (_, GoRouterState st) {
            visited.add(st.pathParameters['id']!);
            return const SizedBox.shrink();
          },
        ),
      ],
    );
    await pumpApp(tester, router: router, size: size, settle: false);
  }

  Future<void> open(WidgetTester tester, [DeskSnapshot? snapshot]) async {
    await mount(tester);
    feed.add(
      snapshot ??
          snap(
            tickets: <TicketEntity>[
              ticket('t1', status: TicketStatus.inRoom),
              ticket('t2'),
            ],
          ),
    );
    // setUp streams live outside the fake-async zone: let them deliver for real.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('shows the skeleton until the first snapshot', (WidgetTester tester) async {
    await mount(tester);
    expect(find.byKey(const ValueKey<String>('desk_skeleton')), findsOneWidget);
  });

  testWidgets('Enter = Next in for the first doctor', (WidgetTester tester) async {
    when(() => repo.applyNextIn(any())).thenAnswer((_) async => const Done('tok'));
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final NextInPlan plan =
        verify(() => repo.applyNextIn(captureAny())).captured.single as NextInPlan;
    expect(plan.expectedInRoomTicketId, 't1');
    expect(plan.incoming?.id, 't2');
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a stale card shows the Changed toast', (WidgetTester tester) async {
    when(() => repo.applyNextIn(any())).thenAnswer((_) async => const Changed());
    await open(tester);
    await tester.tap(find.byKey(const ValueKey<String>('next_in_d1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Already changed — refreshed'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('Undo after Next in calls undo with the token', (WidgetTester tester) async {
    when(() => repo.applyNextIn(any())).thenAnswer((_) async => const Done('tok'));
    when(() => repo.undo(any())).thenAnswer((_) async => true);
    await open(tester);
    await tester.tap(find.byKey(const ValueKey<String>('next_in_d1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Undo'));
    await tester.pump();
    verify(() => repo.undo('tok')).called(1);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('Call on a late booking opens the call dialog and stays on the Desk', (
    WidgetTester tester,
  ) async {
    await open(
      tester,
      snap(
        minute: 630,
        appts: <AppointmentEntity>[appt('a1', start: 600, name: 'Mona', phone: '+201001234567')],
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('do_now_act_late_arrival:a1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const ValueKey<String>('call_dialog')), findsOneWidget);
    expect(find.text('+201001234567'), findsOneWidget);
    expect(find.text('Call Mona'), findsOneWidget);
    expect(visited, isEmpty);

    // "Coming" just closes: still on the Desk, nothing else opened.
    await tester.tap(find.byKey(const ValueKey<String>('call_coming')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey<String>('call_dialog')), findsNothing);
    expect(find.byKey(const ValueKey<String>('do_now_list')), findsOneWidget);
    expect(visited, isEmpty);
  });

  testWidgets('the patient file opens from the call dialog only when asked', (
    WidgetTester tester,
  ) async {
    await open(
      tester,
      snap(
        minute: 630,
        appts: <AppointmentEntity>[appt('a1', start: 600, name: 'Mona', phone: '+201001234567')],
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('do_now_act_late_arrival:a1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<String>('call_open_file')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(visited, <String>['c-a1']);
  });

  testWidgets('a patient who is out has one Checkout button that settles in place', (
    WidgetTester tester,
  ) async {
    await open(
      tester,
      snap(
        unpaid: const <UnpaidVisit>[
          UnpaidVisit(
            visitId: '',
            appointmentId: 'a7',
            recorded: false,
            contactId: 'c7',
            doctorId: 'd1',
            patientName: 'Sara',
            total: 0,
          ),
        ],
      ),
    );
    expect(find.byKey(const ValueKey<String>('to_pay_a7')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('to_pay_act_a7')));
    await tester.pump();
    expect(settled.single.contactId, 'c7');
    expect(settled.single.appointmentId, 'a7');
    expect(settled.single.step, ToPayStep.checkout);
    expect(visited, isEmpty);

    // The same patient from "Do now": the same one click.
    await tester.tap(find.byKey(const ValueKey<String>('do_now_act_to_pay:a7')));
    await tester.pump();
    expect(settled, hasLength(2));
    expect(visited, isEmpty);
  });

  testWidgets('a billed visit shows Collect with the amount', (WidgetTester tester) async {
    await open(
      tester,
      snap(
        unpaid: const <UnpaidVisit>[
          UnpaidVisit(
            visitId: 'v1',
            contactId: 'c7',
            doctorId: 'd1',
            patientName: 'Sara',
            total: 30000,
            paid: 10000,
            hasInvoice: true,
          ),
        ],
      ),
    );
    expect(find.text('Collect 200.00 EGP'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey<String>('to_pay_act_v1')));
    await tester.pump();
    expect(settled.single.step, ToPayStep.collect);
  });

  testWidgets('Arrived checks the patient in, then asks about the money', (
    WidgetTester tester,
  ) async {
    when(
      () => arrive(params: any(named: 'params')),
    ).thenAnswer((_) async => Right<Failure, TicketEntity>(ticket('t9')));
    await open(tester, snap(appts: <AppointmentEntity>[appt('a1', start: 610, name: 'Mona')]));
    await tester.tap(find.byKey(const ValueKey<String>('arrived_a1')));
    await tester.pump();
    await tester.pump();
    verify(() => arrive(params: any(named: 'params'))).called(1);
    expect(arrivalMoney.single, (contactId: 'c-a1', appointmentId: 'a1'));
    expect(visited, isEmpty);
  });

  testWidgets('a doctor card opens "Dr X today" with the day in order and its actions', (
    WidgetTester tester,
  ) async {
    when(
      () => arrive(params: any(named: 'params')),
    ).thenAnswer((_) async => Right<Failure, TicketEntity>(ticket('t9')));
    await open(
      tester,
      snap(
        tickets: <TicketEntity>[
          ticket('t1', status: TicketStatus.inRoom),
          ticket('t2'),
        ],
        appts: <AppointmentEntity>[appt('a5', start: 700, name: 'Mona')],
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('doctor_day_d1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey<String>('doctor_day_sheet')), findsOneWidget);
    expect(find.text('Dr Hany today'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('day_row_t1')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('day_row_t2')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('day_row_a5')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('day_arrived_a5')));
    await tester.pump();
    await tester.pump();
    expect(arrivalMoney.single.appointmentId, 'a5');
  });

  testWidgets('empty blocks shrink to one friendly line', (WidgetTester tester) async {
    await open(tester, snap());
    expect(find.byKey(const ValueKey<String>('do_now_empty')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('arriving_now_empty')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('desk_to_pay_empty')), findsOneWidget);
  });

  for (final Size size in const <Size>[Size(1366, 768), Size(1024, 768), Size(768, 1024)]) {
    testWidgets('fits $size without overflow', (WidgetTester tester) async {
      await mount(tester, size: size);
      feed.add(
        snap(
          minute: 630,
          tickets: <TicketEntity>[
            ticket('t1', status: TicketStatus.inRoom),
            ticket('t2'),
          ],
          appts: <AppointmentEntity>[
            appt('a1', start: 600, name: 'A very long patient name that goes on and on'),
          ],
          unpaid: const <UnpaidVisit>[
            UnpaidVisit(
              visitId: 'v1',
              contactId: 'c7',
              doctorId: 'd1',
              patientName: 'Another very long patient name here',
              total: 30000,
              hasInvoice: true,
            ),
          ],
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey<String>('desk_to_pay')), findsOneWidget);
    });
  }
}
