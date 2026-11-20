import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/doctor_pay_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/doctor_pay/data/local_doctor_pay_datasource.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';

/// Marks a doctor's shift attended when the first patient goes into the room (specs/015 T027, R6),
/// inside the queue's own transaction. The shift is the `doctor_periods` window of that weekday and
/// branch the moment falls in (or the appointment's own period). Nothing is marked on a day the
/// doctor is recorded absent, or outside every window. The id is deterministic, so a later patient,
/// a second PC or "Doctor arrived" never makes a second mark.
abstract final class ShiftAutoMark {
  /// Returns the mark's id, or null when nothing was marked.
  static Future<String?> firstPatientIn(DbTransaction tx, String ticketId, String at) async {
    final DbRow? t = await tx.getOptional(
      'SELECT t.doctor_id, t.branch_id, t.date, t.org_id, a.period_id FROM ${Tables.queueTickets} t '
      'LEFT JOIN ${Tables.appointments} a ON a.id = t.appointment_id WHERE t.id = ?',
      <Object?>[ticketId],
    );
    final String? doctor = t?['doctor_id'] as String?;
    final String? branch = t?['branch_id'] as String?;
    final String? date = t?['date'] as String?;
    final DateTime? instant = DateTime.tryParse(at);
    if (t == null || doctor == null || branch == null || date == null || instant == null) {
      return null;
    }
    final DbRow? absent = await tx.getOptional(
      'SELECT 1 AS x FROM ${Tables.doctorDayStatus} WHERE doctor_id = ? AND date = ? '
      "AND status = 'absent' AND from_min IS NULL AND deleted_at IS NULL",
      <Object?>[doctor, date],
    );
    if (absent != null) {
      return null;
    }
    final ClinicNow now = ClinicTime.at(instant, ClinicTime.clinicZone);
    final int h = now.minutes ~/ 60;
    final int m = now.minutes % 60;
    final String clock = '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
    final List<DbRow> periods = await tx.getAll(
      'SELECT p.id, substr(p.starts, 1, 5) AS s, substr(p.ends, 1, 5) AS e '
      'FROM ${Tables.doctorPeriods} p LEFT JOIN ${Tables.doctorSchedules} sc ON sc.id = p.schedule_id '
      'WHERE p.doctor_id = ? AND p.branch_id = ? AND p.weekday = ? AND p.deleted_at IS NULL '
      'AND (sc.id IS NULL OR (sc.deleted_at IS NULL AND (sc.valid_from IS NULL OR sc.valid_from <= ?) '
      'AND (sc.valid_to IS NULL OR sc.valid_to >= ?))) ORDER BY p.starts',
      <Object?>[doctor, branch, DateTime.parse(date).weekday, date, date],
    );
    String? period;
    for (final DbRow p in periods) {
      final String s = (p['s'] as String?) ?? '';
      final String e = (p['e'] as String?) ?? '';
      if (s.compareTo(clock) <= 0 && clock.compareTo(e) < 0) {
        period = p['id']! as String;
        break;
      }
    }
    period ??= periods
        .where((DbRow p) => p['id'] == t['period_id'])
        .map((DbRow p) => p['id']! as String)
        .firstOrNull;
    if (period == null) {
      return null;
    }
    final String id = LocalDoctorPayDatasource.shiftId(
      (t['org_id'] as String?) ?? '',
      doctor,
      date,
      period,
    );
    final DbRow? old = await tx.getOptional(
      'SELECT ${CommonCols.deletedAt} AS gone FROM ${Tables.doctorShiftsWorked} WHERE id = ?',
      <Object?>[id],
    );
    if (old == null) {
      await tx.insert(Tables.doctorShiftsWorked, <String, Object?>{
        'id': id,
        DoctorShiftsWorkedCols.doctorId: doctor,
        DoctorShiftsWorkedCols.branchId: branch,
        DoctorShiftsWorkedCols.date: date,
        DoctorShiftsWorkedCols.periodId: period,
        DoctorShiftsWorkedCols.how: ShiftHow.firstPatient.wire,
      });
    } else if (old['gone'] != null) {
      await tx.update(Tables.doctorShiftsWorked, id, <String, Object?>{
        CommonCols.deletedAt: null,
        DoctorShiftsWorkedCols.how: ShiftHow.firstPatient.wire,
      });
    }
    return id;
  }
}
