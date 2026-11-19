import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/absence_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

/// `doctor_absences` rows ↔ [AbsenceEntity]. `branch_ids` is a jsonb array kept as JSON text on
/// the PC (the upload connector decodes it); null means all of the doctor's branches.
abstract class AbsenceModel {
  static AbsenceEntity fromRow(DbRow r) => AbsenceEntity(
    id: (r[CommonCols.id] as String?) ?? '',
    doctorId: (r[DoctorAbsencesCols.doctorId] as String?) ?? '',
    branchIds: branchIdsOf(r[DoctorAbsencesCols.branchIds]),
    fromDate: _day(r[DoctorAbsencesCols.fromDate]),
    toDate: _day(r[DoctorAbsencesCols.toDate]),
    fromMin: (r[DoctorAbsencesCols.fromMin] as num?)?.toInt(),
    toMin: (r[DoctorAbsencesCols.toMin] as num?)?.toInt(),
    periodId: r[DoctorAbsencesCols.periodId] as String?,
    reason: DayAbsenceReason.fromValue(r[DoctorAbsencesCols.reasonCode]) ?? DayAbsenceReason.other,
    reasonText: r[DoctorAbsencesCols.reasonText] as String?,
    defaultSubstituteId: r[DoctorAbsencesCols.defaultSubstituteId] as String?,
    isEnded: r[DoctorAbsencesCols.state] == 'ended',
    isShift: r[DoctorAbsencesCols.kind] == 'shift',
    endedAt: DateTime.tryParse((r[DoctorAbsencesCols.endedAt] as String?) ?? ''),
    endedReason: r[DoctorAbsencesCols.endedReason] as String?,
    createdAt: DateTime.tryParse((r[CommonCols.createdAt] as String?) ?? ''),
  );

  /// The row of a new absence.
  static DbRow toRow(AbsenceDraft d) {
    final String note = d.reasonText.trim();
    return <String, Object?>{
      DoctorAbsencesCols.doctorId: d.doctorId,
      DoctorAbsencesCols.branchIds: d.branchIds == null ? null : jsonEncode(d.branchIds),
      DoctorAbsencesCols.fromDate: ScheduleModel.formatDate(d.from),
      DoctorAbsencesCols.toDate: ScheduleModel.formatDate(d.to),
      DoctorAbsencesCols.fromMin: d.fromMin,
      DoctorAbsencesCols.toMin: d.toMin,
      DoctorAbsencesCols.periodId: d.periodId,
      DoctorAbsencesCols.reasonCode: d.reason.value,
      DoctorAbsencesCols.reasonText: note.isEmpty ? null : note,
      DoctorAbsencesCols.defaultSubstituteId: d.defaultSubstituteId,
      DoctorAbsencesCols.state: 'open',
    };
  }

  /// A JSON array of ids (text or already decoded); null for null or anything unreadable.
  static List<String>? branchIdsOf(Object? raw) {
    Object? v = raw;
    if (v is String) {
      if (v.trim().isEmpty) {
        return null;
      }
      try {
        v = jsonDecode(v);
      } on FormatException {
        return null;
      }
    }
    if (v is List) {
      return <String>[
        for (final Object? x in v)
          if (x is String) x,
      ];
    }
    return null;
  }

  static String _day(Object? raw) => ((raw as String?) ?? '').split('T').first;

  /// One candidate of `AbsenceSql.candidates`.
  static AffectedRow candidateOf(DbRow r) => AffectedRow(
    appointmentId: (r['id'] as String?) ?? '',
    doctorId: (r['doctor_id'] as String?) ?? '',
    coveredForDoctorId: r['covered_for_doctor_id'] as String?,
    branchId: (r['branch_id'] as String?) ?? '',
    date: _day(r['date']),
    status: (r['status'] as String?) ?? '',
    contactId: (r['contact_id'] as String?) ?? '',
    startsMin: _clock(r['starts']),
    endsMin: _clock(r['ends']),
    periodId: r['period_id'] as String?,
    bookingNo: (r['booking_no'] as num?)?.toInt(),
    isWalkIn: r['booking_mode'] == 'walk_in',
    ticketId: r['ticket_id'] as String?,
    ticketStatus: r['ticket_status'] as String?,
    ticketNo: r['ticket_no'] as String?,
    patientName: (r['full_name'] as String?) ?? '',
    phones: <String>[
      for (final Object? p in <Object?>[r['phone_e164'], r['phone2']])
        if (p is String && p.trim().isNotEmpty) p,
    ],
    serviceName: r['service_name'] as String?,
    branchName: r['branch_name'] as String?,
    paidMinor: (r['paid'] as num?)?.toInt() ?? 0,
    currency: (r['currency'] as String?) ?? '',
    itemId: r['item_id'] as String?,
  );

  static int? _clock(Object? raw) {
    if (raw is! String || !raw.contains(':')) {
      return null;
    }
    try {
      return PeriodModel.parseClock(raw);
    } on FormatException {
      return null;
    }
  }
}
