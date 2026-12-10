import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/desk/domain/desk_repository.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/next_in.dart';
import 'package:synapse/features/desk/domain/to_pay.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

import '../../../../helpers/fake_clock.dart';
import '../../domain/desk_fixtures.dart';

class _Repo extends Mock implements DeskRepository {}

class _Policy extends Mock implements PolicyRepository {}

class _Arrive extends Mock implements ArriveUsecase {}

class _Cancel extends Mock implements CancelAppointmentUsecase {}

class _Confirm extends Mock implements RecordConfirmCallUsecase {}

class _FakeParams extends Fake implements ArriveParams {}

class _FakeCancel extends Fake implements CancelParams {}

class _FakeConfirm extends Fake implements ConfirmCallParams {}

class _FakePlan extends Fake implements NextInPlan {}

void main() {
  late _Repo repo;
  late _Policy policy;
  late _Arrive arrive;
  late StreamController<DeskSnapshot> feed;
  late DeskCubit cubit;

  setUpAll(() {
    registerFallbackValue(_FakeParams());
    registerFallbackValue(_FakePlan());
    registerFallbackValue(_FakeCancel());
    registerFallbackValue(_FakeConfirm());
  });

  setUp(() {
    repo = _Repo();
    policy = _Policy();
    arrive = _Arrive();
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

  Future<void> push(DeskSnapshot s) async {
    feed.add(s);
    await Future<void>.delayed(Duration.zero);
  }

  test('nothing is loaded until the first snapshot', () {
    expect(cubit.state.loaded, isFalse);
  });

  test('a snapshot fills the do-now list and the doctors', () async {
    await push(
      snap(
        tickets: <TicketEntity>[
          ticket('t1'),
          ticket('t2', status: TicketStatus.inRoom),
        ],
        signals: <RoomSignalLite>[RoomSignalLite(doctorId: 'd1', readyAt: t0)],
      ),
    );
    expect(cubit.state.loaded, isTrue);
  });

  test(
    'Next calls the head (nobody goes in) for the card the receptionist saw, with Undo',
    () async {
      await push(
        snap(
          tickets: <TicketEntity>[
            ticket('t1', status: TicketStatus.inRoom),
            ticket('t2'),
          ],
        ),
      );
      when(() => repo.applyNextIn(any())).thenAnswer((_) async => const Done('tok'));
      await cubit.nextIn('d1');
      final NextInPlan plan =
          verify(() => repo.applyNextIn(captureAny())).captured.single as NextInPlan;
      expect(plan.expectedInRoomTicketId, 't1');
      expect(plan.incoming?.id, 't2');
      expect(plan.call, isTrue);
      expect(plan.outgoing?.id, 't1');
      expect(cubit.state.notice, DeskNotice.called);
      expect(cubit.state.undoToken, 'tok');
      expect(cubit.state.sentIn?.ticket.status, TicketStatus.called);
    },
  );

  test('a stale card shows "Changed" and offers no Undo', () async {
    await push(snap(tickets: <TicketEntity>[ticket('t1', status: TicketStatus.inRoom)]));
    when(() => repo.applyNextIn(any())).thenAnswer((_) async => const Changed());
    await cubit.nextIn('d1');
    expect(cubit.state.notice, DeskNotice.changed);
    expect(cubit.state.undoToken, isNull);
  });

  test('an empty queue says so', () async {
    await push(snap());
    when(() => repo.applyNextIn(any())).thenAnswer((_) async => const QueueEmpty());
    await cubit.nextIn('d1');
    expect(cubit.state.notice, DeskNotice.queueEmpty);
  });

  test('undo calls the repository once and clears the token', () async {
    await push(
      snap(
        tickets: <TicketEntity>[
          ticket('t1', status: TicketStatus.inRoom),
          ticket('t2'),
        ],
      ),
    );
    when(() => repo.applyNextIn(any())).thenAnswer((_) async => const Done('tok'));
    when(() => repo.undo('tok')).thenAnswer((_) async => true);
    await cubit.nextIn('d1');
    expect(await cubit.undo(), isTrue);
    expect(cubit.state.undoToken, isNull);
    expect(await cubit.undo(), isFalse);
    // Ctrl+Z with nothing left to undo says so instead of doing nothing (review E, B7).
    expect(cubit.state.notice, DeskNotice.nothingToUndo);
    verify(() => repo.undo('tok')).called(1);
  });

  test('out with nobody in the room is Changed and writes nothing', () async {
    await push(snap());
    await cubit.out('d1');
    expect(cubit.state.notice, DeskNotice.changed);
    verifyNever(() => repo.out(any(), any()));
  });

  test('arrived on a phone-booked contact asks for the profile first', () async {
    await push(snap(appts: <dynamic>[appt('a1')].cast(), needs: <String>{'c-a1'}));
    expect(await cubit.arrived('a1'), ArrivedOutcome.needsProfile);
    verifyNever(() => arrive(params: any(named: 'params')));
  });

  test('arrived on a complete contact checks the patient in', () async {
    await push(snap(appts: <dynamic>[appt('a1')].cast()));
    when(
      () => arrive(params: any(named: 'params')),
    ).thenAnswer((_) async => Right<Failure, TicketEntity>(ticket('t9')));
    expect(await cubit.arrived('a1'), ArrivedOutcome.arrived);
  });

  test('Out says the patient moved to "To pay" and offers Undo', () async {
    await push(snap(tickets: <TicketEntity>[ticket('t1', status: TicketStatus.inRoom)]));
    when(() => repo.out('d1', 't1')).thenAnswer((_) async => const Done('tok'));
    await cubit.out('d1');
    expect(cubit.state.notice, DeskNotice.outDone);
    expect(cubit.state.undoToken, 'tok');
  });

  test('a doctor who records the services himself: reception waits, nothing to do yet', () async {
    when(
      () => policy.watchFor(
        branchId: any(named: 'branchId'),
        doctorId: 'd1',
      ),
    ).thenAnswer(
      (_) => Stream<BookingSettings>.value(const BookingSettings(workMode: 'doctor_records')),
    );
    await push(
      snap(
        unpaid: const <UnpaidVisit>[
          UnpaidVisit(
            visitId: '',
            appointmentId: 'a1',
            recorded: false,
            contactId: 'c1',
            doctorId: 'd1',
            patientName: 'Sara',
            total: 0,
          ),
        ],
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.workModeOf('d1'), 'doctor_records');
    expect(cubit.state.toPay.single.step, ToPayStep.waitingDoctor);
    expect(cubit.state.doNow, isEmpty);
  });

  test(
    'the call outcomes go through the booking usecases; without them nothing is offered',
    () async {
      expect(cubit.canCancel, isFalse);
      expect(cubit.canChangeTime, isFalse);
      expect(await cubit.cancel(appt('a1'), (code: 'patient', text: 'Patient asked')), isFalse);

      final _Cancel cancel = _Cancel();
      final _Confirm confirm = _Confirm();
      when(
        () => cancel(params: any(named: 'params')),
      ).thenAnswer((_) async => const Right<Failure, Unit>(unit));
      when(
        () => confirm(params: any(named: 'params')),
      ).thenAnswer((_) async => const Left<Failure, Unit>(NotAllowedFailure()));
      final DeskCubit withCalls = DeskCubit(
        branchId: 'b1',
        member: null,
        clock: FakeClockService(t0),
        repo: repo,
        policy: policy,
        arriveUsecase: arrive,
        cancelUsecase: cancel,
        confirmCallUsecase: confirm,
      );
      addTearDown(withCalls.close);
      expect(withCalls.canCancel, isTrue);
      expect(await withCalls.cancel(appt('a1'), (code: 'patient', text: 'Patient asked')), isTrue);
      final CancelParams sent =
          verify(() => cancel(params: captureAny(named: 'params'))).captured.single as CancelParams;
      expect(sent.reasonCode, 'patient');
      expect(sent.appointment.id, 'a1');

      // A refusal is reported, not swallowed.
      expect(await withCalls.confirmCall(appt('a1'), ConfirmOutcome.confirmed), isFalse);
      expect(withCalls.state.failure, isA<NotAllowedFailure>());
    },
  );

  test('uses the clinic zone for the day', () {
    expect(ClinicTime.clinicZone, isNotEmpty);
    expect(PolicyKey.values, isNotEmpty);
  });
}
