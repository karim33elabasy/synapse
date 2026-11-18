import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/booking/presentation/calendar_screen.dart';
import 'package:synapse/features/booking/presentation/manager/calendar_cubit.dart';
import 'package:synapse/features/booking/presentation/widgets/day_grid.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/shell/presentation/app_scaffold_shell.dart';

import '../../../helpers/pump_app.dart';

/// A calendar cubit that only holds a state: the screen is what is under test.
class _FakeCalendarCubit extends Cubit<CalendarState> implements CalendarCubit {
  _FakeCalendarCubit(super.initialState);

  @override
  void moveDay(int delta) {
    final DateTime d = state.day!;
    emit(state.copyWith(day: DateTime(d.year, d.month, d.day + delta)));
  }

  @override
  void goToday() => emit(state.copyWith(day: state.today));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

CalendarState _state({int doctors = 6}) {
  final DateTime day = DateTime(2026, 11, 16);
  final List<DoctorEntity> list = <DoctorEntity>[
    for (int i = 0; i < doctors; i++)
      DoctorEntity(
        id: 'd$i',
        name: 'Doctor $i',
        departmentId: 'x',
        offersAllOfSpecialty: true,
        isActive: true,
      ),
  ];
  return CalendarState(
    loaded: true,
    today: day,
    nowMin: 8 * 60,
    day: day,
    doctors: list,
    weekDoctorId: 'd0',
    calendar: DayCalendar(
      appointments: <AppointmentEntity>[
        for (int i = 0; i < doctors; i++)
          AppointmentEntity(
            id: 'a$i',
            branchId: 'b',
            doctorId: 'd$i',
            contactId: 'c$i',
            kind: AppointmentKind.newVisit,
            source: AppointmentSource.desk,
            date: '2026-11-16',
            status: AppointmentStatus.booked,
            startsMin: (10 + i) * 60,
            endsMin: (10 + i) * 60 + 30,
            patientName: 'Patient $i',
          ),
      ],
      clashIds: const <String>{},
    ),
    hours: <String, DoctorHours>{
      for (final DoctorEntity d in list)
        d.id: const DoctorHours(schedules: <ScheduleEntity>[], periods: []),
    },
  );
}

Future<_FakeCalendarCubit> _pump(
  WidgetTester tester,
  Size size, {
  Locale locale = const Locale('en'),
}) async {
  final _FakeCalendarCubit cubit = _FakeCalendarCubit(_state());
  addTearDown(cubit.close);
  final GoRouter router = GoRouter(
    initialLocation: '/calendar',
    routes: <RouteBase>[
      GoRoute(
        path: '/calendar',
        builder: (BuildContext _, GoRouterState _) => AppScaffoldShell(
          location: '/calendar',
          child: BlocProvider<CalendarCubit>.value(
            value: cubit,
            child: const CalendarScreen(key: _screen),
          ),
        ),
      ),
    ],
  );
  await pumpApp(tester, router: router, size: size, locale: locale);
  return cubit;
}

const ValueKey<String> _screen = ValueKey<String>('calendar_screen');
const ValueKey<String> _compact = ValueKey<String>('calendar_header_compact');
const ValueKey<String> _full = ValueKey<String>('calendar_header_full');

double _bodyHeight(WidgetTester tester) => tester.getSize(find.byKey(_screen)).height;

double _gridHeight(WidgetTester tester) => tester.getSize(find.byKey(DayGrid.viewportKey)).height;

ScrollPosition _gridPosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: find.byKey(DayGrid.viewportKey), matching: find.byType(Scrollable)).first,
    )
    .position;

void main() {
  testWidgets('1024x768: the grid has most of the page, and folds the header when scrolled', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const Size(1024, 768));
    expect(find.byKey(_full), findsOneWidget);
    expect(find.byKey(_compact), findsNothing);
    final double open = _gridHeight(tester);
    // ignore: avoid_print
    print('1024x768 open: body=${_bodyHeight(tester)} grid=$open');
    expect(open / _bodyHeight(tester), greaterThanOrEqualTo(0.6));

    // A touch drag down the hours.
    await tester.drag(find.byKey(DayGrid.viewportKey), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.byKey(_compact), findsOneWidget);
    expect(find.byKey(_full), findsNothing);
    // The day, its arrows and "Book" are still there, each once.
    expect(find.text('Mon 16 Nov'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('calendar_prev')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('calendar_next')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('calendar_today')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('calendar_book')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('calendar_compact_chip')), findsOneWidget);
    final double folded = _gridHeight(tester);
    // ignore: avoid_print
    print('1024x768 folded: body=${_bodyHeight(tester)} grid=$folded');
    expect(folded, greaterThan(open));
    expect(folded / _bodyHeight(tester), greaterThanOrEqualTo(0.85));
    // Folding did not throw the scroll back to the top.
    expect(_gridPosition(tester).pixels, greaterThan(100));
    // The doctors' names stay above the hours.
    expect(find.text('Doctor 0'), findsOneWidget);

    // The folded bar still moves the day.
    await tester.tap(find.byKey(const ValueKey<String>('calendar_next')));
    await tester.pumpAndSettle();
    expect(find.text('Tue 17 Nov'), findsOneWidget);

    // Back at the top the full header returns.
    await tester.drag(find.byKey(DayGrid.viewportKey), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.byKey(_full), findsOneWidget);
    expect(find.byKey(_compact), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap on the folded bar opens the header, and the next scroll folds it again', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const Size(1024, 768));
    await tester.drag(find.byKey(DayGrid.viewportKey), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.byKey(_compact), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('calendar_compact_date')));
    await tester.pumpAndSettle();
    expect(find.byKey(_full), findsOneWidget);
    // It stays open while the user reads it, without moving the hours.
    expect(_gridPosition(tester).pixels, greaterThan(0));

    await tester.drag(find.byKey(DayGrid.viewportKey), const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(find.byKey(_compact), findsOneWidget);

    // The arrow button does the same, and the button on the full header folds it.
    await tester.tap(find.byKey(const ValueKey<String>('calendar_expand')));
    await tester.pumpAndSettle();
    expect(find.byKey(_full), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('calendar_collapse')));
    await tester.pumpAndSettle();
    expect(find.byKey(_compact), findsOneWidget);
  });

  testWidgets('the mouse wheel and the keyboard fold the header too', (WidgetTester tester) async {
    await _pump(tester, const Size(1024, 768));
    final Offset at = tester.getCenter(find.byKey(DayGrid.viewportKey));
    final TestPointer mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(at));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 120)));
    await tester.pumpAndSettle();
    expect(find.byKey(_compact), findsOneWidget);
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -2000)));
    await tester.pumpAndSettle();
    expect(find.byKey(_full), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(_gridPosition(tester).pixels, greaterThan(0));
    expect(find.byKey(_compact), findsOneWidget);
  });

  testWidgets('the grid scrolls sideways through the doctors; names follow, the ruler stays', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const Size(1024, 768));
    final double rulerX = tester.getTopLeft(find.textContaining('9:00').first).dx;
    final double nameX = tester.getTopLeft(find.text('Doctor 0')).dx;
    final double blockX = tester.getTopLeft(find.byKey(const ValueKey<String>('block_a0'))).dx;
    // On an empty part of the grid, so the drag is a scroll and not a booking being moved.
    await tester.dragFrom(
      tester.getTopLeft(find.byKey(DayGrid.viewportKey)) + const Offset(400, 300),
      const Offset(-300, 0),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.textContaining('9:00').first).dx, rulerX);
    final double moved =
        blockX - tester.getTopLeft(find.byKey(const ValueKey<String>('block_a0'))).dx;
    expect(moved, greaterThan(200));
    expect(nameX - tester.getTopLeft(find.text('Doctor 0')).dx, moved);
    // A sideways scroll does not fold the header.
    expect(find.byKey(_full), findsOneWidget);
  });

  testWidgets('800x1280 portrait: the grid has most of the page', (WidgetTester tester) async {
    await _pump(tester, const Size(800, 1280));
    // ignore: avoid_print
    print('800x1280 open: body=${_bodyHeight(tester)} grid=${_gridHeight(tester)}');
    expect(_gridHeight(tester) / _bodyHeight(tester), greaterThanOrEqualTo(0.75));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a short window starts folded and stays folded at the top', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const Size(1024, 640));
    expect(find.byKey(_compact), findsOneWidget);
    expect(find.text('Mon 16 Nov'), findsOneWidget);
    // ignore: avoid_print
    print('1024x640 folded: body=${_bodyHeight(tester)} grid=${_gridHeight(tester)}');
    expect(_gridHeight(tester) / _bodyHeight(tester), greaterThanOrEqualTo(0.8));
    await tester.drag(find.byKey(DayGrid.viewportKey), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(DayGrid.viewportKey), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.byKey(_compact), findsOneWidget);
    // The user can still open everything.
    await tester.tap(find.byKey(const ValueKey<String>('calendar_expand')));
    await tester.pumpAndSettle();
    expect(find.byKey(_full), findsOneWidget);
  });

  testWidgets('the narrowest window (600 wide) and Arabic lay out without overflow', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const Size(600, 640), locale: const Locale('ar', 'EG'));
    expect(find.byKey(_compact), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey<String>('calendar_expand')));
    await tester.pumpAndSettle();
    expect(find.byKey(_full), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the week tab keeps the doctor in the folded bar and scrolls sideways', (
    WidgetTester tester,
  ) async {
    await _pump(tester, const Size(800, 640));
    await tester.tap(find.byKey(const ValueKey<String>('calendar_expand')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week'));
    await tester.pumpAndSettle();
    // The short window folds again on the new tab; the chip names the doctor.
    expect(find.byKey(_compact), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('calendar_compact_chip')),
        matching: find.textContaining('Doctor 0'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
