import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_repo.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/repo/booking_repo.dart';
import 'package:synapse/features/booking/domain/rules/booking_rules.dart';
import 'package:synapse/features/booking/domain/rules/doctor_choice.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/domain/rules/period_capacity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

export 'package:synapse/features/booking/domain/rules/doctor_choice.dart' show DayChoice;

bool _canBook(CurrentMember? m) => m != null && m.can(Permission.appointmentsManage);

/// The booking policy in force for a doctor at a branch (doctor > department > branch > institution).
class WatchResolvedPolicyUsecase
    extends StreamUsecase<BookingSettings, ({String doctorId, String? branchId})> {
  const WatchResolvedPolicyUsecase({required this.policies});

  final PolicyRepository policies;

  @override
  Stream<Either<Failure, BookingSettings>> call({
    required ({String doctorId, String? branchId}) params,
  }) {
    return policies
        .watchFor(branchId: params.branchId, doctorId: params.doctorId)
        .map<Either<Failure, BookingSettings>>(Right<Failure, BookingSettings>.new);
  }
}

/// The doctor's periods of a day with their bookings (the load, "18/25").
class WatchDoctorPeriodsUsecase
    extends StreamUsecase<List<PeriodDay>, ({String doctorId, String branchId, DateTime date})> {
  const WatchDoctorPeriodsUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Stream<Either<Failure, List<PeriodDay>>> call({
    required ({String doctorId, String branchId, DateTime date}) params,
  }) => repo.watchDoctorPeriods(params.doctorId, params.branchId, params.date);
}

/// The doctor's booking settings in force: the doctor's row over the clinic defaults.
class WatchBookingSettingsUsecase extends StreamUsecase<BookingSettings, String> {
  const WatchBookingSettingsUsecase({required this.repo, required this.rules});

  final BookingRepo repo;
  final ClinicRulesRepo rules;

  @override
  Stream<Either<Failure, BookingSettings>> call({required String params}) {
    return switchLatest(rules.watchClinicRules(), (Either<Failure, ClinicRules> r) {
      return r.fold(
        (Failure f) =>
            Stream<Either<Failure, BookingSettings>>.value(Left<Failure, BookingSettings>(f)),
        (ClinicRules c) => repo
            .watchDoctorSettings(params, c.booking)
            .map(
              (Either<Failure, BookingSettings?> s) =>
                  s.map((BookingSettings? v) => v ?? c.booking),
            ),
      );
    });
  }
}

class FreeTimesParams {
  const FreeTimesParams({
    required this.doctorId,
    required this.branchId,
    required this.day,
    required this.minutes,
    this.notBeforeMin,
    this.step,
  });

  final String doctorId;
  final String branchId;
  final DateTime day;

  /// The service length; 0 uses the doctor's default.
  final int minutes;
  final int? notBeforeMin;

  /// The doctor's slot grid at this branch; null uses the doctor's resolved `slot_minutes`.
  final int? step;
}

/// The doctor's free times on a day, live: re-runs when bookings, hours or settings change.
class WatchFreeTimesUsecase extends StreamUsecase<List<FreeTime>, FreeTimesParams> {
  const WatchFreeTimesUsecase({required this.repo, required this.settings});

  final BookingRepo repo;
  final WatchBookingSettingsUsecase settings;

  @override
  Stream<Either<Failure, List<FreeTime>>> call({required FreeTimesParams params}) {
    return combineLatest3(
      repo.watchDoctorHours(params.doctorId),
      repo.watchDoctorDay(params.doctorId, params.day),
      settings(params: params.doctorId),
      (
        Either<Failure, DoctorHours> h,
        Either<Failure, List<AppointmentEntity>> d,
        Either<Failure, BookingSettings> s,
      ) => h.flatMap(
        (DoctorHours hours) => d.flatMap(
          (List<AppointmentEntity> day) => s.map(
            (BookingSettings bs) => FreeTimes.of(
              // The day's override (specs/011) closes, caps or shortens what is offered.
              periods: hours.openOn(
                params.day,
                branchId: params.branchId,
                liveCount: day.where((AppointmentEntity a) => a.takesPlace).length,
              ),
              booked: day,
              minutes: params.minutes > 0 ? params.minutes : bs.defaultMinutes,
              settings: bs,
              notBeforeMin: params.notBeforeMin,
              step: params.step,
            ),
          ),
        ),
      ),
    );
  }
}

class WatchDoctorHoursUsecase extends StreamUsecase<DoctorHours, String> {
  const WatchDoctorHoursUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Stream<Either<Failure, DoctorHours>> call({required String params}) =>
      repo.watchDoctorHours(params);
}

/// New visit or follow-up for a booking, with the reason (specs/visit-flow §3).
class AdviseVisitKindUsecase
    extends MainUsecase<VisitAdvice, ({String contactId, String doctorId, DateTime day})> {
  const AdviseVisitKindUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Future<Either<Failure, VisitAdvice>> call({
    required ({String contactId, String doctorId, DateTime day}) params,
  }) => repo.advise(params.contactId, params.doctorId, params.day);
}

/// The doctor's follow-up rule and specialty for checkout, and whether this visit is a follow-up.
class LoadCheckoutFollowUpUsecase
    extends MainUsecase<CheckoutFollowUp, ({String doctorId, String? appointmentId})> {
  const LoadCheckoutFollowUpUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Future<Either<Failure, CheckoutFollowUp>> call({
    required ({String doctorId, String? appointmentId}) params,
  }) => repo.checkoutFollowUp(params.doctorId, params.appointmentId);
}

/// Books a fixed time. Refuses taken times, times outside the hours and full periods; asks once
/// when the patient is already booked with the doctor that day.
class BookAppointmentUsecase extends MainUsecase<String, BookParams> {
  const BookAppointmentUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Future<Either<Failure, String>> call({required BookParams params}) async {
    if (!_canBook(params.member)) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    if (params.settings.policy == BookingPolicy.walkIn) {
      return const Left<Failure, String>(WalkInOnlyFailure());
    }
    if (params.minutes <= 0 || params.startsMin % 5 != 0) {
      return const Left<Failure, String>(OutsideHoursFailure());
    }
    return repo.book(params);
  }
}

/// Books a patient into a period, or into the doctor's booking order (slice 010).
/// Freezes the policy on the booking; a full period returns the decision instead of booking.
class BookPeriodUsecase extends MainUsecase<BookPeriodOutcome, BookPeriodParams> {
  const BookPeriodUsecase({required this.repo, required this.policies});

  final BookingRepo repo;
  final PolicyRepository policies;

  @override
  Future<Either<Failure, BookPeriodOutcome>> call({required BookPeriodParams params}) async {
    final CurrentMember? m = params.member;
    if (!_canBook(m)) {
      return const Left<Failure, BookPeriodOutcome>(NotAllowedFailure());
    }
    if (params.mode != AppointmentBookingMode.period &&
        params.mode != AppointmentBookingMode.bookingOrder) {
      return const Left<Failure, BookPeriodOutcome>(
        ValidationFailure(field: 'mode', messageKey: 'errors.required'),
      );
    }
    final BookingSettings s = await policies
        .watchFor(branchId: params.branchId, doctorId: params.doctorId)
        .first;
    if (s.policy == BookingPolicy.walkIn) {
      return const Left<Failure, BookPeriodOutcome>(WalkInOnlyFailure());
    }
    final Either<Failure, List<AppointmentEntity>> existing = await repo
        .watchPeriodAppts(params.doctorId, params.branchId, params.date, params.period.id)
        .first;
    return existing.fold(Left<Failure, BookPeriodOutcome>.new, (
      List<AppointmentEntity> list,
    ) async {
      final PeriodLoad l = load(
        list.map((AppointmentEntity a) => a.toLite()),
        params.period.id,
        s.periodMax,
      );
      final BookDecision d = decide(l, s, hasOverbook: m!.can(Permission.appointmentsOverbook));
      final bool extra = d != BookDecision.ok;
      if (extra &&
          (!params.overbook ||
              d == BookDecision.overMaxReached ||
              d == BookDecision.fullOverbookOff)) {
        return Right<Failure, BookPeriodOutcome>(BookPeriodOutcome(decision: d));
      }
      if (extra && d == BookDecision.fullNeedsApproval && params.extraApprovalId == null) {
        return Right<Failure, BookPeriodOutcome>(BookPeriodOutcome(decision: d));
      }
      final Either<Failure, String> r = await repo.book(
        BookParams(
          member: m,
          contactId: params.contactId,
          doctorId: params.doctorId,
          branchId: params.branchId,
          date: params.date,
          startsMin: params.period.startsMin,
          minutes: s.slotMinutes,
          settings: s,
          itemId: params.itemId,
          kind: params.kind,
          source: params.source,
          notes: params.notes,
          kindSuggested: params.kindSuggested,
          followUpOf: params.followUpOf,
          sameDayConfirmed: params.sameDayConfirmed,
          bookingMode: params.mode,
          periodId: params.period.id,
          policySnapshot: <String, Object?>{
            'policy': s.policy.wire,
            'slot_minutes': s.slotMinutes,
            'period_max': s.periodMax,
            'late_after_min': s.lateAfterMin,
            'queue_rule': s.queueRule.value,
          },
          isExtra: extra,
          extraReasonCode: params.extraReasonCode,
          extraReasonText: params.extraReasonText,
          extraApprovalId: params.extraApprovalId,
          id: params.appointmentId,
        ),
      );
      return r.map((String id) => BookPeriodOutcome(decision: d, id: id));
    });
  }
}

class RescheduleAppointmentUsecase extends MainUsecase<Unit, RescheduleParams> {
  const RescheduleAppointmentUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required RescheduleParams params}) async {
    if (!_canBook(params.member)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.reschedule(params);
  }
}

/// Confirm or Decline on a website request that holds a place (specs/024 FR-034a, `appointments.manage`).
class AnswerRequestUsecase extends MainUsecase<Unit, AnswerRequestParams> {
  const AnswerRequestUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required AnswerRequestParams params}) async {
    if (!_canBook(params.member)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if (params.appointment.status != AppointmentStatus.requested) {
      return const Left<Failure, Unit>(
        Failure(errorMessage: 'not_held', messageKey: BookingStrings.requestNotHeld),
      );
    }
    if (!params.confirm && (params.reason ?? '').trim().length < 3) {
      return const Left<Failure, Unit>(ReasonRequiredFailure());
    }
    return repo.answerRequest(params);
  }
}

class CancelAppointmentUsecase extends MainUsecase<Unit, CancelParams> {
  const CancelAppointmentUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required CancelParams params}) async {
    if (!_canBook(params.member)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if ((params.reasonCode ?? '').isEmpty) {
      return const Left<Failure, Unit>(ReasonRequiredFailure());
    }
    return repo.cancel(params);
  }
}

class MarkNoShowUsecase
    extends MainUsecase<Unit, ({CurrentMember? member, List<AppointmentEntity> appointments})> {
  const MarkNoShowUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Future<Either<Failure, Unit>> call({
    required ({CurrentMember? member, List<AppointmentEntity> appointments}) params,
  }) async {
    if (!_canBook(params.member)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    return repo.markNoShow(params.appointments);
  }
}

class RecordConfirmCallUsecase extends MainUsecase<Unit, ConfirmCallParams> {
  const RecordConfirmCallUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required ConfirmCallParams params}) async {
    if (!_canBook(params.member)) {
      return const Left<Failure, Unit>(NotAllowedFailure());
    }
    if (params.outcome == ConfirmOutcome.cancelled && (params.reasonCode ?? '').isEmpty) {
      return const Left<Failure, Unit>(ReasonRequiredFailure());
    }
    return repo.recordConfirmCall(params);
  }
}

/// A branch's day with the ids of appointments in a time clash.
class DayCalendar {
  const DayCalendar({required this.appointments, required this.clashIds});

  final List<AppointmentEntity> appointments;
  final Set<String> clashIds;
}

class WatchDayCalendarUsecase
    extends StreamUsecase<DayCalendar, ({String branchId, DateTime day})> {
  const WatchDayCalendarUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Stream<Either<Failure, DayCalendar>> call({required ({String branchId, DateTime day}) params}) =>
      repo
          .watchDay(params.branchId, params.day)
          .map(
            (Either<Failure, List<AppointmentEntity>> r) => r.map(
              (List<AppointmentEntity> l) =>
                  DayCalendar(appointments: l, clashIds: ClashFinder.ids(l)),
            ),
          );
}

/// One doctor's bookings on one day, live ("what does Dr X have today?" in the Book sheet).
class WatchDoctorDayUsecase
    extends StreamUsecase<List<AppointmentEntity>, ({String doctorId, DateTime day})> {
  const WatchDoctorDayUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> call({
    required ({String doctorId, DateTime day}) params,
  }) => repo.watchDoctorDay(params.doctorId, params.day);
}

class WatchDoctorWeekUsecase
    extends StreamUsecase<List<AppointmentEntity>, ({String doctorId, DateTime weekStart})> {
  const WatchDoctorWeekUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> call({
    required ({String doctorId, DateTime weekStart}) params,
  }) {
    final DateTime s = params.weekStart;
    return repo.watchDoctorRange(params.doctorId, s, DateTime(s.year, s.month, s.day + 6));
  }
}

/// "Confirm tomorrow": the next working day's live bookings, uncalled first.
class ConfirmList {
  const ConfirmList({required this.day, required this.appointments});

  final DateTime? day;
  final List<AppointmentEntity> appointments;
}

class WatchConfirmListUsecase
    extends StreamUsecase<ConfirmList, ({String branchId, DateTime today})> {
  const WatchConfirmListUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Stream<Either<Failure, ConfirmList>> call({required ({String branchId, DateTime today}) params}) {
    return repo
        .watchBranchAhead(params.branchId, params.today)
        .map(
          (Either<Failure, List<AppointmentEntity>> r) => r.map((List<AppointmentEntity> all) {
            final List<AppointmentEntity> live = all
                .where(
                  (AppointmentEntity a) =>
                      a.status == AppointmentStatus.booked ||
                      a.status == AppointmentStatus.confirmed,
                )
                .toList();
            final DateTime? day = NextWorkingDay.of(
              today: params.today,
              bookedDays: <DateTime>{
                for (final AppointmentEntity a in live) DateTime.parse(a.date),
              },
            );
            if (day == null) {
              return const ConfirmList(day: null, appointments: <AppointmentEntity>[]);
            }
            final List<AppointmentEntity> list =
                live.where((AppointmentEntity a) => DateTime.parse(a.date) == day).toList()
                  ..sort((AppointmentEntity a, AppointmentEntity b) {
                    final int called = (a.confirmState == ConfirmState.none ? 0 : 1).compareTo(
                      b.confirmState == ConfirmState.none ? 0 : 1,
                    );
                    return called != 0 ? called : (a.startsMin ?? 0).compareTo(b.startsMin ?? 0);
                  });
            return ConfirmList(day: day, appointments: list);
          }),
        );
  }
}

class WatchPatientAppointmentsUsecase extends StreamUsecase<List<AppointmentEntity>, String> {
  const WatchPatientAppointmentsUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> call({required String params}) =>
      repo.watchPatientAppointments(params);
}

/// Time clashes in a branch from [today] on, two weeks ahead (research R9).
class WatchClashesUsecase extends StreamUsecase<List<Clash>, ({String branchId, DateTime today})> {
  const WatchClashesUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Stream<Either<Failure, List<Clash>>> call({required ({String branchId, DateTime today}) params}) {
    final DateTime t = params.today;
    return repo
        .watchBranchAhead(params.branchId, DateTime(t.year, t.month, t.day - 1))
        .map(
          (Either<Failure, List<AppointmentEntity>> r) => r.map((List<AppointmentEntity> all) {
            final Map<String, List<AppointmentEntity>> byDay = <String, List<AppointmentEntity>>{};
            for (final AppointmentEntity a in all) {
              byDay.putIfAbsent(a.date, () => <AppointmentEntity>[]).add(a);
            }
            return <Clash>[
              for (final List<AppointmentEntity> d in byDay.values) ...ClashFinder.of(d),
            ];
          }),
        );
  }
}

class DayChoicesParams {
  const DayChoicesParams({
    required this.doctorId,
    required this.branchId,
    required this.from,
    required this.minutes,
    required this.nowMin,
    this.days = 14,
    this.step,
  });

  /// The doctor's slot grid at this branch; null uses the doctor's resolved `slot_minutes`.
  final int? step;

  final String doctorId;
  final String branchId;

  /// The first day (the clinic's today).
  final DateTime from;
  final int minutes;

  /// The clinic minute now: today's past times are not counted.
  final int nowMin;
  final int days;
}

/// The doctor's next days with their free-time counts, live (the Book sheet's day picker).
class WatchDayChoicesUsecase extends StreamUsecase<List<DayChoice>, DayChoicesParams> {
  const WatchDayChoicesUsecase({required this.repo, required this.settings});

  final BookingRepo repo;
  final WatchBookingSettingsUsecase settings;

  @override
  Stream<Either<Failure, List<DayChoice>>> call({required DayChoicesParams params}) {
    final DateTime f = params.from;
    final DateTime last = DateTime(f.year, f.month, f.day + params.days - 1);
    return combineLatest3(
      repo.watchDoctorHours(params.doctorId),
      repo.watchDoctorRange(params.doctorId, f, last),
      settings(params: params.doctorId),
      (
        Either<Failure, DoctorHours> h,
        Either<Failure, List<AppointmentEntity>> r,
        Either<Failure, BookingSettings> s,
      ) => h.flatMap(
        (DoctorHours hours) => r.flatMap(
          (List<AppointmentEntity> all) => s.map((BookingSettings bs) {
            final int minutes = params.minutes > 0 ? params.minutes : bs.defaultMinutes;
            return <DayChoice>[
              for (int i = 0; i < params.days; i++)
                () {
                  final DateTime day = DateTime(f.year, f.month, f.day + i);
                  final String key =
                      '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
                  final List<AppointmentEntity> booked = all
                      .where((AppointmentEntity a) => a.date == key)
                      .toList();
                  // The day's override (specs/011): closed, full or shortened days offer less.
                  final List<PeriodEntity> periods = hours.openOn(
                    day,
                    branchId: params.branchId,
                    liveCount: booked.where((AppointmentEntity a) => a.takesPlace).length,
                  );
                  if (bs.policy == BookingPolicy.period ||
                      bs.policy == BookingPolicy.bookingOrder) {
                    final ({int free, bool open, int? firstMin}) places = _placesLeft(
                      periods,
                      booked,
                      bs.periodMax,
                      notBeforeMin: i == 0 ? params.nowMin : null,
                    );
                    return DayChoice(
                      day: day,
                      works: hours.on(day, branchId: params.branchId).isNotEmpty,
                      free: places.free,
                      open: places.open,
                      firstFreeMin: places.firstMin,
                    );
                  }
                  final List<FreeTime> free = periods.isEmpty
                      ? const <FreeTime>[]
                      : FreeTimes.of(
                          periods: periods,
                          booked: booked,
                          minutes: minutes,
                          settings: bs,
                          notBeforeMin: i == 0 ? params.nowMin : null,
                          step: params.step,
                        );
                  return DayChoice(
                    day: day,
                    works: hours.on(day, branchId: params.branchId).isNotEmpty,
                    free: free.length,
                    firstFreeMin: free.isEmpty ? null : free.first.startsMin,
                  );
                }(),
            ];
          }),
        ),
      ),
    );
  }
}

/// Places left in a period doctor's day: the periods not over yet, each up to its maximum
/// (walk-ins and cancelled bookings take no place). No maximum means the day is simply open.
({int free, bool open, int? firstMin}) _placesLeft(
  List<PeriodEntity> periods,
  List<AppointmentEntity> booked,
  int? max, {
  int? notBeforeMin,
}) {
  int free = 0;
  bool open = false;
  int? firstMin;
  for (final PeriodEntity p in periods) {
    if (notBeforeMin != null && p.startsMin + p.lengthMin <= notBeforeMin) {
      continue;
    }
    if (max == null) {
      open = true;
      firstMin ??= p.startsMin;
      continue;
    }
    final int taken = booked
        .where((AppointmentEntity a) => a.periodId == p.id && a.takesPlace)
        .length;
    if (taken < max) {
      free += max - taken;
      firstMin ??= p.startsMin;
    }
  }
  return (free: free, open: open, firstMin: firstMin);
}

/// «تسجيل زيارة فاتت» (review B item 5): `visits.record_past` and a written reason. The date check (before
/// today by the trusted clock, at most 30 days back) is in the data layer, where the clock is.
class RecordPastVisitUsecase extends MainUsecase<String, PastVisitParams> {
  const RecordPastVisitUsecase({required this.repo});

  final BookingRepo repo;

  @override
  Future<Either<Failure, String>> call({required PastVisitParams params}) async {
    if (params.member == null || !params.member!.can(Permission.visitsRecordPast)) {
      return const Left<Failure, String>(NotAllowedFailure());
    }
    if (params.reason.trim().length < 3) {
      return const Left<Failure, String>(
        ValidationFailure(field: 'reason', messageKey: BookingStrings.pastReasonNeeded),
      );
    }
    return repo.recordPastVisit(params);
  }
}
