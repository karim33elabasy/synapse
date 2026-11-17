import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/conflicts/domain/conflicts_repository.dart';
import 'package:synapse/features/conflicts/presentation/conflict_sheet.dart';
import 'package:synapse/features/conflicts/presentation/manager/conflict_cubit.dart';

import '../../../helpers/pump_app.dart';
import '../../desk/domain/desk_fixtures.dart';

class _Repo extends Mock implements ConflictsRepository {}

class _Cancel extends Mock implements CancelAppointmentUsecase {}

void main() {
  testWidgets(
    'a same-number conflict offers the suggested fix first (and no keep-both without permission)',
    (WidgetTester tester) async {
      final _Repo repo = _Repo();
      when(() => repo.bookings(any())).thenAnswer(
        (_) async => <ConflictBooking>[
          ConflictBooking(appointment: appt('a1'), origin: const BookingOrigin()),
          ConflictBooking(
            appointment: appt('a2'),
            origin: BookingOrigin(createdAt: DateTime.utc(2026, 11, 17, 9)),
          ),
        ],
      );
      when(
        () => repo.otherPeriods(any(), any(), any(), any()),
      ).thenAnswer((_) async => const <PeriodTarget>[]);
      when(() => repo.giveNextNumber('a2')).thenAnswer((_) async => 8);

      final ConflictCubit cubit = ConflictCubit(
        conflict: const BookingConflict(
          id: 'k1',
          kind: ConflictKind.sameNumber,
          doctorId: 'd1',
          branchId: 'b1',
          date: '2026-11-17',
          periodId: 'p1',
          appointmentIds: <String>['a1', 'a2'],
          detail: <String, Object?>{'booking_no': 3},
        ),
        member: null,
        repo: repo,
        cancelUsecase: _Cancel(),
      );
      await tester.runAsync(cubit.load);

      final GoRouter router = GoRouter(
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (BuildContext c, GoRouterState _) => Scaffold(
              body: TextButton(
                key: const ValueKey<String>('open'),
                onPressed: () =>
                    showConflictSheet(c, cubit: cubit, cancelReasons: const <Reason>[]),
                child: const Text('open'),
              ),
            ),
          ),
        ],
      );
      await pumpApp(tester, router: router, size: const Size(1400, 1000), settle: false);
      await tester.tap(find.byKey(const ValueKey<String>('open')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // The suggested fix is the first button and needs exactly one tap.
      // The suggested fix (a new number) is offered first and is the only step; the cubit tests
      // cover what the tap does.
      final Finder next = find.byKey(const ValueKey<String>('conflict_fix_nextNumber'));
      expect(next, findsOneWidget);
      expect(find.byKey(const ValueKey<String>('conflict_fix_move')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('conflict_fix_cancel')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('conflict_fix_keepBoth')), findsNothing);
      expect(
        tester.getTopLeft(next).dy,
        lessThan(tester.getTopLeft(find.byKey(const ValueKey<String>('conflict_fix_move'))).dy),
      );
    },
  );
}
