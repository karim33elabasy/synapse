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
      '${DoctorDayStatusCols.lateMin}, ${DoctorDayStatusCols.absenceId}, '
      '${DoctorDayStatusCols.fromMin}, ${DoctorDayStatusCols.toMin}, '
      '${DoctorDayStatusCols.startMin}, ${DoctorDayStatusCols.endsMin}, '
      '${DoctorDayStatusCols.arrivedAt}';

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

  /// The rows an absence wrote (`[absenceId]`).
  static const String ofAbsence =
      'SELECT $_cols FROM ${Tables.doctorDayStatus} '
      'WHERE ${DoctorDayStatusCols.absenceId} = ? AND ${CommonCols.deletedAt} IS NULL LIMIT 1000';

  /// Reads both the old form (`leaves_at` status with "HH:MM") and the new one (`ends_min` beside
  /// any status, specs/011). An `available` row with only `ends_min` reads as leaving early, so the
  /// screens keep their "Leaves at" words.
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
    final int? endsMin = (r[DoctorDayStatusCols.endsMin] as num?)?.toInt();
    DayStatusKind kind = DayStatusKind.fromValue(r[DoctorDayStatusCols.status]);
    if (kind == DayStatusKind.available && endsMin != null) {
      kind = DayStatusKind.leavesAt;
      leavesMin = endsMin;
    }
    if (kind == DayStatusKind.leavesAt && leavesMin == null) {
      leavesMin = endsMin;
    }
    return DoctorDayStatus(
      id: (r[CommonCols.id] as String?) ?? '',
      doctorId: (r[DoctorDayStatusCols.doctorId] as String?) ?? '',
      branchId: (r[DoctorDayStatusCols.branchId] as String?) ?? '',
      date: ((r[DoctorDayStatusCols.date] as String?) ?? '').split('T').first,
      kind: kind,
      maxBookings: (r[DoctorDayStatusCols.maxBookings] as num?)?.toInt(),
      leavesAtMin: leavesMin,
      reason: DayAbsenceReason.fromValue(r[DoctorDayStatusCols.reasonCode]),
      reasonText: r[DoctorDayStatusCols.reasonText] as String?,
      lateMin: (r[DoctorDayStatusCols.lateMin] as num?)?.toInt(),
      absenceId: r[DoctorDayStatusCols.absenceId] as String?,
      fromMin: (r[DoctorDayStatusCols.fromMin] as num?)?.toInt(),
      toMin: (r[DoctorDayStatusCols.toMin] as num?)?.toInt(),
      startMin: (r[DoctorDayStatusCols.startMin] as num?)?.toInt(),
      endsMin: endsMin,
      arrivedAt: DateTime.tryParse((r[DoctorDayStatusCols.arrivedAt] as String?) ?? ''),
    );
  }

  /// The columns a save writes ("Back today" clears the others; absent clears the lateness).
  /// Leaving early is written in both forms (`leaves_at` and `ends_min`) so a server with or without
  /// the specs/011 window migration refuses the same bookings.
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
    DoctorDayStatusCols.absenceId: s.absenceId,
    DoctorDayStatusCols.fromMin: s.kind == DayStatusKind.absent ? s.fromMin : null,
    DoctorDayStatusCols.toMin: s.kind == DayStatusKind.absent ? s.toMin : null,
    DoctorDayStatusCols.startMin: s.kind == DayStatusKind.absent ? null : s.startMin,
    DoctorDayStatusCols.endsMin: switch (s.kind) {
      DayStatusKind.absent => null,
      DayStatusKind.leavesAt => s.leavesAtMin ?? s.endsMin,
      _ => s.endsMin,
    },
  };

  /// Today's date key, for the queries above.
  static String day(DateTime d) => ScheduleModel.formatDate(d);
}
