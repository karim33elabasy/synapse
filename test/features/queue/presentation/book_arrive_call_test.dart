import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_repo.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/repo/booking_repo.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/repo/queue_repo.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';
import 'package:synapse/features/queue/presentation/manager/queue_cubit.dart';
import 'package:synapse/features/queue/presentation/queue_screen.dart';

import '../../../helpers/fake_clock.dart';
import '../../../helpers/pump_app.dart';

Stream<Either<Failure, T>> _one<T>(T v) => Stream<Either<Failure, T>>.value(Right<Failure, T>(v));

const DoctorEntity _doctor = DoctorEntity(
  id: 'd1',
  name: 'Hala Samir',
  departmentId: 'dep',
  offersAllOfSpecialty: true,
  isActive: true,
);

class _Live<T> {
  _Live(this.value);

  T value;
  final StreamController<T> _c = StreamController<T>.broadcast();

  Stream<Either<Failure, T>> watch() =>
      Stream<Either<Failure, T>>.multi((MultiStreamController<Either<Failure, T>> out) {
        out.add(Right<Failure, T>(value));
        final StreamSubscription<T> sub = _c.stream.listen((T v) => out.add(Right<Failure, T>(v)));
        out.onCancel = sub.cancel;
      });

  void set(T v) {
    value = v;
    _c.add(v);
  }
}

class _QueueRepo implements QueueRepo {
  final _Live<List<AppointmentEntity>> arrivals =
      _Live<List<AppointmentEntity>>(<AppointmentEntity>[
        const AppointmentEntity(
          id: 'a1',
          branchId: 'b1',
          doctorId: 'd1',
          contactId: 'c1',
          kind: AppointmentKind.newVisit,
          source: AppointmentSource.desk,
          date: '2026-11-16',
          status: AppointmentStatus.booked,
          startsMin: 18 * 60 + 30,
          endsMin: 19 * 60,
          patientName: 'Ahmed Mostafa',
          doctorName: 'Hala Samir',
        ),
      ]);
  final _Live<List<TicketEntity>> tickets = _Live<List<TicketEntity>>(<TicketEntity>[]);

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> watchArrivals(String b, DateTime d) =>
      arrivals.watch();

  @override
  Stream<Either<Failure, List<TicketEntity>>> watchQueue(String b, DateTime d) => tickets.watch();

  @override
  Stream<Either<Failure, List<QueueMoveEntity>>> watchMoves(String b, DateTime d) =>
      _one(const <QueueMoveEntity>[]);

  @override
  Future<Either<Failure, Unit>> reconcile() async => const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, TicketEntity>> arrive(ArriveParams p) async {
    const TicketEntity t = TicketEntity(
      id: 't1',
      appointmentId: 'a1',
      branchId: 'b1',
      doctorId: 'd1',
      contactId: 'c1',
      date: '2026-11-16',
      ticketNo: 'A-1',
      dueKey: 18 * 60 + 30,
      status: TicketStatus.waiting,
      bookedOnTime: true,
      patientName: 'Ahmed Mostafa',
    );
    arrivals.set(<AppointmentEntity>[]);
    tickets.set(<TicketEntity>[t]);
    return const Right<Failure, TicketEntity>(t);
  }

  @override
  Future<Either<Failure, TicketEntity>> callNext(CallNextParams p) async {
    final TicketEntity t = p.ordered.first.copyWith(status: TicketStatus.called);
    tickets.set(<TicketEntity>[t]);
    return Right<Failure, TicketEntity>(t);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used');
}

class _DoctorsRepo implements DoctorsRepo {
  @override
  Stream<Either<Failure, List<DoctorEntity>>> watchDoctors({
    String query = '',
    bool includeInactive = false,
  }) => _one(const <DoctorEntity>[_doctor]);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used');
}

class _RulesRepo implements ClinicRulesRepo {
  @override
  Stream<Either<Failure, ClinicRules>> watchClinicRules() => _one(const ClinicRules());

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used');
}

class _BookingRepo implements BookingRepo {
  @override
  Stream<Either<Failure, BookingSettings?>> watchDoctorSettings(String d, BookingSettings f) =>
      _one<BookingSettings?>(null);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('not used');
}

void main() {
  testWidgets('arrived gives a ticket; call next moves the patient to Called', (
    WidgetTester tester,
  ) async {
    final _QueueRepo queue = _QueueRepo();
    final _RulesRepo rules = _RulesRepo();
    final QueueCubit cubit = QueueCubit(
      branchId: 'b1',
      member: const CurrentMember(
        memberId: 'm1',
        displayName: 'Mona',
        roleKey: RoleKey.receptionist,
        permissions: <Permission>{Permission.queueManage},
      ),
      // Monday 16 Nov 2026, 18:00 in Cairo.
      clock: FakeClockService(DateTime.utc(2026, 11, 16, 16)),
      watchClinicRulesUsecase: WatchClinicRulesUsecase(repo: rules),
      watchArrivalsUsecase: WatchArrivalsUsecase(repo: queue),
      watchQueueUsecase: WatchQueueUsecase(repo: queue),
      watchQueueMovesUsecase: WatchQueueMovesUsecase(repo: queue),
      watchDoctorsUsecase: WatchDoctorsUsecase(repo: _DoctorsRepo()),
      watchBookingSettingsUsecase: WatchBookingSettingsUsecase(repo: _BookingRepo(), rules: rules),
      reconcileTicketsUsecase: ReconcileTicketsUsecase(repo: queue),
      arriveUsecase: ArriveUsecase(repo: queue),
      undoArrivalUsecase: UndoArrivalUsecase(repo: queue),
      callNextUsecase: CallNextUsecase(repo: queue),
      setTicketStageUsecase: SetTicketStageUsecase(repo: queue),
      moveTicketUsecase: MoveTicketUsecase(repo: queue),
      setUrgentUsecase: SetUrgentUsecase(repo: queue),
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Material(
            child: BlocProvider<QueueCubit>(
              create: (_) => cubit..start(),
              child: const QueueScreen(),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Ahmed Mostafa'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('arrive_a1')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('A-1'), findsOneWidget);

    await tester.tap(find.text('Queue').last);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const ValueKey<String>('call_next')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Called'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('in_room_t1')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
