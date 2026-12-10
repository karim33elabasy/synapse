import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/repo/booking_repo.dart';
import 'package:synapse/features/booking/domain/rules/period_capacity.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

class _Repo extends Mock implements BookingRepo {}

class _Policies extends Mock implements PolicyRepository {}

class _FakeBook extends Fake implements BookParams {}

const PeriodEntity _period = PeriodEntity(
  id: 'p1',
  scheduleId: 's1',
  doctorId: 'd1',
  branchId: 'b1',
  weekday: 1,
  startsMin: 540,
  endsMin: 720,
);

CurrentMember _member({bool overbook = false}) => CurrentMember(
  memberId: 'm1',
  displayName: 'Desk',
  roleKey: RoleKey.receptionist,
  permissions: <Permission>{
    Permission.appointmentsManage,
    if (overbook) Permission.appointmentsOverbook,
  },
);

BookPeriodParams _params({
  AppointmentBookingMode mode = AppointmentBookingMode.period,
  bool overbook = false,
  CurrentMember? member,
}) => BookPeriodParams(
  member: member ?? _member(),
  contactId: 'c1',
  doctorId: 'd1',
  branchId: 'b1',
  date: DateTime(2026, 11, 20),
  period: _period,
  mode: mode,
  overbook: overbook,
);

void main() {
  late _Repo repo;
  late _Policies policies;
  late BookPeriodUsecase usecase;

  setUpAll(() => registerFallbackValue(_FakeBook()));

  void arrange({required BookingSettings settings, List<AppointmentEntity> existing = const []}) {
    when(
      () => policies.watchFor(
        branchId: any(named: 'branchId'),
        doctorId: any(named: 'doctorId'),
      ),
    ).thenAnswer((_) => Stream<BookingSettings>.value(settings));
    when(
      () => repo.watchPeriodAppts(any(), any(), any(), any()),
    ).thenAnswer((_) => Stream<Either<Failure, List<AppointmentEntity>>>.value(Right(existing)));
    when(() => repo.book(any())).thenAnswer((_) async => const Right<Failure, String>('new-id'));
  }

  setUp(() {
    repo = _Repo();
    policies = _Policies();
    usecase = BookPeriodUsecase(repo: repo, policies: policies);
  });

  test('books into a period with room: mode, period id and snapshot are written', () async {
    arrange(settings: const BookingSettings(policy: BookingPolicy.period, maxPerPeriod: 10));
    final r = await usecase(params: _params());
    final BookPeriodOutcome o = r.getOrElse(() => throw StateError('failed'));
    expect(o.booked, isTrue);
    final BookParams p = verify(() => repo.book(captureAny())).captured.single as BookParams;
    expect(p.bookingMode, AppointmentBookingMode.period);
    expect(p.periodId, 'p1');
    expect(p.startsMin, 540);
    expect(p.isExtra, isFalse);
    expect(p.policySnapshot!['policy'], 'period');
    expect(p.policySnapshot!['period_max'], 10);
  });

  test('booking_order keeps its mode', () async {
    arrange(settings: const BookingSettings(policy: BookingPolicy.bookingOrder, maxPerPeriod: 10));
    await usecase(params: _params(mode: AppointmentBookingMode.bookingOrder));
    final BookParams p = verify(() => repo.book(captureAny())).captured.single as BookParams;
    expect(p.bookingMode, AppointmentBookingMode.bookingOrder);
  });

  test('a full period without overbook asks the screen, and books nothing', () async {
    arrange(
      settings: const BookingSettings(
        policy: BookingPolicy.period,
        maxPerPeriod: 1,
        allowOver: true,
      ),
      existing: <AppointmentEntity>[
        const AppointmentEntity(
          id: 'a1',
          branchId: 'b1',
          doctorId: 'd1',
          contactId: 'c9',
          kind: AppointmentKind.newVisit,
          source: AppointmentSource.desk,
          date: '2026-11-20',
          status: AppointmentStatus.booked,
          periodId: 'p1',
        ),
      ],
    );
    final r = await usecase(params: _params(member: _member(overbook: true)));
    final BookPeriodOutcome o = r.getOrElse(() => throw StateError('failed'));
    expect(o.booked, isFalse);
    expect(o.decision, BookDecision.fullCanOverbook);
    verifyNever(() => repo.book(any()));
  });

  test('a member without appointments.manage is refused', () async {
    arrange(settings: const BookingSettings(policy: BookingPolicy.period));
    final r = await usecase(
      params: _params(
        member: const CurrentMember(
          memberId: 'm2',
          displayName: 'Nobody',
          roleKey: RoleKey.receptionist,
          permissions: <Permission>{},
        ),
      ),
    );
    expect(r.isLeft(), isTrue);
    verifyNever(() => repo.book(any()));
  });

  test('a fixed-time mode is not a period booking', () async {
    arrange(settings: const BookingSettings());
    final r = await usecase(params: _params(mode: AppointmentBookingMode.fixedTime));
    expect(r.isLeft(), isTrue);
  });
}
