import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/booking/data/datasources/booking_sql.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/entities/doctor_hours.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/booking_rules.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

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

  /// The doctor's own settings row, or null when the doctor follows the clinic defaults.
  Stream<BookingSettings?> watchDoctorSettings(String doctorId, BookingSettings fallback) {
    return db.watch(BookingSql.settings, parameters: <Object?>[doctorId]).map((List<DbRow> rows) {
      if (rows.isEmpty || rows.first[CommonCols.deletedAt] != null) {
        return null;
      }
      return BookingSettingsModel.fromRow(rows.first, fallback);
    });
  }

  Stream<DoctorHours> watchDoctorHours(String doctorId) => combineLatest2(
    db.watch(BookingSql.schedules, parameters: <Object?>[doctorId]),
    db.watch(BookingSql.periods, parameters: <Object?>[doctorId]),
    (List<DbRow> s, List<DbRow> p) => DoctorHours(
      schedules: s.map(ScheduleModel.fromRow).toList(),
      periods: p.map(PeriodModel.fromRow).toList(),
    ),
  );

  /// Suggests new visit or follow-up for [contactId] with [doctorId] on [day] (specs/visit-flow §3).
  Future<VisitAdvice> advise(String contactId, String doctorId, DateTime day) async {
    final FollowUpPolicy policy = await followUpPolicy(doctorId);
    final LastVisit? last = await _lastVisit(contactId, doctorId);
    return VisitKindAdvisor.advise(policy: policy, last: last, day: day);
  }

  /// The follow-up rule, specialty and visit kind that checkout needs (specs/visit-flow Phase 3).
  Future<CheckoutFollowUp> checkoutFollowUp(String doctorId, String? appointmentId) async {
    final FollowUpPolicy policy = await followUpPolicy(doctorId);
    final DbRow? d = await db.getOptional(
      'SELECT department_id FROM ${Tables.doctors} WHERE id = ?',
      <Object?>[doctorId],
    );
    final DbRow? a = appointmentId == null
        ? null
        : await db.getOptional(
            'SELECT kind, follow_up_of FROM ${Tables.appointments} WHERE id = ?',
            <Object?>[appointmentId],
          );
    return CheckoutFollowUp(
      policy: policy,
      departmentId: d?['department_id'] as String?,
      isFollowUpVisit:
          a != null && (a['kind'] == AppointmentKind.followUp.value || a['follow_up_of'] != null),
    );
  }

  /// The follow-up policy in force for [doctorId]: the doctor's own, else the specialty's, else the clinic's.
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
    final FollowUpPolicy? doctor = r == null || r['gone'] != null
        ? null
        : FollowUpPolicy.fromMap(<String, dynamic>{
            'mode': r['mode'],
            'days': r['days'],
            'fee': r['fee'],
            'max_free': r['max_free'],
          });
    return FollowUpPolicy.resolve(
      doctor: doctor,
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

  /// Books a fixed time; returns the appointment id.
  Future<String> book(BookParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final int from = p.startsMin;
      final int to = p.startsMin + p.minutes;
      await _checkTime(
        tx,
        doctorId: p.doctorId,
        branchId: p.branchId,
        day: p.date,
        from: from,
        to: to,
        settings: p.settings,
      );
      if (!p.sameDayConfirmed) {
        final DbRow? same = await tx.getOptional(
          'SELECT id FROM ${Tables.appointments} WHERE contact_id = ? AND doctor_id = ? AND date = ? '
          "AND status NOT IN ('cancelled', 'no_show') AND deleted_at IS NULL LIMIT 1",
          <Object?>[p.contactId, p.doctorId, AppointmentModel.day(p.date)],
        );
        if (same != null) {
          throw const SameDayBookingWarning();
        }
      }
      final String id = await tx.insert(Tables.appointments, <String, Object?>{
        AppointmentsCols.branchId: p.branchId,
        AppointmentsCols.doctorId: p.doctorId,
        AppointmentsCols.contactId: p.contactId,
        AppointmentsCols.itemId: p.itemId,
        AppointmentsCols.kind: p.kind.value,
        AppointmentsCols.source: p.source.value,
        AppointmentsCols.date: AppointmentModel.day(p.date),
        AppointmentsCols.starts: PeriodModel.formatClock(from),
        AppointmentsCols.ends: PeriodModel.formatClock(to),
        AppointmentsCols.status: AppointmentStatus.booked.value,
        AppointmentsCols.confirmState: ConfirmState.none.value,
        AppointmentsCols.notes: (p.notes ?? '').trim().isEmpty ? null : p.notes!.trim(),
        AppointmentsCols.followUpOf: p.kind == AppointmentKind.followUp ? p.followUpOf : null,
        AppointmentsCols.kindSuggested: p.kindSuggested?.value,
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
      return id;
    });
  }

  /// Moves an appointment to another day, time or doctor (same length).
  Future<void> reschedule(RescheduleParams p) {
    return db.writeTransaction((DbTransaction tx) async {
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
      }, null);
      await tx.insertEvent(
        contactId: a.contactId,
        typeKey: 'appointment_rescheduled',
        data: <String, Object?>{'appointment_id': a.id},
      );
    });
  }

  Future<void> cancel(CancelParams p) {
    return db.writeTransaction((DbTransaction tx) => _cancel(tx, p));
  }

  Future<void> _cancel(DbTransaction tx, CancelParams p) async {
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
        await _cancel(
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

  /// Saves the doctor's own booking settings, or (null) returns the doctor to the clinic defaults.
  Future<void> saveBookingSettings(String doctorId, BookingSettings? s) {
    return db.writeTransaction((DbTransaction tx) => _saveSettings(tx, doctorId, s));
  }

  /// Gives every active doctor the same settings (`Apply to all doctors`).
  Future<void> applyToAll(BookingSettings s) {
    return db.writeTransaction((DbTransaction tx) async {
      final List<DbRow> doctors = await tx.getAll(
        'SELECT id FROM ${Tables.doctors} WHERE deleted_at IS NULL',
      );
      for (final DbRow d in doctors) {
        // Each doctor keeps following the specialty's or the clinic's follow-up rule.
        await _saveSettings(tx, d['id']! as String, s.copyWith(followUpMode: () => null));
      }
    });
  }

  Future<void> _saveSettings(DbTransaction tx, String doctorId, BookingSettings? s) async {
    final String id = DeterministicId.of(identity.orgId, 'booking:$doctorId');
    final DbRow? existing = await tx.getOptional(
      'SELECT id FROM ${Tables.doctorBookingSettings} WHERE id = ?',
      <Object?>[id],
    );
    final String now = clock.now().toUtc().toIso8601String();
    if (s == null) {
      if (existing != null) {
        await tx.update(Tables.doctorBookingSettings, id, <String, Object?>{
          CommonCols.deletedAt: now,
        });
      }
    } else if (existing == null) {
      await tx.insert(Tables.doctorBookingSettings, <String, Object?>{
        CommonCols.id: id,
        ...BookingSettingsModel.toRow(doctorId, s),
      });
    } else {
      await tx.update(Tables.doctorBookingSettings, id, <String, Object?>{
        ...BookingSettingsModel.toRow(doctorId, s),
        CommonCols.deletedAt: null,
      });
    }
    await tx.insert(Tables.auditLog, <String, Object?>{
      'actor_member_id': identity.memberId,
      'entity': 'doctor_booking_settings',
      'entity_id': id,
      'action': 'booking_settings_changed',
      'diff': jsonEncode(<String, Object?>{'doctor_id': doctorId, 'settings': s?.toMap()}),
      'at': now,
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
