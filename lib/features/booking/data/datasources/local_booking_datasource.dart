import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/staff_tasks_cols.dart';
import 'package:synapse/core/db/lead_growth.dart';
import 'package:synapse/core/db/request_hold.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_sql.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/trusted_clock_service.dart';
import 'package:synapse/features/booking/data/datasources/booking_sql.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/booking_rules.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/doctors/data/models/doctor_day_status_model.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/rules/day_status_rules.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';

/// Appointments on this PC (specs/004 T030). Every write is one transaction with its event and
/// audit rows, so either everything is saved or nothing is.
class LocalBookingDatasource {
  const LocalBookingDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  Stream<List<AppointmentEntity>> _list(String sql, List<Object?> args) => db
      .watch(sql, parameters: args)
      .map((List<DbRow> rows) => rows.map(AppointmentModel.fromRow).toList());

  Stream<List<AppointmentEntity>> watchDay(String branchId, DateTime day) =>
      _list(BookingSql.day, <Object?>[branchId, AppointmentModel.day(day)]);

  Stream<List<AppointmentEntity>> watchDoctorDay(String doctorId, DateTime day) =>
      _list(BookingSql.doctorDay, <Object?>[doctorId, AppointmentModel.day(day)]);

  /// The bookings of one period (numbered, in booking order).
  Stream<List<AppointmentEntity>> watchPeriodAppts(
    String doctorId,
    String branchId,
    DateTime date,
    String periodId,
  ) => _list(BookingSql.periodAppts, <Object?>[
    doctorId,
    branchId,
    AppointmentModel.day(date),
    periodId,
  ]);

  /// The doctor's periods of [date] in a branch (the schedule in force that day) with that day's bookings,
  /// so the book sheet can show each period's load.
  Stream<List<PeriodDay>> watchDoctorPeriods(String doctorId, String branchId, DateTime date) =>
      combineLatest2(
        watchDoctorHours(doctorId),
        _list(BookingSql.doctorBranchDay, <Object?>[
          doctorId,
          branchId,
          AppointmentModel.day(date),
        ]),
        (DoctorHours h, List<AppointmentEntity> appts) => <PeriodDay>[
          // The day's override (closed, a maximum, leaves at, absent: specs/011) hides what is
          // no longer open to new bookings.
          for (final PeriodEntity p in h.openOn(
            date,
            branchId: branchId,
            liveCount: appts.where((AppointmentEntity a) => a.takesPlace).length,
          ))
            PeriodDay(
              period: p,
              appointments: <AppointmentEntity>[
                for (final AppointmentEntity a in appts)
                  if (a.periodId == p.id) a,
              ],
            ),
        ],
      );

  Stream<List<AppointmentEntity>> watchDoctorRange(String doctorId, DateTime from, DateTime to) =>
      _list(BookingSql.doctorRange, <Object?>[
        doctorId,
        AppointmentModel.day(from),
        AppointmentModel.day(to),
      ]);

  Stream<List<AppointmentEntity>> watchPatientAppointments(String contactId) =>
      _list(BookingSql.patient, <Object?>[contactId]);

  /// The branch's appointments after [today], up to two weeks ahead.
  Stream<List<AppointmentEntity>> watchBranchAhead(String branchId, DateTime today) =>
      _list(BookingSql.branchFrom, <Object?>[
        branchId,
        AppointmentModel.day(today),
        AppointmentModel.day(DateTime(today.year, today.month, today.day + 14)),
      ]);

  /// The settings in force for the doctor at this PC's branch: the same resolver every screen uses
  /// (doctor > department > branch > institution > the clinic's old booking mode).
  Stream<BookingSettings?> watchDoctorSettings(String doctorId, BookingSettings fallback) =>
      PolicySql.watchResolved(db, branchId: identity.branchId, doctorId: doctorId);

  Stream<DoctorHours> watchDoctorHours(String doctorId) => combineLatest3(
    db.watch(BookingSql.schedules, parameters: <Object?>[doctorId]),
    db.watch(BookingSql.periods, parameters: <Object?>[doctorId]),
    db.watch(DoctorDayStatusModel.ofDoctorFrom, parameters: <Object?>[doctorId, _yesterday]),
    (List<DbRow> s, List<DbRow> p, List<DbRow> d) => DoctorHours(
      schedules: s.map(ScheduleModel.fromRow).toList(),
      periods: p.map(PeriodModel.fromRow).toList(),
      dayStatuses: d.map(DoctorDayStatusModel.fromRow).toList(),
    ),
  );

  /// The day before the clinic's today: overrides older than that no longer matter.
  String get _yesterday {
    final DateTime t = ClinicTime.at(clock.now(), ClinicTime.clinicZone).date;
    return ScheduleModel.formatDate(DateTime(t.year, t.month, t.day - 1));
  }

  /// Suggests new visit or follow-up for [contactId] with [doctorId] on [day] (specs/visit-flow §3).
  Future<VisitAdvice> advise(String contactId, String doctorId, DateTime day) async {
    final FollowUpPolicy policy = await followUpPolicy(doctorId);
    final LastVisit? last = await _lastVisit(contactId, doctorId);
    return VisitKindAdvisor.advise(policy: policy, last: last, day: day);
  }

  /// The follow-up rule, specialty and visit kind that checkout needs (specs/visit-flow Phase 3), and what
  /// this visit costs when it is a follow-up: the doctor's grant, else the rule; a free one becomes the
  /// reduced fee once the free follow-ups of that visit are used up.
  Future<CheckoutFollowUp> checkoutFollowUp(String doctorId, String? appointmentId) async {
    final FollowUpPolicy policy = await followUpPolicy(doctorId);
    final DbRow? d = await db.getOptional(
      'SELECT department_id FROM ${Tables.doctors} WHERE id = ?',
      <Object?>[doctorId],
    );
    final DbRow? a = appointmentId == null
        ? null
        : await db.getOptional(
            'SELECT kind, follow_up_of, contact_id, date FROM ${Tables.appointments} WHERE id = ?',
            <Object?>[appointmentId],
          );
    final bool followUp =
        a != null && (a['kind'] == AppointmentKind.followUp.value || a['follow_up_of'] != null);
    FollowUpFee? fee;
    if (followUp) {
      final String? of = a['follow_up_of'] as String?;
      final DbRow? grant = of == null
          ? null
          : await db.getOptional(BookingSql.grantOf, <Object?>[of]);
      fee = FollowUpFee.fromValue(grant?['fee']) ?? policy.fee;
      final int? maxFree = policy.maxFree;
      if (fee == FollowUpFee.free && maxFree != null) {
        final DateTime? at = DateTime.tryParse((grant?['at'] as String?) ?? '')?.toLocal();
        final String since = at == null
            ? '0000-00-00'
            : AppointmentModel.day(DateTime(at.year, at.month, at.day));
        final DbRow? used = await db.getOptional(BookingSql.followUpsBefore, <Object?>[
          a['contact_id'],
          doctorId,
          since,
          a['date'],
          appointmentId,
        ]);
        if (((used?['n'] as num?)?.toInt() ?? 0) >= maxFree) {
          fee = FollowUpFee.paid;
        }
      }
    }
    return CheckoutFollowUp(
      policy: policy,
      departmentId: d?['department_id'] as String?,
      isFollowUpVisit: followUp,
      visitFee: fee,
    );
  }

  /// The follow-up policy in force for [doctorId]: the doctor's own, else the specialty's, else the clinic's
  /// (the first level that sets one wins).
  Future<FollowUpPolicy> followUpPolicy(String doctorId) async {
    final DbRow? r = await db.getOptional(BookingSql.followUpLevels, <Object?>[doctorId]);
    Map<String, dynamic>? json(Object? raw) {
      try {
        final Object? v = jsonDecode((raw as String?) ?? 'null');
        return v is Map<String, dynamic> ? v : null;
      } on Object {
        return null;
      }
    }

    final Map<String, dynamic>? booking = json(r?['clinic'])?['booking'] as Map<String, dynamic>?;
    final int? clinicDays = (booking?['follow_up_days'] as num?)?.toInt();
    final FollowUpPolicy clinic =
        FollowUpPolicy.fromMap(
          booking?['follow_up'] as Map<String, dynamic>?,
          fallbackDays: clinicDays,
        ) ??
        FollowUpPolicy(days: clinicDays ?? 14);
    return FollowUpPolicy.resolve(
      doctor: FollowUpPolicy.fromMap(json(r?['doctor']), fallbackDays: clinic.days),
      specialty: FollowUpPolicy.fromMap(json(r?['specialty']), fallbackDays: clinic.days),
      clinic: clinic,
    );
  }

  Future<LastVisit?> _lastVisit(String contactId, String doctorId) async {
    final DbRow? v = await db.getOptional(BookingSql.lastVisit, <Object?>[contactId, doctorId]);
    final DbRow? a = await db.getOptional(BookingSql.lastDone, <Object?>[contactId, doctorId]);
    final DateTime? visitAt = DateTime.tryParse((v?['at'] as String?) ?? '')?.toLocal();
    final DateTime? doneDay = ScheduleModel.parseDate(a?['d'] as String?);
    final DateTime? visitDay = visitAt == null
        ? null
        : DateTime(visitAt.year, visitAt.month, visitAt.day);
    if (visitDay == null && doneDay == null) {
      return null;
    }
    final bool useVisit = visitDay != null && (doneDay == null || !doneDay.isAfter(visitDay));
    final DateTime base = useVisit ? visitDay : doneDay!;
    final DbRow? used = await db.getOptional(BookingSql.followUpsSince, <Object?>[
      contactId,
      doctorId,
      AppointmentModel.day(base),
    ]);
    return LastVisit(
      date: base,
      visitId: useVisit ? v!['id'] as String? : null,
      grantUntil: useVisit ? ScheduleModel.parseDate(v!['until'] as String?) : null,
      grantFee: useVisit ? FollowUpFee.fromValue(v!['fee']) : null,
      followUpsUsed: (used?['n'] as num?)?.toInt() ?? 0,
    );
  }

  Future<DoctorHours> _hours(DbTransaction tx, String doctorId) async => DoctorHours(
    schedules: (await tx.getAll(BookingSql.schedules, <Object?>[
      doctorId,
    ])).map(ScheduleModel.fromRow).toList(),
    periods: (await tx.getAll(BookingSql.periods, <Object?>[
      doctorId,
    ])).map(PeriodModel.fromRow).toList(),
  );

  /// Refuses a NEW booking when reception closed the doctor's day, its maximum is reached, the
  /// time is after the doctor leaves, or the doctor is not available (specs/011). Throws the
  /// failure; the server trigger `_appointment_doctor_day_guard` checks the same.
  Future<void> _checkDayStatus(DbTransaction tx, BookParams p, {required bool inPeriod}) async {
    final String day = AppointmentModel.day(p.date);
    final DbRow? row = await tx.getOptional(DoctorDayStatusModel.one, <Object?>[
      p.doctorId,
      p.branchId,
      day,
    ]);
    if (row == null) {
      return;
    }
    final DbRow? n = await tx.getOptional(
      'SELECT COUNT(*) AS n FROM ${Tables.appointments} WHERE doctor_id = ? AND branch_id = ? '
      'AND date = ? AND ${ApptStates.takesPlaceBare} AND deleted_at IS NULL',
      <Object?>[p.doctorId, p.branchId, day],
    );
    PeriodEntity? period;
    if (inPeriod && p.periodId != null) {
      for (final PeriodEntity x in (await _hours(tx, p.doctorId)).periods) {
        if (x.id == p.periodId) {
          period = x;
        }
      }
    }
    final DayRefusal? refusal = DayStatusRules.refuseNew(
      DoctorDayStatusModel.fromRow(row),
      liveCount: (n?['n'] as num?)?.toInt() ?? 0,
      startsMin: inPeriod ? null : p.startsMin,
      endsMin: inPeriod ? null : p.startsMin + p.minutes,
      periodStartsMin: period?.startsMin,
      periodEndsMin: period == null ? null : (period.endsNextDay ? 24 * 60 : period.endsMin),
      urgent: p.kind == AppointmentKind.urgent,
    );
    switch (refusal) {
      case null:
        return;
      case DayRefusal.closed:
        throw const DoctorDayClosedFailure();
      case DayRefusal.full:
        throw const DoctorDayFullFailure();
      case DayRefusal.leaves:
        throw const DoctorLeavesEarlyFailure();
      case DayRefusal.startsLate:
        throw const DoctorStartsLateFailure();
      case DayRefusal.away:
        throw await awayFailure(tx, doctorId: p.doctorId, branchId: p.branchId, date: p.date);
    }
  }

  /// "Dr X is away on Tuesday. Next working day: Thursday 21 Nov" (specs/011 US1).
  static Future<DoctorAwayFailure> awayFailure(
    DbTransaction tx, {
    required String doctorId,
    required String branchId,
    required DateTime date,
  }) async {
    final DateTime day = DateTime(date.year, date.month, date.day);
    final DbRow? doc = await tx.getOptional(BookingSql.doctorName, <Object?>[doctorId]);
    final String title = (doc?['title'] as String?) ?? '';
    final String name = (doc?['name'] as String?) ?? '';
    final List<DoctorDayStatus> statuses = (await tx.getAll(
      DoctorDayStatusModel.ofDoctorFrom,
      <Object?>[doctorId, AppointmentModel.day(day)],
    )).map(DoctorDayStatusModel.fromRow).toList();
    final DoctorHours hours = DoctorHours(
      schedules: (await tx.getAll(BookingSql.schedules, <Object?>[
        doctorId,
      ])).map(ScheduleModel.fromRow).toList(),
      periods: (await tx.getAll(BookingSql.periods, <Object?>[
        doctorId,
      ])).map(PeriodModel.fromRow).toList(),
      dayStatuses: statuses,
    );
    return DoctorAwayFailure(
      doctorName: title.isEmpty ? name : '$title $name',
      date: day,
      nextWorkingDate: hours.nextWorkingDay(day, branchId: branchId),
    );
  }

  /// Checks a fixed time against the doctor's hours and day, inside [tx]. Throws the failure.
  Future<void> _checkTime(
    DbTransaction tx, {
    required String doctorId,
    required String branchId,
    required DateTime day,
    required int from,
    required int to,
    required BookingSettings settings,
    String? exceptId,
  }) async {
    final List<PeriodEntity> periods = (await _hours(tx, doctorId)).on(day, branchId: branchId);
    final PeriodEntity? period = FreeTimes.periodFor(periods, from, to);
    if (period == null) {
      if (periods.isEmpty) {
        // Say which: no hours at all yet, or hours on other days but not this one.
        final bool anyHours = (await _hours(
          tx,
          doctorId,
        )).periods.any((PeriodEntity per) => per.branchId == branchId);
        throw anyHours ? const DoctorOffDayFailure() : const DoctorNoHoursFailure();
      }
      throw const OutsideHoursFailure();
    }
    final List<AppointmentEntity> booked = (await tx.getAll(BookingSql.doctorDay, <Object?>[
      doctorId,
      AppointmentModel.day(day),
    ])).map(AppointmentModel.fromRow).toList();
    if (FreeTimes.isTaken(period, booked, from, to, exceptId: exceptId)) {
      throw const TimeTakenFailure();
    }
    final int? max = settings.maxPerPeriod;
    final int count = FreeTimes.countIn(
      period,
      booked.where((AppointmentEntity a) => a.id != exceptId).toList(),
    );
    if (max != null && count >= max && !settings.allowOver) {
      throw const PeriodFullFailure();
    }
  }

  /// The next number of a booking-order period: 1 + the highest used, deleted rows included so a
  /// number is never reused. Null for the other modes, which carry no number.
  Future<int?> _nextBookingNo(DbTransaction tx, BookParams p) async {
    if (p.bookingMode != AppointmentBookingMode.bookingOrder || p.periodId == null) {
      return null;
    }
    final DbRow? row = await tx.getOptional(
      'SELECT MAX(booking_no) AS n FROM ${Tables.appointments} '
      'WHERE COALESCE(covered_for_doctor_id, doctor_id) = ? AND branch_id = ? AND date = ? '
      'AND period_id = ?',
      <Object?>[p.doctorId, p.branchId, AppointmentModel.day(p.date), p.periodId],
    );
    return ((row?['n'] as num?)?.toInt() ?? 0) + 1;
  }

  /// Books a fixed time, or a place in a period (period / booking order); returns the appointment id.
  ///
  /// A period booking has no clock time: it is stored without `starts`/`ends` (the server's
  /// `appointments_times` check requires that) and is not checked against fixed-time clashes; the
  /// period's maximum was already decided by the use case.
  /// «تسجيل زيارة فاتت»: the visit's day must be before today by the TRUSTED clock (never the PC's own
  /// clock: a wrong PC clock refuses), at most 30 days back. The visit is an arrived walk-in of that day
  /// (Record visit then bills it: money keeps today's cash day, constitution III); the reason is its
  /// note, and the owner gets a task. The server adds an audit row from the row's own times.
  Future<String> recordPastVisit(PastVisitParams p) {
    final ClockService c = clock;
    if (c is TrustedClockService && c.check.isWrong) {
      throw const ClockWrongFailure();
    }
    return db.writeTransaction((DbTransaction tx) async {
      final ClinicNow now = ClinicTime.at(c.now(), ClinicTime.clinicZone);
      final String? refusal = PastVisitRules.refusal(p.date, now.date);
      if (refusal != null) {
        throw ValidationFailure(
          field: 'date',
          messageKey: refusal == 'not_past'
              ? BookingStrings.pastNotPast
              : BookingStrings.pastTooOld,
        );
      }
      final String id = await tx.insert(Tables.appointments, <String, Object?>{
        AppointmentsCols.branchId: p.branchId,
        AppointmentsCols.doctorId: p.doctorId,
        AppointmentsCols.contactId: p.contactId,
        AppointmentsCols.kind: AppointmentKind.walkIn.value,
        AppointmentsCols.bookingMode: AppointmentBookingMode.walkIn.value,
        AppointmentsCols.source: AppointmentSource.desk.value,
        AppointmentsCols.date: AppointmentModel.day(p.date),
        AppointmentsCols.status: AppointmentStatus.arrived.value,
        AppointmentsCols.confirmState: ConfirmState.none.value,
        AppointmentsCols.notes: p.reason.trim(),
      });
      // The owner is told, whoever records it (a synced task for the owner role, works offline).
      final DbRow? owner = await tx.getOptional(
        "SELECT id FROM ${Tables.roles} WHERE key = 'owner' AND deleted_at IS NULL LIMIT 1",
      );
      if (owner != null && p.ownerTaskTitle.isNotEmpty) {
        await tx.insert(Tables.staffTasks, <String, Object?>{
          TaskCols.branchId: p.branchId,
          TaskCols.title: p.ownerTaskTitle.length > 120
              ? p.ownerTaskTitle.substring(0, 120)
              : p.ownerTaskTitle,
          TaskCols.note: p.ownerTaskNote.length > 500
              ? p.ownerTaskNote.substring(0, 500)
              : p.ownerTaskNote,
          TaskCols.assignTo: 'role',
          TaskCols.assigneeRoleId: owner['id'],
          StaffTasksCols.dueDate: AppointmentModel.day(now.date),
          TaskCols.urgent: 1,
          StaffTasksCols.status: 'open',
        });
      }
      return id;
    });
  }

  Future<String> book(BookParams p) => db.writeTransaction((DbTransaction tx) => bookIn(tx, p));

  /// [book] inside [tx], so another feature can book as one step of its own change.
  Future<String> bookIn(DbTransaction tx, BookParams p) async {
    {
      final bool inPeriod =
          p.bookingMode == AppointmentBookingMode.period ||
          p.bookingMode == AppointmentBookingMode.bookingOrder;
      final int from = p.startsMin;
      final int to = p.startsMin + p.minutes;
      await _checkDayStatus(tx, p, inPeriod: inPeriod);
      if (!inPeriod) {
        await _checkTime(
          tx,
          doctorId: p.doctorId,
          branchId: p.branchId,
          day: p.date,
          from: from,
          to: to,
          settings: p.settings,
        );
      }
      if (!p.sameDayConfirmed) {
        final DbRow? same = await tx.getOptional(
          // Root-aware: a merged twin's booking today counts (review A item 15).
          'SELECT id FROM ${Tables.appointments} WHERE contact_id IN (${ContactRoot.ids}) '
          'AND doctor_id = ? AND date = ? '
          "AND status NOT IN ('cancelled', 'no_show') AND deleted_at IS NULL LIMIT 1",
          <Object?>[p.contactId, p.doctorId, AppointmentModel.day(p.date)],
        );
        if (same != null) {
          throw const SameDayBookingWarning();
        }
      }
      final int? bookingNo = p.bookingNo ?? await _nextBookingNo(tx, p);
      String? approvedBy = p.extraApprovedBy;
      if (approvedBy == null && p.extraApprovalId != null) {
        final DbRow? ap = await tx.getOptional(
          'SELECT decided_by FROM ${Tables.approvals} WHERE id = ?',
          <Object?>[p.extraApprovalId],
        );
        approvedBy = ap?['decided_by'] as String?;
      }
      final String id = await tx.insert(Tables.appointments, <String, Object?>{
        if (p.id != null) CommonCols.id: p.id,
        AppointmentsCols.branchId: p.branchId,
        AppointmentsCols.doctorId: p.doctorId,
        AppointmentsCols.contactId: p.contactId,
        AppointmentsCols.itemId: p.itemId,
        AppointmentsCols.kind: p.kind.value,
        AppointmentsCols.source: p.source.value,
        AppointmentsCols.date: AppointmentModel.day(p.date),
        AppointmentsCols.starts: inPeriod ? null : PeriodModel.formatClock(from),
        AppointmentsCols.ends: inPeriod ? null : PeriodModel.formatClock(to),
        AppointmentsCols.status: AppointmentStatus.booked.value,
        AppointmentsCols.confirmState: ConfirmState.none.value,
        AppointmentsCols.notes: (p.notes ?? '').trim().isEmpty ? null : p.notes!.trim(),
        AppointmentsCols.followUpOf: p.kind == AppointmentKind.followUp ? p.followUpOf : null,
        AppointmentsCols.kindSuggested: p.kindSuggested?.value,
        AppointmentsCols.bookingMode: p.bookingMode.value,
        AppointmentsCols.periodId: p.periodId,
        AppointmentsCols.bookingNo: bookingNo,
        AppointmentsCols.policySnapshot: p.policySnapshot == null
            ? null
            : jsonEncode(p.policySnapshot),
        AppointmentsCols.isExtra: p.isExtra ? 1 : 0,
        AppointmentsCols.extraReasonCode: p.extraReasonCode,
        AppointmentsCols.extraReasonText: p.extraReasonText,
        AppointmentsCols.extraBy: p.isExtra ? identity.memberId : null,
        AppointmentsCols.extraApprovedBy: approvedBy,
        AppointmentsCols.extraApprovalId: p.extraApprovalId,
      });
      // Reception chose another type than the one suggested: kept for the owner, no reason asked.
      if (p.kindSuggested != null && p.kindSuggested != p.kind) {
        await _audit(tx, 'visit_kind_overridden', id, <String, Object?>{
          'suggested': p.kindSuggested!.value,
          'chosen': p.kind.value,
        }, null);
      }
      await tx.insertEvent(
        contactId: p.contactId,
        typeKey: 'appointment_booked',
        data: <String, Object?>{'appointment_id': id, 'doctor_id': p.doctorId},
      );
      await LeadGrowth.booked(tx, p.contactId, clock.now());
      return id;
    }
  }

  /// Moves an appointment to another day, time or doctor (same length).
  Future<void> reschedule(RescheduleParams p) =>
      db.writeTransaction((DbTransaction tx) => rescheduleIn(tx, p));

  /// [reschedule] inside [tx].
  Future<void> rescheduleIn(DbTransaction tx, RescheduleParams p) async {
    {
      final AppointmentEntity a = p.appointment;
      final Failure? refused = AppointmentStatusRules.can(a.status, AppointmentAction.reschedule);
      if (refused != null) {
        throw refused;
      }
      final int length = (a.startsMin != null && a.endsMin != null)
          ? ((a.endsMin! - a.startsMin!) % (24 * 60))
          : p.settings.defaultMinutes;
      final String doctorId = p.doctorId ?? a.doctorId;
      final int to = p.startsMin + length;
      await _checkTime(
        tx,
        doctorId: doctorId,
        branchId: a.branchId,
        day: p.date,
        from: p.startsMin,
        to: to,
        settings: p.settings,
        exceptId: a.id,
      );
      final Map<String, Object?> changes = <String, Object?>{
        AppointmentsCols.doctorId: doctorId,
        AppointmentsCols.date: AppointmentModel.day(p.date),
        AppointmentsCols.starts: PeriodModel.formatClock(p.startsMin),
        AppointmentsCols.ends: PeriodModel.formatClock(to),
      };
      await tx.update(Tables.appointments, a.id, changes);
      await _audit(tx, 'appointment_rescheduled', a.id, <String, Object?>{
        'from': <String, Object?>{'doctor_id': a.doctorId, 'date': a.date, 'starts': a.startsMin},
        'to': changes,
      }, p.reason);
      await tx.insertEvent(
        contactId: a.contactId,
        typeKey: 'appointment_rescheduled',
        data: <String, Object?>{'appointment_id': a.id, 'reason_code': ?p.reason},
      );
    }
  }

  Future<void> cancel(CancelParams p) {
    return db.writeTransaction((DbTransaction tx) => cancelIn(tx, p));
  }

  /// [cancel] inside [tx].
  Future<void> cancelIn(DbTransaction tx, CancelParams p) async {
    final AppointmentEntity a = p.appointment;
    final Failure? refused = AppointmentStatusRules.can(a.status, AppointmentAction.cancel);
    if (refused != null) {
      throw refused;
    }
    if ((p.reasonCode ?? '').isEmpty) {
      throw const ReasonRequiredFailure();
    }
    await tx.update(Tables.appointments, a.id, <String, Object?>{
      AppointmentsCols.status: AppointmentStatus.cancelled.value,
      AppointmentsCols.cancelReasonCode: p.reasonCode,
      AppointmentsCols.cancelReasonText: p.reasonText,
    });
    await _audit(tx, 'appointment_cancelled', a.id, <String, Object?>{
      'status': a.status.value,
    }, p.reasonText ?? p.reasonCode);
    await tx.insertEvent(
      contactId: a.contactId,
      typeKey: 'appointment_cancelled',
      data: <String, Object?>{'appointment_id': a.id, 'reason_code': p.reasonCode},
    );
  }

  /// Confirm or Decline on a website request that holds a place (specs/024 FR-034a): its `web_request` task is
  /// closed as booked or declined (the server settles the hold from it) and the hold changes here at once.
  Future<void> answerRequest(AnswerRequestParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? task = await tx.getOptional(RequestHold.openTask, <Object?>[p.appointment.id]);
      if (task == null) {
        throw const Failure(errorMessage: 'not_held', messageKey: BookingStrings.requestNotHeld);
      }
      final String taskId = task['id']! as String;
      final String n = (p.reason ?? '').trim();
      final DateTime now = clock.now().toUtc();
      await tx.update(Tables.flowTasks, taskId, <String, Object?>{
        FlowTasksCols.status: 'done',
        FlowTasksCols.outcome: p.confirm ? 'booked' : 'declined',
        FlowTasksCols.outcomeNote: n.isEmpty ? null : n,
        FlowTasksCols.doneBy: identity.memberId,
        FlowTasksCols.doneAt: now.toIso8601String(),
      });
      await RequestHold.settleOfTask(
        tx,
        taskId: taskId,
        booked: p.confirm,
        reason: n.isEmpty ? null : n,
        now: now,
      );
    });
  }

  /// Marks late appointments as "didn't come".
  Future<void> markNoShow(List<AppointmentEntity> list) {
    return db.writeTransaction((DbTransaction tx) async {
      for (final AppointmentEntity a in list) {
        if (AppointmentStatusRules.can(a.status, AppointmentAction.noShow) != null) {
          continue;
        }
        await tx.update(Tables.appointments, a.id, <String, Object?>{
          AppointmentsCols.status: AppointmentStatus.noShow.value,
        });
        await _audit(tx, 'appointment_no_show', a.id, <String, Object?>{
          'status': a.status.value,
        }, null);
        await tx.insertEvent(
          contactId: a.contactId,
          typeKey: 'appointment_no_show',
          data: <String, Object?>{'appointment_id': a.id},
        );
      }
    });
  }

  /// The result of a "Confirm tomorrow" call.
  Future<void> recordConfirmCall(ConfirmCallParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final AppointmentEntity a = p.appointment;
      if (p.outcome == ConfirmOutcome.cancelled) {
        await cancelIn(
          tx,
          CancelParams(
            member: p.member,
            appointment: a,
            reasonCode: p.reasonCode,
            reasonText: p.reasonText,
          ),
        );
        return;
      }
      final bool confirmed = p.outcome == ConfirmOutcome.confirmed;
      await tx.update(Tables.appointments, a.id, <String, Object?>{
        AppointmentsCols.confirmState:
            (confirmed ? ConfirmState.confirmed : ConfirmState.noAnswer).value,
        if (confirmed && a.status == AppointmentStatus.booked)
          AppointmentsCols.status: AppointmentStatus.confirmed.value,
        AppointmentsCols.confirmAt: clock.now().toUtc().toIso8601String(),
        AppointmentsCols.confirmBy: identity.memberId,
      });
      await tx.insertEvent(
        contactId: a.contactId,
        typeKey: 'appointment_confirm_call',
        data: <String, Object?>{'appointment_id': a.id, 'outcome': p.outcome.name},
      );
    });
  }

  Future<void> _audit(
    DbTransaction tx,
    String action,
    String entityId,
    Map<String, Object?> diff,
    String? reason,
  ) {
    return tx.insert(Tables.auditLog, <String, Object?>{
      'actor_member_id': identity.memberId,
      'entity': 'appointments',
      'entity_id': entityId,
      'action': action,
      'diff': jsonEncode(diff),
      'reason': reason,
      'at': clock.now().toUtc().toIso8601String(),
    });
  }
}
