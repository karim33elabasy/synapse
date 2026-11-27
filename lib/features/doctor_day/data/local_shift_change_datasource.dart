import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/absence_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/call_items/data/local_call_items_datasource.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/doctor_day/data/absence_sql.dart';
import 'package:synapse/features/doctor_day/data/absence_tx_reads.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';
import 'package:synapse/features/doctor_day/data/models/absence_model.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/entities/shift_change.dart';
import 'package:synapse/features/doctor_day/domain/rules/late_planner.dart';
import 'package:synapse/features/doctors/data/models/doctor_day_status_model.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

/// Late arrival or leaving early on any day (specs/011 US4), in one local transaction:
///
/// - the day row gets `start_min` / `ends_min`, beside its status (closed and limited stay);
/// - the shift record (`doctor_absences`, kind `shift`, one per doctor, branch and day) is the
///   parent of the listed bookings' choices and of the calls;
/// - nothing moves by itself (specs/011 FR-011, review B item 4): fixed-time bookings outside the
///   new hours are listed for reception to decide (the sheet shows them before saving, see
///   [preview]); period and booking-order patients get a "starts at …" call;
/// - one audit row `doctor_shift_changed` and one history row per patient touched.
class LocalShiftChangeDatasource {
  const LocalShiftChangeDatasource({
    required this.db,
    required this.identity,
    required this.clock,
    required this.days,
    required this.booking,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;
  final LocalDoctorDayDatasource days;
  final LocalBookingDatasource booking;

  String get _stamp => clock.now().toUtc().toIso8601String();

  /// The same id on every PC for the same doctor, branch and day.
  static String shiftIdOf(String orgId, String branchId, String doctorId, String date) =>
      DeterministicId.of(orgId, 'shift|$branchId|$doctorId|$date');

  Future<ShiftSaved> save(ShiftChange c, BookingSettings settings) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? dayRow = await tx.getOptional(DoctorDayStatusModel.one, <Object?>[
        c.doctorId,
        c.branchId,
        c.date,
      ]);
      final DoctorDayStatus? now = dayRow == null ? null : DoctorDayStatusModel.fromRow(dayRow);
      if (now != null && now.isAbsent && !now.hasWindow) {
        throw const ValidationFailure(field: 'shift', messageKey: 'doctors.shift.away');
      }
      final DayStatusKind kind = now == null || now.kind == DayStatusKind.leavesAt
          ? DayStatusKind.available
          : now.kind;
      await days.writeStatus(
        tx,
        DoctorDayStatus(
          doctorId: c.doctorId,
          branchId: c.branchId,
          date: c.date,
          kind: kind,
          maxBookings: now?.maxBookings,
          reason: now?.reason,
          reasonText: now?.reasonText,
          absenceId: now?.absenceId,
          fromMin: now?.fromMin,
          toMin: now?.toMin,
          startMin: c.effectiveStart,
          endsMin: c.effectiveEnd,
        ),
        audit: false,
      );
      final String id = shiftIdOf(identity.orgId, c.branchId, c.doctorId, c.date);
      final AbsenceEntity shift = await _shiftRecord(tx, id, c);
      final List<AffectedRow> rows = (await tx.getAll(AbsenceSql.candidates, <Object?>[
        c.doctorId,
        c.doctorId,
        c.date,
        c.date,
      ])).map(AbsenceModel.candidateOf).toList();
      final ShiftOutcome out = await _plan(tx, id, c, shift, rows);
      for (final String later in out.startsLater) {
        final AppointmentEntity a = await AbsenceTxReads.appointment(tx, later);
        await _call(tx, id, a, CallChange.startsLater, c.effectiveStart);
      }
      final Set<String> touched = <String>{...out.moved.keys, ...out.startsLater, ...out.listed};
      await tx.insert(Tables.auditLog, <String, Object?>{
        'actor_member_id': identity.memberId,
        'entity': Tables.doctorDayStatus,
        'entity_id': LocalDoctorDayDatasource.statusIdOf(
          identity.orgId,
          c.branchId,
          c.doctorId,
          c.date,
        ),
        'action': 'doctor_shift_changed',
        'diff': jsonEncode(<String, Object?>{
          'doctor_id': c.doctorId,
          'date': c.date,
          'start_min': c.effectiveStart,
          'ends_min': c.effectiveEnd,
          'before': <String, Object?>{'start_min': c.savedStart, 'ends_min': c.savedEnd},
          'moved': out.moved.length,
          'listed': out.listed.length,
          'starts_later': out.startsLater.length,
        }),
        'reason': c.note.trim().isEmpty ? null : c.note.trim(),
        'at': _stamp,
      });
      for (final String contact in <String>{
        for (final AffectedRow r in rows)
          if (touched.contains(r.appointmentId) && r.contactId.isNotEmpty) r.contactId,
      }) {
        await tx.insertEvent(
          contactId: contact,
          typeKey: EventKeys.doctorShiftChanged,
          data: <String, Object?>{
            'shift_id': id,
            'doctor_id': c.doctorId,
            'date': c.date,
            'start_min': c.effectiveStart,
            'ends_min': c.effectiveEnd,
          },
        );
      }
      return ShiftSaved(
        shiftId: id,
        moved: out.moved.length,
        listed: out.listed.length,
        startsLater: out.startsLater.length,
      );
    });
  }

  /// Who the change [c] touches, without saving anything (the sheet's preview).
  Future<ShiftPreview> preview(ShiftChange c) {
    return db.writeTransaction((DbTransaction tx) async {
      final String id = shiftIdOf(identity.orgId, c.branchId, c.doctorId, c.date);
      final DbRow? old = await tx.getOptional(AbsenceSql.one, <Object?>[id]);
      final AbsenceEntity shift = old != null
          ? AbsenceModel.fromRow(old)
          : AbsenceModel.fromRow(<String, Object?>{'id': id, ..._shiftRow(c)});
      final List<AffectedRow> rows = (await tx.getAll(AbsenceSql.candidates, <Object?>[
        c.doctorId,
        c.doctorId,
        c.date,
        c.date,
      ])).map(AbsenceModel.candidateOf).toList();
      final ShiftOutcome out = await _plan(tx, id, c, shift, rows);
      final Map<String, AffectedRow> byId = <String, AffectedRow>{
        for (final AffectedRow r in rows) r.appointmentId: r,
      };
      return ShiftPreview(
        listed: <AffectedRow>[
          for (final String i in out.listed)
            if (byId[i] != null) byId[i]!,
        ],
        startsLater: <AffectedRow>[
          for (final String i in out.startsLater)
            if (byId[i] != null) byId[i]!,
        ],
        moved: <(AffectedRow, int)>[
          for (final MapEntry<String, int> m in out.moved.entries)
            if (byId[m.key] != null) (byId[m.key]!, m.value),
        ],
        waiting: <AffectedRow>[
          for (final AffectedRow r in rows)
            if (r.ticketId != null && r.ticketStatus == 'waiting') r,
        ],
      );
    });
  }

  Future<ShiftOutcome> _plan(
    DbTransaction tx,
    String id,
    ShiftChange c,
    AbsenceEntity shift,
    List<AffectedRow> rows,
  ) async => LatePlanner.forRows(
    shift: shift,
    rows: rows,
    startMin: c.effectiveStart,
    endsMin: c.effectiveEnd,
    periods: await _periods(tx, c.doctorId),
    wasStarts: <String, int>{
      for (final DbRow r in await tx.getAll(AbsenceSql.wasStartsOf, <Object?>[id]))
        if (r['appointment_id'] is String && r['was_starts_min'] is num)
          r['appointment_id']! as String: (r['was_starts_min']! as num).toInt(),
    },
    pushLater: false,
  );

  DbRow _shiftRow(ShiftChange c) => <String, Object?>{
    DoctorAbsencesCols.doctorId: c.doctorId,
    DoctorAbsencesCols.branchIds: jsonEncode(<String>[c.branchId]),
    DoctorAbsencesCols.fromDate: c.date,
    DoctorAbsencesCols.toDate: c.date,
    DoctorAbsencesCols.fromMin: c.shiftStarts,
    DoctorAbsencesCols.toMin: c.shiftEnds,
    DoctorAbsencesCols.reasonCode: DayAbsenceReason.personal.value,
    DoctorAbsencesCols.reasonText: c.note.trim().isEmpty ? null : c.note.trim(),
    DoctorAbsencesCols.state: 'open',
    DoctorAbsencesCols.kind: 'shift',
  };

  /// The shift record of the day; its window is the doctor's hours that day. A later save keeps the
  /// record and updates its reason.
  Future<AbsenceEntity> _shiftRecord(DbTransaction tx, String id, ShiftChange c) async {
    final DbRow? old = await tx.getOptional(AbsenceSql.one, <Object?>[id]);
    if (old != null) {
      final String note = c.note.trim();
      if (note.isNotEmpty && old[DoctorAbsencesCols.reasonText] != note) {
        await tx.update(Tables.doctorAbsences, id, <String, Object?>{
          DoctorAbsencesCols.reasonText: note,
        });
      }
      return AbsenceModel.fromRow(old);
    }
    final DbRow row = _shiftRow(c);
    await tx.insert(Tables.doctorAbsences, <String, Object?>{'id': id, ...row});
    return AbsenceModel.fromRow(<String, Object?>{'id': id, ...row});
  }

  Future<Map<String, (int, int)>> _periods(DbTransaction tx, String doctorId) async =>
      <String, (int, int)>{
        for (final DbRow p in await tx.getAll(AbsenceSql.periods, <Object?>[doctorId]))
          if (p['id'] is String)
            p['id']! as String: (
              PeriodModel.parseClock((p['starts'] as String?) ?? '00:00'),
              PeriodModel.parseClock((p['ends'] as String?) ?? '00:00'),
            ),
      };

  Future<void> _call(
    DbTransaction tx,
    String shiftId,
    AppointmentEntity was,
    CallChange change,
    int? startsMin,
  ) => LocalCallItemsDatasource.openForAbsenceIn(
    tx,
    orgId: identity.orgId,
    d: AbsenceCallDraft(
      absenceId: shiftId,
      appointment: was,
      doctorId: was.doctorId,
      change: change,
      newDate: change == CallChange.later ? was.date : null,
      newStartsMin: startsMin,
    ),
  );
}
