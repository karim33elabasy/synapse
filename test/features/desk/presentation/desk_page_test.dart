import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/features/desk/domain/desk_repository.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/next_in.dart';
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
  late StreamController<DeskSnapshot> feed;
  late DeskCubit cubit;

  setUpAll(() {
    registerFallbackValue(_FakeParams());
    registerFallbackValue(_FakePlan());
  });

  setUp(() {
    repo = _Repo();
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
      arriveUsecase: _Arrive(),
    )..start();
  });

  tearDown(() async {
    await cubit.close();
    await feed.close();
  });

  Future<void> mount(WidgetTester tester) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => BlocProvider<DeskCubit>.value(
            value: cubit,
            child: DeskPage(clock: FakeClockService(t0), branchName: 'Main'),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, size: const Size(1400, 1000), settle: false);
  }

  Future<void> open(WidgetTester tester) async {
    await mount(tester);
    feed.add(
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
}
