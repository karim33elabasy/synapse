import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/absence_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/staff_tasks_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/doctor_day/data/absence_sql.dart';
import 'package:synapse/features/doctor_day/data/local_absence_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';
import 'package:synapse/features/doctor_day/data/models/absence_model.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctors/data/models/doctor_day_status_model.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

/// Changing and ending a recorded absence in one step for all its days and branches (specs/011
/// US6, research R11). Each is one local transaction; every row then goes through `merge_row`.
class AbsenceChangeWriter {
  const AbsenceChangeWriter({
    required this.db,
    required this.identity,
    required this.clock,
    required this.absences,
    required this.days,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;
  final LocalAbsenceDatasource absences;
  final LocalDoctorDayDatasource days;

  String get _stamp => clock.now().toUtc().toIso8601String();

  String get _today =>
      ScheduleModel.formatDate(ClinicTime.at(clock.now(), ClinicTime.clinicZone).date);

  /// Moves the first day (later only) and the last day of [absenceId] (extend or shorten). Days
  /// added get their `absent` rows; days removed from today on go back to `available` and their
  /// open calls close as "Not needed". Returns how many bookings the absence now touches.
  Future<int> change(String absenceId, DateTime from, DateTime to) {
    return db.writeTransaction((DbTransaction tx) async {
      final AbsenceEntity old = await _read(tx, absenceId);
      if (old.isEnded) {
        throw const NotAllowedFailure();
      }
      final String f = ScheduleModel.formatDate(from);
      final String t = ScheduleModel.formatDate(to);
      final List<DoctorDayStatus> rows = await _dayRows(tx, absenceId);
      final List<String> branches = await _branches(tx, old, rows);
      final Set<String> had = <String>{for (final DoctorDayStatus r in rows) r.date};
      final String today = _today;
      // Days removed, from today on: back to work.
      for (final DoctorDayStatus r in rows) {
        if (r.isAbsent &&
            r.date.compareTo(today) >= 0 &&
            (r.date.compareTo(f) < 0 || r.date.compareTo(t) > 0)) {
          await days.writeStatus(tx, _available(r), audit: false);
        }
      }
      await _closeCalls(tx, AbsenceSql.openCallsOutside, <Object?>[absenceId, f, t, today]);
      // Days added: away, as when it was recorded.
      for (
        DateTime d = DateTime(from.year, from.month, from.day);
        !d.isAfter(DateTime(to.year, to.month, to.day));
        d = DateTime(d.year, d.month, d.day + 1)
      ) {
        final String day = ScheduleModel.formatDate(d);
        if (had.contains(day) && rows.any((DoctorDayStatus r) => r.date == day && r.isAbsent)) {
          continue;
        }
        for (final String branch in branches) {
          final DoctorDayStatus s = DoctorDayStatus(
            doctorId: old.doctorId,
            branchId: branch,
            date: day,
            kind: DayStatusKind.absent,
            reason: old.reason,
            reasonText: old.reasonText,
            absenceId: absenceId,
            fromMin: old.fromMin,
            toMin: old.toMin,
          );
          if (old.hasWindow && await absences.wholeDayAway(tx, s)) {
            continue;
          }
          await days.writeStatus(tx, s, audit: false);
        }
      }
      await tx.update(Tables.doctorAbsences, absenceId, <String, Object?>{
        if (f != old.fromDate) DoctorAbsencesCols.fromDate: f,
        DoctorAbsencesCols.toDate: t,
      });
      final AbsenceEntity now = await _read(tx, absenceId);
      final List<AffectedRow> before = await absences.affectedIn(tx, old);
      final List<AffectedRow> after = await absences.affectedIn(tx, now);
      await _history(
        tx,
        old,
        action: 'doctor_absence_changed',
        event: EventKeys.doctorAbsenceChanged,
        rows: <AffectedRow>[...before, ...after],
        diff: <String, Object?>{
          'from_date': <String>[old.fromDate, f],
          'to_date': <String>[old.toDate, t],
          'affected': after.length,
        },
      );
      return after.length;
    });
  }

  /// Ends [absenceId]: its days from today on go back to `available`, the record is `ended` with
  /// [reason], and every call not told yet closes as "Not needed — absence ended". Bookings already
  /// decided stay as they are.
  Future<void> end(String absenceId, String reason) {
    return db.writeTransaction((DbTransaction tx) async {
      final AbsenceEntity a = await _read(tx, absenceId);
      if (a.isEnded) {
        return;
      }
      final List<AffectedRow> affected = await absences.affectedIn(tx, a);
      final String today = _today;
      for (final DoctorDayStatus r in await _dayRows(tx, absenceId)) {
        if (r.isAbsent && r.date.compareTo(today) >= 0) {
          await days.writeStatus(tx, _available(r), audit: false);
        }
      }
      await _closeCalls(tx, AbsenceSql.openCallsOf, <Object?>[absenceId]);
      final String note = reason.trim();
      await tx.update(Tables.doctorAbsences, absenceId, <String, Object?>{
        DoctorAbsencesCols.state: 'ended',
        DoctorAbsencesCols.endedAt: _stamp,
        DoctorAbsencesCols.endedReason: note.isEmpty
            ? null
            : (note.length > 200 ? note.substring(0, 200) : note),
      });
      await _history(
        tx,
        a,
        action: 'doctor_absence_ended',
        event: EventKeys.doctorAbsenceEnded,
        rows: affected,
        diff: <String, Object?>{
          'state': 'ended',
          'ended_reason': note,
          'affected': affected.length,
        },
        reason: note,
      );
    });
  }

  Future<AbsenceEntity> _read(DbTransaction tx, String id) async {
    final DbRow? r = await tx.getOptional(AbsenceSql.one, <Object?>[id]);
    if (r == null) {
      throw const NotFoundFailure();
    }
    return AbsenceModel.fromRow(r);
  }

  Future<List<DoctorDayStatus>> _dayRows(DbTransaction tx, String absenceId) async =>
      (await tx.getAll(DoctorDayStatusModel.ofAbsence, <Object?>[
        absenceId,
      ])).map(DoctorDayStatusModel.fromRow).toList();

  /// The branches the absence wrote day rows for (the ones the member reached), else its own.
  Future<List<String>> _branches(
    DbTransaction tx,
    AbsenceEntity a,
    List<DoctorDayStatus> rows,
  ) async {
    final Set<String> seen = <String>{for (final DoctorDayStatus r in rows) r.branchId};
    if (seen.isNotEmpty) {
      return seen.toList();
    }
    if (a.branchIds != null) {
      return a.branchIds!;
    }
    final DbRow? doc = await tx.getOptional(AbsenceSql.doctorBranches, <Object?>[a.doctorId]);
    return AbsenceModel.branchIdsOf(doc?['branch_ids']) ??
        <String>[
          for (final DbRow b in await tx.getAll(AbsenceSql.allBranches))
            if (b['id'] is String) b['id']! as String,
        ];
  }

  /// The day as scheduled, still naming the absence that ended it.
  static DoctorDayStatus _available(DoctorDayStatus r) => DoctorDayStatus(
    doctorId: r.doctorId,
    branchId: r.branchId,
    date: r.date,
    kind: DayStatusKind.available,
    absenceId: r.absenceId,
  );

  static Future<void> _closeCalls(DbTransaction tx, String sql, List<Object?> params) async {
    for (final DbRow r in await tx.getAll(sql, params)) {
      await tx.update(Tables.callItems, r[CommonCols.id]! as String, <String, Object?>{
        CallItemsCols.status: 'closed',
        CallItemsCols.outcome: CallItemOutcome.notNeeded.value,
      });
    }
  }

  /// One audit row for the whole step, and one history row per patient the absence touched.
  Future<void> _history(
    DbTransaction tx,
    AbsenceEntity a, {
    required String action,
    required String event,
    required List<AffectedRow> rows,
    required Map<String, Object?> diff,
    String? reason,
  }) async {
    await tx.insert(Tables.auditLog, <String, Object?>{
      'actor_member_id': identity.memberId,
      'entity': Tables.doctorAbsences,
      'entity_id': a.id,
      'action': action,
      'diff': jsonEncode(diff),
      'reason': (reason ?? '').isEmpty ? a.reason.value : reason,
      'at': _stamp,
    });
    for (final String contact in <String>{for (final AffectedRow r in rows) r.contactId}) {
      if (contact.isEmpty) {
        continue;
      }
      await tx.insertEvent(
        contactId: contact,
        typeKey: event,
        data: <String, Object?>{'absence_id': a.id, 'doctor_id': a.doctorId, ...diff},
      );
    }
  }
}
