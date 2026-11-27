import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/domain/entities/money_task.dart';
import 'package:synapse/features/doctor_day/domain/repo/doctor_day_repo.dart';
import 'package:synapse/features/doctor_day/domain/repo/money_tasks_repo.dart';
import 'package:synapse/features/doctor_day/domain/rules/money_approvals.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

/// The cancel reason code written on every booking the absence changes.
const String kDoctorAbsentReason = 'doctor_absent';

bool _canManage(CurrentMember? m) => m != null && m.can(Permission.appointmentsManage);

/// Recording, changing and ending an absence needs `doctors.absence` (specs/011 R13); the other
/// day statuses (closed, limited, leaving early, late) keep `appointments.manage`.
bool _canSet(CurrentMember? m, DoctorDayStatus s) =>
    m != null &&
    m.can(
      s.kind == DayStatusKind.absent ? Permission.doctorsAbsence : Permission.appointmentsManage,
    );

class WatchDayBoardUsecase extends StreamUsecase<DayBoard, ({String branchId, String date})> {
  const WatchDayBoardUsecase({required this.repo});

  final DoctorDayRepo repo;

  @override
  Stream<Either<Failure, DayBoard>> call({required ({String branchId, String date}) params}) =>
      repo.watchBoard(params.branchId, params.date);
}

Failure? _invalid(DoctorDayStatus s) {
  final int? late = s.lateMin;
  if (late != null && (late < 1 || late > 600)) {
    return const ValidationFailure(field: 'late_min', messageKey: 'errors.required');
  }
  return switch (s.kind) {
    DayStatusKind.limited when (s.maxBookings ?? 0) < 1 || (s.maxBookings ?? 0) > 500 =>
      const ValidationFailure(field: 'max_bookings', messageKey: 'errors.required'),
    DayStatusKind.leavesAt when s.leavesAtMin == null => const ValidationFailure(
      field: 'leaves_at',
      messageKey: 'errors.required',
    ),
    DayStatusKind.absent when s.reason == null => const ReasonRequiredFailure(),
    DayStatusKind.absent
        when s.reason == DayAbsenceReason.other && (s.reasonText ?? '').trim().isEmpty =>
      const ReasonRequiredFailure(),
    _ => null,
  };
}

/// "Stop new bookings today", "Not available today", "Coming late" and "Back today" (specs/011).
class SetDoctorDayStatusUsecase
    extends MainUsecase<Unit, ({CurrentMember? member, DoctorDayStatus status})> {
  const SetDoctorDayStatusUsecase({required this.repo});

  final DoctorDayRepo repo;

  @override
  Future<Either<Failure, Unit>> call({
    required ({CurrentMember? member, DoctorDayStatus status}) params,
  }) async {
    if (!_canSet(params.member, params.status)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    final Failure? invalid = _invalid(params.status);
    if (invalid != null) {
      return Left<Failure, Unit>(invalid);
    }
    return repo.setStatus(params.status);
  }
}

/// «وصل» on the Desk's attendance card (phase 2): anyone who works the bookings (`appointments.manage`).
class MarkDoctorArrivedUsecase
    extends
        MainUsecase<
          Unit,
          ({CurrentMember? member, String doctorId, String branchId, String date})
        > {
  const MarkDoctorArrivedUsecase({required this.repo});

  final DoctorDayRepo repo;

  @override
  Future<Either<Failure, Unit>> call({
    required ({CurrentMember? member, String doctorId, String branchId, String date}) params,
  }) async {
    if (params.member == null || !params.member!.can(Permission.appointmentsManage)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.markArrived(
      doctorId: params.doctorId,
      branchId: params.branchId,
      date: params.date,
    );
  }
}

/// The doctor away for several days or at all his branches: one override per branch and day.
class SetDoctorDayStatusesUsecase
    extends MainUsecase<Unit, ({CurrentMember? member, List<DoctorDayStatus> statuses})> {
  const SetDoctorDayStatusesUsecase({required this.repo});

  final DoctorDayRepo repo;

  /// At most this many rows in one go (a long absence is a schedule change, not a day override).
  static const int maxRows = 400;

  @override
  Future<Either<Failure, Unit>> call({
    required ({CurrentMember? member, List<DoctorDayStatus> statuses}) params,
  }) async {
    if (params.statuses.any((DoctorDayStatus st) => !_canSet(params.member, st))) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if (params.statuses.isEmpty || params.statuses.length > maxRows) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'dates', messageKey: 'errors.required'),
      );
    }
    for (final DoctorDayStatus st in params.statuses) {
      final Failure? invalid = _invalid(st);
      if (invalid != null) {
        return Left<Failure, Unit>(invalid);
      }
    }
    return repo.setStatuses(params.statuses);
  }
}

class WatchAffectedUsecase extends StreamUsecase<List<AffectedPatient>, AffectedQuery> {
  const WatchAffectedUsecase({required this.repo});

  final DoctorDayRepo repo;

  @override
  Stream<Either<Failure, List<AffectedPatient>>> call({required AffectedQuery params}) =>
      repo.watchAffected(params);
}

class NextPlacesParams {
  const NextPlacesParams({
    required this.doctorId,
    required this.branchId,
    required this.from,
    this.minutes = 0,
    this.days = 14,
    this.count = 40,
  });

  final String doctorId;
  final String branchId;

  /// The first day looked at.
  final DateTime from;

  /// The visit length; 0 uses the doctor's default.
  final int minutes;
  final int days;
  final int count;
}

/// The doctor's next free times (or periods with room), from [NextPlacesParams.from] on.
class NextFreePlacesUsecase extends MainUsecase<List<FreePlace>, NextPlacesParams> {
  const NextFreePlacesUsecase({
    required this.policy,
    required this.freeTimes,
    required this.periods,
  });

  final WatchResolvedPolicyUsecase policy;
  final WatchFreeTimesUsecase freeTimes;
  final WatchDoctorPeriodsUsecase periods;

  @override
  Future<Either<Failure, List<FreePlace>>> call({required NextPlacesParams params}) async {
    final Either<Failure, BookingSettings> s = await policy(
      params: (doctorId: params.doctorId, branchId: params.branchId),
    ).first;
    return s.fold(Left<Failure, List<FreePlace>>.new, (BookingSettings bs) async {
      final List<FreePlace> out = <FreePlace>[];
      if (bs.policy == BookingPolicy.walkIn) {
        return Right<Failure, List<FreePlace>>(out);
      }
      final bool byPeriod =
          bs.policy == BookingPolicy.period || bs.policy == BookingPolicy.bookingOrder;
      final DateTime f = params.from;
      for (int i = 0; i < params.days && out.length < params.count; i++) {
        final DateTime day = DateTime(f.year, f.month, f.day + i);
        if (byPeriod) {
          final Either<Failure, List<PeriodDay>> r = await periods(
            params: (doctorId: params.doctorId, branchId: params.branchId, date: day),
          ).first;
          for (final PeriodDay pd in r.getOrElse(() => const <PeriodDay>[])) {
            final int taken = pd.appointments
                .where((AppointmentEntity a) => a.status.isLive && !a.isWalkIn)
                .length;
            final int? max = bs.periodMax;
            if (max != null && taken >= max) {
              continue;
            }
            out.add(
              FreePlace(
                day: day,
                startsMin: pd.period.startsMin,
                period: pd.period,
                left: max == null ? null : max - taken,
                branchId: params.branchId,
              ),
            );
          }
        } else {
          final Either<Failure, List<FreeTime>> r = await freeTimes(
            params: FreeTimesParams(
              doctorId: params.doctorId,
              branchId: params.branchId,
              day: day,
              minutes: params.minutes,
            ),
          ).first;
          for (final FreeTime t in r.getOrElse(() => const <FreeTime>[])) {
            if (out.length >= params.count) {
              break;
            }
            out.add(FreePlace(day: day, startsMin: t.startsMin, branchId: params.branchId));
          }
        }
      }
      return Right<Failure, List<FreePlace>>(out);
    });
  }
}

class ApplyAbsenceParams {
  const ApplyAbsenceParams({
    required this.member,
    required this.branchId,
    required this.today,
    required this.nowMin,
    required this.reasonText,
    required this.decisions,
  });

  final CurrentMember? member;
  final String branchId;
  final DateTime today;
  final int nowMin;

  /// Written on every change, e.g. "Doctor absent – emergency".
  final String reasonText;
  final List<(AffectedPatient, PatientDecision)> decisions;
}

/// Applies one decision per affected patient with the normal booking and queue use cases, so each
/// change writes its own audit row and history event. Returns one result per patient; a failed one
/// is reported, the others still go through.
class ApplyAbsenceUsecase extends MainUsecase<List<AppliedChange>, ApplyAbsenceParams> {
  const ApplyAbsenceUsecase({
    required this.repo,
    required this.policy,
    required this.freeTimes,
    required this.periods,
    required this.reschedule,
    required this.cancel,
    required this.book,
    required this.bookPeriod,
    required this.undoArrival,
  });

  final DoctorDayRepo repo;
  final WatchResolvedPolicyUsecase policy;
  final WatchFreeTimesUsecase freeTimes;
  final WatchDoctorPeriodsUsecase periods;
  final RescheduleAppointmentUsecase reschedule;
  final CancelAppointmentUsecase cancel;
  final BookAppointmentUsecase book;
  final BookPeriodUsecase bookPeriod;
  final UndoArrivalUsecase undoArrival;

  @override
  Future<Either<Failure, List<AppliedChange>>> call({required ApplyAbsenceParams params}) async {
    if (!_canManage(params.member)) {
      return const Left<Failure, List<AppliedChange>>(NotAllowedFailure());
    }
    final List<AppliedChange> out = <AppliedChange>[];
    for (final (AffectedPatient p, PatientDecision d) in params.decisions) {
      out.add(await _one(params, p, d));
    }
    return Right<Failure, List<AppliedChange>>(out);
  }

  Future<AppliedChange> _one(ApplyAbsenceParams ps, AffectedPatient p, PatientDecision d) async {
    AppliedChange fail(Failure f) => AppliedChange(patient: p, decision: d, failure: f);
    final AppointmentEntity a = p.appointment;
    switch (d.kind) {
      case DecisionKind.cancel:
        final Either<Failure, Unit> r = await _cancel(ps, a);
        return r.fold(fail, (_) => AppliedChange(patient: p, decision: d));
      case DecisionKind.sendHome:
        final Either<Failure, Unit> r = await _sendHome(ps, p);
        return r.fold(fail, (_) => AppliedChange(patient: p, decision: d));
      case DecisionKind.otherDoctor:
        final String? to = d.doctorId;
        if (to == null) {
          return fail(const NoPlaceFailure());
        }
        if (p.ticket != null) {
          final Either<Failure, Unit> r = await repo.moveTicketToDoctor(
            ticket: p.ticket!,
            toDoctorId: to,
            reasonCode: kDoctorAbsentReason,
            reasonText: ps.reasonText,
            periodId: await _periodNow(ps, to, a.branchId),
          );
          return r.fold(fail, (_) => AppliedChange(patient: p, decision: d, doctorId: to));
        }
        return _toOtherDoctor(ps, p, d, to);
      case DecisionKind.sameDoctorLater:
        final FreePlace? place = d.place;
        if (place == null || p.ticket != null) {
          return fail(const NoPlaceFailure());
        }
        final Either<Failure, BookingSettings> s = await policy(
          params: (doctorId: a.doctorId, branchId: a.branchId),
        ).first;
        return s.fold(fail, (BookingSettings bs) async {
          final Either<Failure, Unit> r = await _move(ps, a, a.doctorId, bs, place);
          return r.fold(
            fail,
            (_) => AppliedChange(
              patient: p,
              decision: d,
              day: place.day,
              startsMin: place.startsMin,
              doctorId: a.doctorId,
            ),
          );
        });
    }
  }

  /// The new doctor's period today that covers now, so a moved waiting patient counts in it; null
  /// when none does (or the periods cannot be read).
  Future<String?> _periodNow(ApplyAbsenceParams ps, String doctorId, String branchId) async {
    final Either<Failure, List<PeriodDay>> r = await periods(
      params: (doctorId: doctorId, branchId: branchId, date: ps.today),
    ).first;
    for (final PeriodDay pd in r.getOrElse(() => const <PeriodDay>[])) {
      final PeriodEntity per = pd.period;
      if (per.startsMin <= ps.nowMin && ps.nowMin < per.startsMin + per.lengthMin) {
        return per.id;
      }
    }
    return null;
  }

  Future<Either<Failure, Unit>> _cancel(ApplyAbsenceParams ps, AppointmentEntity a) => cancel(
    params: CancelParams(
      member: ps.member,
      appointment: a,
      reasonCode: kDoctorAbsentReason,
      reasonText: ps.reasonText,
    ),
  );

  Future<Either<Failure, Unit>> _sendHome(ApplyAbsenceParams ps, AffectedPatient p) async {
    final Either<Failure, Unit> undone = await undoArrival(
      params: TicketActionParams(
        member: ps.member,
        ticket: p.ticket!,
        reasonCode: kDoctorAbsentReason,
        reasonText: ps.reasonText,
      ),
    );
    if (undone.isLeft() || p.appointment.isWalkIn) {
      return undone;
    }
    // The arrival is undone: the booking is back to booked, and can now be cancelled.
    return _cancel(ps, _booked(p.appointment));
  }

  /// Another doctor today: the first free time from the booked one (or from now), or the first
  /// period with room.
  Future<AppliedChange> _toOtherDoctor(
    ApplyAbsenceParams ps,
    AffectedPatient p,
    PatientDecision d,
    String to,
  ) async {
    AppliedChange fail(Failure f) => AppliedChange(patient: p, decision: d, failure: f);
    final AppointmentEntity a = p.appointment;
    final DateTime day = DateTime.parse(a.date);
    final Either<Failure, BookingSettings> s = await policy(
      params: (doctorId: to, branchId: a.branchId),
    ).first;
    return s.fold(fail, (BookingSettings bs) async {
      final bool isToday = day == ps.today;
      final FreePlace? place = await _firstPlace(
        bs,
        doctorId: to,
        branchId: a.branchId,
        day: day,
        minutes: _length(a, bs),
        fromMin: isToday ? (a.startsMin ?? ps.nowMin).clamp(ps.nowMin, 24 * 60) : a.startsMin,
        notBeforeMin: isToday ? ps.nowMin : null,
      );
      if (place == null) {
        return fail(const NoPlaceFailure());
      }
      final Either<Failure, Unit> r = await _move(ps, a, to, bs, place);
      return r.fold(
        fail,
        (_) => AppliedChange(
          patient: p,
          decision: d,
          day: day,
          startsMin: place.startsMin,
          doctorId: to,
        ),
      );
    });
  }

  Future<FreePlace?> _firstPlace(
    BookingSettings bs, {
    required String doctorId,
    required String branchId,
    required DateTime day,
    required int minutes,
    int? fromMin,
    int? notBeforeMin,
  }) async {
    if (bs.policy == BookingPolicy.walkIn) {
      return null;
    }
    if (bs.policy == BookingPolicy.period || bs.policy == BookingPolicy.bookingOrder) {
      final Either<Failure, List<PeriodDay>> r = await periods(
        params: (doctorId: doctorId, branchId: branchId, date: day),
      ).first;
      for (final PeriodDay pd in r.getOrElse(() => const <PeriodDay>[])) {
        final PeriodEntity per = pd.period;
        if (notBeforeMin != null && per.startsMin + per.lengthMin <= notBeforeMin) {
          continue;
        }
        final int taken = pd.appointments
            .where((AppointmentEntity x) => x.status.isLive && !x.isWalkIn)
            .length;
        final int? max = bs.periodMax;
        if (max == null || taken < max) {
          return FreePlace(day: day, startsMin: per.startsMin, period: per);
        }
      }
      return null;
    }
    final Either<Failure, List<FreeTime>> r = await freeTimes(
      params: FreeTimesParams(
        doctorId: doctorId,
        branchId: branchId,
        day: day,
        minutes: minutes,
        notBeforeMin: notBeforeMin,
      ),
    ).first;
    final List<FreeTime> free = r.getOrElse(() => const <FreeTime>[]);
    if (free.isEmpty) {
      return null;
    }
    final int from = fromMin ?? 0;
    final FreeTime pick = free.firstWhere(
      (FreeTime t) => t.startsMin >= from,
      orElse: () => free.first,
    );
    return FreePlace(day: day, startsMin: pick.startsMin);
  }

  static int _length(AppointmentEntity a, BookingSettings bs) =>
      (a.startsMin != null && a.endsMin != null)
      ? (a.endsMin! - a.startsMin!) % (24 * 60)
      : bs.defaultMinutes;

  /// Moves [a] to [doctorId] at [place]: a clock-time booking moving to a clock time is rescheduled
  /// (same booking); any other move books the new place first, then cancels the old booking.
  Future<Either<Failure, Unit>> _move(
    ApplyAbsenceParams ps,
    AppointmentEntity a,
    String doctorId,
    BookingSettings bs,
    FreePlace place,
  ) async {
    final bool fixed = a.bookingMode == AppointmentBookingMode.fixedTime && a.startsMin != null;
    if (fixed && !place.isPeriod) {
      return reschedule(
        params: RescheduleParams(
          member: ps.member,
          appointment: a,
          doctorId: doctorId == a.doctorId ? null : doctorId,
          date: place.day,
          startsMin: place.startsMin,
          settings: bs,
        ),
      );
    }
    final String note = ps.reasonText;
    final Either<Failure, Unit> booked;
    if (place.isPeriod) {
      final Either<Failure, BookPeriodOutcome> r = await bookPeriod(
        params: BookPeriodParams(
          member: ps.member,
          contactId: a.contactId,
          doctorId: doctorId,
          branchId: a.branchId,
          date: place.day,
          period: place.period!,
          mode: bs.policy == BookingPolicy.bookingOrder
              ? AppointmentBookingMode.bookingOrder
              : AppointmentBookingMode.period,
          itemId: a.itemId,
          kind: a.kind == AppointmentKind.walkIn ? AppointmentKind.newVisit : a.kind,
          source: a.source,
          notes: note,
          sameDayConfirmed: true,
        ),
      );
      booked = r.fold(
        Left<Failure, Unit>.new,
        (BookPeriodOutcome o) => o.id == null
            ? const Left<Failure, Unit>(NoPlaceFailure())
            : const Right<Failure, Unit>(unit),
      );
    } else {
      final Either<Failure, String> r = await book(
        params: BookParams(
          member: ps.member,
          contactId: a.contactId,
          doctorId: doctorId,
          branchId: a.branchId,
          date: place.day,
          startsMin: place.startsMin,
          minutes: _length(a, bs),
          settings: bs,
          itemId: a.itemId,
          kind: a.kind == AppointmentKind.walkIn ? AppointmentKind.newVisit : a.kind,
          source: a.source,
          notes: note,
          sameDayConfirmed: true,
        ),
      );
      booked = r.map((_) => unit);
    }
    if (booked.isLeft()) {
      return booked;
    }
    return _cancel(ps, a);
  }

  static AppointmentEntity _booked(AppointmentEntity a) => AppointmentEntity(
    id: a.id,
    branchId: a.branchId,
    doctorId: a.doctorId,
    contactId: a.contactId,
    kind: a.kind,
    source: a.source,
    date: a.date,
    status: a.confirmState == ConfirmState.confirmed
        ? AppointmentStatus.confirmed
        : AppointmentStatus.booked,
    itemId: a.itemId,
    startsMin: a.startsMin,
    endsMin: a.endsMin,
    confirmState: a.confirmState,
    notes: a.notes,
    patientName: a.patientName,
    patientPhone: a.patientPhone,
    doctorName: a.doctorName,
    serviceName: a.serviceName,
    bookingMode: a.bookingMode,
    periodId: a.periodId,
    bookingNo: a.bookingNo,
  );
}

/// What a waiting patient already paid for this visit.
class PaidForUsecase extends MainUsecase<PaidVisit, String> {
  const PaidForUsecase({required this.repo});

  final DoctorDayRepo repo;

  @override
  Future<Either<Failure, PaidVisit>> call({required String params}) => repo.paidFor(params);
}

class SettleMoneyParams {
  const SettleMoneyParams({
    required this.member,
    required this.paid,
    required this.choice,
    required this.reasonText,
    required this.ids,
    this.differenceMinor = 0,
    this.approvals = const <String, String>{},
  });

  final CurrentMember? member;
  final PaidVisit paid;
  final MoneyChoice choice;

  /// Written on the refund and the void ("Doctor absent – emergency").
  final String reasonText;

  /// The price difference with the new doctor, for [MoneyChoice.collectDifference] and
  /// [MoneyChoice.refundDifference].
  final int differenceMinor;

  /// A manager's approved requests, by the payment, bill or row they cover ([MoneyApprovals.asks]):
  /// each refund, void and deposit cites its own, standing in for the member's permission.
  final Map<String, String> approvals;

  /// The ids of the rows this step writes: the same step run again writes nothing twice.
  final MoneyRowIds ids;
}

/// The money of a waiting patient who paid on arrival and was sent home or moved to a doctor with
/// another price (specs/011), with the clinic's money use cases so every row keeps its receipt,
/// audit row and rules: each payment is given back (or kept as the patient's credit), then the
/// visit's bill is voided. Moved patients keep their money as credit for the new doctor's bill, and
/// the difference is taken now (a deposit) or given back now (from that credit). Every row takes
/// its id from [SettleMoneyParams.ids] and a row already written is skipped, so running it again
/// (another PC, a retry after a failure half-way) never moves the money twice.
class SettleMoneyUsecase extends MainUsecase<Unit, SettleMoneyParams> {
  const SettleMoneyUsecase({
    required this.tasks,
    required this.refund,
    required this.voidInvoice,
    required this.deposit,
  });

  final MoneyTasksRepo tasks;
  final RefundUsecase refund;
  final VoidInvoiceUsecase voidInvoice;
  final TakeDepositUsecase deposit;

  @override
  Future<Either<Failure, Unit>> call({required SettleMoneyParams params}) async {
    final PaidVisit paid = params.paid;
    final MoneyRowIds ids = params.ids;
    final bool toCredit = params.choice != MoneyChoice.refund;
    final Either<Failure, Set<String>> known = await tasks.existing(<String>[
      for (final PaidPayment p in paid.payments) ids.refundOf(p.id),
      for (final String id in paid.invoiceIds) ids.voidOf(id),
      ids.deposit,
    ]);
    if (known.isLeft()) {
      return known.map((_) => unit);
    }
    final Set<String> done = known.getOrElse(() => <String>{});
    for (final PaidPayment p in paid.payments) {
      if (p.netMinor <= 0 || done.contains(ids.refundOf(p.id))) {
        continue;
      }
      final Either<Failure, String> r = await refund(
        params: (
          member: params.member,
          params: RefundParams(
            id: ids.refundOf(p.id),
            paymentId: p.id,
            amountMinor: p.netMinor,
            reasonCode: kDoctorAbsentReason,
            reasonText: params.reasonText,
            toCredit: toCredit,
            methodId: p.methodId,
            approvalId: params.approvals[p.id],
            creditId: toCredit ? ids.creditOf(p.id) : null,
          ),
        ),
      );
      if (r.isLeft()) {
        return r.map((_) => unit);
      }
    }
    for (final String id in paid.invoiceIds) {
      if (done.contains(ids.voidOf(id))) {
        continue;
      }
      final Either<Failure, Unit> v = await voidInvoice(
        params: (
          member: params.member,
          params: VoidInvoiceParams(
            id: ids.voidOf(id),
            invoiceId: id,
            reasonCode: kDoctorAbsentReason,
            reasonText: params.reasonText,
            approvalId: params.approvals[id],
          ),
        ),
      );
      if (v.isLeft()) {
        return v;
      }
    }
    final int diff = params.differenceMinor;
    if (diff <= 0) {
      return const Right<Failure, Unit>(unit);
    }
    switch (params.choice) {
      case MoneyChoice.collectDifference:
        if (done.contains(ids.deposit)) {
          return const Right<Failure, Unit>(unit);
        }
        final String? contactId = paid.contactId;
        final String? method = paid.payments.isEmpty ? null : paid.payments.first.methodId;
        if (contactId == null || method == null) {
          return const Left<Failure, Unit>(NotFoundFailure());
        }
        final Either<Failure, String> d = await deposit(
          params: (
            member: params.member,
            params: DepositParams(
              id: ids.deposit,
              contactId: contactId,
              amountMinor: diff,
              methodId: method,
              approvalId: params.approvals[ids.deposit],
            ),
          ),
        );
        return d.map((_) => unit);
      case MoneyChoice.refundDifference:
        return _giveDifferenceBack(params, diff);
      case MoneyChoice.refund:
      case MoneyChoice.keepCredit:
        return const Right<Failure, Unit>(unit);
    }
  }

  /// Gives [diff] back from the credit rows this step wrote, less what an earlier run gave back.
  Future<Either<Failure, Unit>> _giveDifferenceBack(SettleMoneyParams params, int diff) async {
    final MoneyRowIds ids = params.ids;
    final List<String> creditIds = <String>[
      for (final PaidPayment p in params.paid.payments) ids.creditOf(p.id),
    ];
    final Either<Failure, List<PaidPayment>> credits = await tasks.payments(creditIds);
    final Either<Failure, List<PaidPayment>> given = await tasks.payments(<String>[
      for (final String c in creditIds) ids.differenceOf(c),
    ]);
    if (credits.isLeft() || given.isLeft()) {
      return const Left<Failure, Unit>(NotFoundFailure());
    }
    final List<PaidPayment> before = given.getOrElse(() => const <PaidPayment>[]);
    final Set<String> givenIds = <String>{for (final PaidPayment g in before) g.id};
    int left = diff - before.fold<int>(0, (int a, PaidPayment g) => a + g.amountMinor);
    // In the order of the payments, as the approvals were asked.
    final Map<String, PaidPayment> byId = <String, PaidPayment>{
      for (final PaidPayment c in credits.getOrElse(() => const <PaidPayment>[])) c.id: c,
    };
    for (final String id in creditIds) {
      final PaidPayment? c = byId[id];
      if (c == null || left <= 0 || givenIds.contains(ids.differenceOf(id))) {
        continue;
      }
      final int take = left < c.netMinor ? left : c.netMinor;
      if (take <= 0) {
        continue;
      }
      final Either<Failure, String> r = await refund(
        params: (
          member: params.member,
          params: RefundParams(
            id: ids.differenceOf(id),
            paymentId: c.id,
            amountMinor: take,
            reasonCode: kDoctorAbsentReason,
            reasonText: params.reasonText,
            methodId: c.methodId,
            approvalId: params.approvals[c.id],
          ),
        ),
      );
      if (r.isLeft()) {
        return r.map((_) => unit);
      }
      left -= take;
    }
    return const Right<Failure, Unit>(unit);
  }
}
