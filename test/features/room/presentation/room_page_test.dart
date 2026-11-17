import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/features/room/domain/room_repository.dart';
import 'package:synapse/features/room/domain/room_view.dart';
import 'package:synapse/features/room/presentation/manager/room_cubit.dart';
import 'package:synapse/features/room/presentation/room_page.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/pump_app.dart';

class _FakeRoomRepo implements RoomRepository {
  final StreamController<RoomView> view = StreamController<RoomView>.broadcast();
  int readyCalls = 0;

  @override
  Stream<RoomView> watch(String doctorId, String branchId, DateTime date) => view.stream;

  @override
  Future<void> setReady(String doctorId, String branchId) async {
    readyCalls++;
  }
}

const RoomPatient _ali = RoomPatient(ticketId: 't1', contactId: 'c1', name: 'Ali Hassan');
const RoomPatient _sara = RoomPatient(ticketId: 't2', contactId: 'c2', name: 'Sara Nabil');

void main() {
  late _FakeRoomRepo repo;
  late RoomCubit cubit;

  setUp(() {
    repo = _FakeRoomRepo();
    cubit = RoomCubit(
      doctorId: 'd1',
      branchId: 'b1',
      clock: FakeClockService(DateTime.utc(2026, 11, 17, 8)),
      repo: repo,
    )..start();
  });

  tearDown(() async {
    await cubit.close();
    await repo.view.close();
  });

  Future<void> show(
    WidgetTester tester, {
    bool linked = true,
    Locale locale = const Locale('en'),
    Size size = const Size(1366, 768),
  }) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => BlocProvider<RoomCubit>.value(
            value: cubit,
            child: Scaffold(body: RoomPage(linked: linked)),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, locale: locale, size: size, settle: false);
    await tester.pump();
  }

  Future<void> emit(WidgetTester tester, RoomView v) async {
    repo.view.add(v);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }

  testWidgets('idle → Ready → back to idle after Next in', (WidgetTester tester) async {
    await show(tester);
    await emit(tester, const RoomView(current: _ali, next: <RoomPatient>[_sara], waitingCount: 1));
    expect(find.text('Ali Hassan'), findsOneWidget);
    expect(find.text('Sara Nabil'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('room_ready')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    expect(repo.readyCalls, 1);

    // The signal arrives: Ready is disabled while it stands.
    await emit(
      tester,
      const RoomView(current: _ali, next: <RoomPatient>[_sara], ready: RoomReadyState.ready),
    );
    await tester.tap(find.byKey(const ValueKey<String>('room_ready')), warnIfMissed: false);
    await tester.pump();
    expect(repo.readyCalls, 1);

    // Reception pressed Next in: the signal is cleared and Sara is in the room.
    await emit(tester, const RoomView(current: _sara));
    expect(find.text('Sara Nabil'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('room_ready')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    expect(repo.readyCalls, 2);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('shows no money and no booking', (WidgetTester tester) async {
    await show(tester);
    await emit(tester, const RoomView(current: _ali));
    expect(find.textContaining('EGP'), findsNothing);
    expect(find.textContaining('Pay'), findsNothing);
    expect(find.textContaining('Book'), findsNothing);
  });

  testWidgets('a member with no linked doctor sees the not-linked message', (
    WidgetTester tester,
  ) async {
    await show(tester, linked: false);
    expect(find.byKey(const ValueKey<String>('room_ready')), findsNothing);
    expect(find.byIcon(Icons.link_off), findsOneWidget);
  });

  // T099: the room screen in both languages; numbers stay in Western digits (Q14).
  for (final Locale l in const <Locale>[Locale('en'), Locale('ar')]) {
    testWidgets('golden ${l.languageCode}', (WidgetTester tester) async {
      await show(tester, locale: l);
      await emit(
        tester,
        const RoomView(current: _ali, next: <RoomPatient>[_sara], waitingCount: 1),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(_easternDigits(tester), isEmpty);
      await expectLater(
        find.byType(RoomPage),
        matchesGoldenFile('images/room_${l.languageCode}_1366.png'),
      );
    });
  }
}

/// Any on-screen text that uses Arabic-Indic digits (the app writes 0-9 everywhere).
List<String> _easternDigits(WidgetTester tester) => <String>[
  for (final Text t in tester.widgetList<Text>(find.byType(Text)))
    if (RegExp('[\u0660-\u0669\u06F0-\u06F9]').hasMatch(t.data ?? t.textSpan?.toPlainText() ?? ''))
      t.data ?? '',
];
