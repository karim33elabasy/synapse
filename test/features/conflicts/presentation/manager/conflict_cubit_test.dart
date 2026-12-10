import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/conflicts/domain/conflicts_repository.dart';
import 'package:synapse/features/conflicts/presentation/manager/conflict_cubit.dart';

import '../../../desk/domain/desk_fixtures.dart';

class _Repo extends Mock implements ConflictsRepository {}

class _Cancel extends Mock implements CancelAppointmentUsecase {}

class _FakeCancel extends Fake implements CancelParams {}

BookingConflict _conflict(ConflictKind kind, {String? periodId = 'p1'}) => BookingConflict(
  id: 'k1',
  kind: kind,
  doctorId: 'd1',
  branchId: 'b1',
  date: '2026-11-17',
  periodId: periodId,
  appointmentIds: const <String>['a1', 'a2'],
);

CurrentMember _member(Set<Permission> p) => CurrentMember(
  memberId: 'm1',
  displayName: 'Reception',
  roleKey: RoleKey.receptionist,
  permissions: p,
);

void main() {
  late _Repo repo;
  late _Cancel cancel;

  setUpAll(() => registerFallbackValue(_FakeCancel()));

  setUp(() {
    repo = _Repo();
    cancel = _Cancel();
    when(() => repo.bookings(any())).thenAnswer(
      (_) async => <ConflictBooking>[
        ConflictBooking(appointment: appt('a1'), origin: const BookingOrigin()),
        ConflictBooking(appointment: appt('a2'), origin: const BookingOrigin()),
      ],
    );
    when(() => repo.otherPeriods(any(), any(), any(), any())).thenAnswer(
      (_) async => const <PeriodTarget>[
        PeriodTarget(id: 'p2', startsMin: 900, endsMin: 1020, taken: 5, max: 5),
        PeriodTarget(id: 'p3', startsMin: 1020, endsMin: 1140, taken: 1, max: 5),
      ],
    );
  });

  ConflictCubit make(ConflictKind k, {CurrentMember? member}) =>
      ConflictCubit(conflict: _conflict(k), member: member, repo: repo, cancelUsecase: cancel);

  test('the suggested fix per kind', () {
    expect(ConflictCubit.suggestionFor(ConflictKind.sameNumber), ConflictFix.nextNumber);
    expect(ConflictCubit.suggestionFor(ConflictKind.overLimit), ConflictFix.move);
    expect(ConflictCubit.suggestionFor(ConflictKind.periodGone), ConflictFix.move);
    expect(ConflictCubit.suggestionFor(ConflictKind.timeClash), ConflictFix.move);
    expect(ConflictCubit.suggestionFor(ConflictKind.patientTwice), ConflictFix.cancel);
  });

  test('load reads the bookings and the other periods; the suggested target has room', () async {
    final ConflictCubit c = make(ConflictKind.overLimit);
    await c.load();
    expect(c.state.bookings, hasLength(2));
    expect(c.state.targets, hasLength(2));
    expect(c.suggestedTarget?.id, 'p3');
    await c.close();
  });

  test('next number writes the renumber and reports the number to tell the patient', () async {
    when(() => repo.giveNextNumber('a2')).thenAnswer((_) async => 7);
    final ConflictCubit c = make(ConflictKind.sameNumber);
    await c.load();
    await c.giveNextNumber('a2');
    verify(() => repo.giveNextNumber('a2')).called(1);
    expect(c.state.resolved, isTrue);
    expect(c.state.tellPatientNo, 7);
    await c.close();
  });

  test('move writes the new period', () async {
    when(() => repo.moveToPeriod('a2', 'p3')).thenAnswer((_) async => 2);
    final ConflictCubit c = make(ConflictKind.overLimit);
    await c.load();
    await c.move('a2', 'p3');
    verify(() => repo.moveToPeriod('a2', 'p3')).called(1);
    expect(c.state.tellPatientNo, 2);
    await c.close();
  });

  test('cancel goes through the cancel use case with the reason', () async {
    when(
      () => cancel(params: any(named: 'params')),
    ).thenAnswer((_) async => const Right<Failure, Unit>(unit));
    final ConflictCubit c = make(ConflictKind.patientTwice);
    await c.load();
    await c.cancel('a2', 'other', reasonText: 'duplicate');
    final CancelParams p =
        verify(() => cancel(params: captureAny(named: 'params'))).captured.single as CancelParams;
    expect(p.appointment.id, 'a2');
    expect(p.reasonCode, 'other');
    expect(p.reasonText, 'duplicate');
    expect(c.state.resolved, isTrue);
    await c.close();
  });

  test('keep both is refused without the overbook permission or an approval', () async {
    final ConflictCubit c = make(ConflictKind.overLimit, member: _member(<Permission>{}));
    await c.load();
    expect(c.canKeepBoth, isFalse);
    await c.keepBoth('a2', reasonCode: 'vip');
    verifyNever(() => repo.keepBoth(any(), reasonCode: any(named: 'reasonCode')));
    expect(c.state.failure, isA<NotAllowedFailure>());
    await c.close();
  });

  test('keep both writes the extra with its reason when the member may overbook', () async {
    when(
      () => repo.keepBoth('a2', reasonCode: 'vip', reasonText: null, approvalId: null),
    ).thenAnswer((_) async {});
    final ConflictCubit c = make(
      ConflictKind.overLimit,
      member: _member(<Permission>{Permission.appointmentsOverbook}),
    );
    await c.load();
    await c.keepBoth('a2', reasonCode: 'vip');
    verify(
      () => repo.keepBoth('a2', reasonCode: 'vip', reasonText: null, approvalId: null),
    ).called(1);
    expect(c.state.resolved, isTrue);
    await c.close();
  });

  test('a repository failure surfaces and leaves the conflict open', () async {
    when(() => repo.giveNextNumber('a2')).thenThrow(const NotFoundFailure());
    final ConflictCubit c = make(ConflictKind.sameNumber);
    await c.load();
    await c.giveNextNumber('a2');
    expect(c.state.failure, isA<NotFoundFailure>());
    expect(c.state.resolved, isFalse);
    await c.close();
  });
}
