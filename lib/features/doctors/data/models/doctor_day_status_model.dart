import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/doctor_day_status_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

/// Reads `doctor_day_status` rows (specs/011, first slice).
abstract class DoctorDayStatusModel {
  static const String _cols =
      'id, ${DoctorDayStatusCols.doctorId}, ${DoctorDayStatusCols.branchId}, '
      '${DoctorDayStatusCols.date}, ${DoctorDayStatusCols.status}, '
      '${DoctorDayStatusCols.maxBookings}, ${DoctorDayStatusCols.leavesAt}, '
      '${DoctorDayStatusCols.reasonCode}, ${DoctorDayStatusCols.reasonText}, '
      '${DoctorDayStatusCols.lateMin}';

  /// One doctor's overrides from a day on (`[doctorId, fromDate]`).
  static const String ofDoctorFrom =
      'SELECT $_cols FROM ${Tables.doctorDayStatus} '
      'WHERE ${DoctorDayStatusCols.doctorId} = ? AND ${DoctorDayStatusCols.date} >= ? '
      'AND ${CommonCols.deletedAt} IS NULL LIMIT 200';

  /// A branch's overrides of one day (`[branchId, date]`).
  static const String ofBranchDay =
      'SELECT $_cols FROM ${Tables.doctorDayStatus} '
      'WHERE ${DoctorDayStatusCols.branchId} = ? AND ${DoctorDayStatusCols.date} = ? '
      'AND ${CommonCols.deletedAt} IS NULL LIMIT 500';

  /// One doctor's override at one branch on one day (`[doctorId, branchId, date]`).
  static const String one =
      'SELECT $_cols FROM ${Tables.doctorDayStatus} '
      'WHERE ${DoctorDayStatusCols.doctorId} = ? AND ${DoctorDayStatusCols.branchId} = ? '
      'AND ${DoctorDayStatusCols.date} = ? AND ${CommonCols.deletedAt} IS NULL LIMIT 1';

  static DoctorDayStatus fromRow(DbRow r) {
    final String? leaves = r[DoctorDayStatusCols.leavesAt] as String?;
    int? leavesMin;
    if (leaves != null && leaves.contains(':')) {
      try {
        leavesMin = PeriodModel.parseClock(leaves);
      } on FormatException {
        leavesMin = null;
      }
    }
    return DoctorDayStatus(
      id: (r[CommonCols.id] as String?) ?? '',
      doctorId: (r[DoctorDayStatusCols.doctorId] as String?) ?? '',
      branchId: (r[DoctorDayStatusCols.branchId] as String?) ?? '',
      date: ((r[DoctorDayStatusCols.date] as String?) ?? '').split('T').first,
      kind: DayStatusKind.fromValue(r[DoctorDayStatusCols.status]),
      maxBookings: (r[DoctorDayStatusCols.maxBookings] as num?)?.toInt(),
      leavesAtMin: leavesMin,
      reason: DayAbsenceReason.fromValue(r[DoctorDayStatusCols.reasonCode]),
      reasonText: r[DoctorDayStatusCols.reasonText] as String?,
      lateMin: (r[DoctorDayStatusCols.lateMin] as num?)?.toInt(),
    );
  }

  /// The columns a save writes ("Back today" clears the others; absent clears the lateness).
  static DbRow toRow(DoctorDayStatus s) => <String, Object?>{
    DoctorDayStatusCols.branchId: s.branchId,
    DoctorDayStatusCols.doctorId: s.doctorId,
    DoctorDayStatusCols.date: s.date,
    DoctorDayStatusCols.status: s.kind.value,
    DoctorDayStatusCols.maxBookings: s.kind == DayStatusKind.limited ? s.maxBookings : null,
    DoctorDayStatusCols.leavesAt: s.kind == DayStatusKind.leavesAt && s.leavesAtMin != null
        ? PeriodModel.formatClock(s.leavesAtMin!)
        : null,
    DoctorDayStatusCols.reasonCode: s.kind == DayStatusKind.absent ? s.reason?.value : null,
    DoctorDayStatusCols.reasonText: s.kind == DayStatusKind.absent
        ? ((s.reasonText ?? '').trim().isEmpty ? null : s.reasonText!.trim())
        : null,
    DoctorDayStatusCols.lateMin: s.kind == DayStatusKind.absent ? null : s.lateMin,
  };

  /// Today's date key, for the queries above.
  static String day(DateTime d) => ScheduleModel.formatDate(d);
}
