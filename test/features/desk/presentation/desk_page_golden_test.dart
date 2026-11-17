import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/desk_repository.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/presentation/desk_page.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/pump_app.dart';
import '../domain/desk_fixtures.dart';

class _Repo extends Mock implements DeskRepository {}

class _Policy extends Mock implements PolicyRepository {}

class _Arrive extends Mock implements ArriveUsecase {}

/// Slice 010 T098: the desk in Arabic and English at the two target screens.
void main() {
  const List<({String name, Locale locale})> locales = <({String name, Locale locale})>[
    (name: 'en', locale: Locale('en')),
    (name: 'ar', locale: Locale('ar')),
  ];
  const List<({String name, Size size})> sizes = <({String name, Size size})>[
    (name: '1366', size: Size(1366, 768)),
    (name: '1920', size: Size(1920, 1080)),
  ];

  for (final ({String name, Locale locale}) l in locales) {
    for (final ({String name, Size size}) s in sizes) {
      testWidgets('desk ${l.name} ${s.name}', (WidgetTester tester) async {
        final _Repo repo = _Repo();
        final _Policy policy = _Policy();
        final StreamController<DeskSnapshot> feed = StreamController<DeskSnapshot>.broadcast();
        when(() => repo.watch(any(), any())).thenAnswer((_) => feed.stream);
        when(
          () => policy.watchFor(
            branchId: any(named: 'branchId'),
            doctorId: any(named: 'doctorId'),
          ),
        ).thenAnswer((_) => Stream<BookingSettings>.value(const BookingSettings()));
        final DeskCubit cubit = DeskCubit(
          branchId: 'b1',
          member: null,
          clock: FakeClockService(t0),
          repo: repo,
          policy: policy,
          arriveUsecase: _Arrive(),
        )..start();
        addTearDown(() async {
          await cubit.close();
          await feed.close();
        });

        final GoRouter router = GoRouter(
          routes: <RouteBase>[
            GoRoute(
              path: '/',
              builder: (_, _) => BlocProvider<DeskCubit>.value(
                value: cubit,
                child: Scaffold(
                  body: DeskPage(clock: FakeClockService(t0), branchName: 'Main'),
                ),
              ),
            ),
          ],
        );
        await pumpApp(tester, router: router, locale: l.locale, size: s.size, settle: false);
        feed.add(
          snap(
            tickets: <TicketEntity>[
              ticket('t1', status: TicketStatus.inRoom),
              ticket('t2'),
              ticket('t3', key: 610),
            ],
            appts: <AppointmentEntity>[appt('a9', start: 720)],
            unpaid: const <UnpaidVisit>[
              UnpaidVisit(
                visitId: 'v1',
                contactId: 'c7',
                doctorId: 'd1',
                patientName: 'P v1',
                total: 30000,
              ),
            ],
            tomorrow: const <String>['x1', 'x2'],
          ),
        );
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('images/desk_${l.name}_${s.name}.png'),
        );
      });
    }
  }
}
