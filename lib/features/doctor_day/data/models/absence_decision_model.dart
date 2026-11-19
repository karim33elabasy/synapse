import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/absence_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';

/// `absence_decisions` rows ↔ [AbsenceDecision] (specs/011 US2).
abstract class AbsenceDecisionModel {
  /// The same id on every PC for the same booking and round, so two PCs deciding the same row
  /// offline write one row: `uuid_v5(org, 'absence_decision|<absence>|<booking>|<round>')`.
  static String idOf({
    required String orgId,
    required String absenceId,
    required String bookingId,
    required int round,
  }) => DeterministicId.of(orgId, 'absence_decision|$absenceId|$bookingId|$round');

  static AbsenceDecision fromRow(DbRow r) => AbsenceDecision(
    id: (r[CommonCols.id] as String?) ?? '',
    absenceId: (r[AbsenceDecisionsCols.absenceId] as String?) ?? '',
    branchId: (r[AbsenceDecisionsCols.branchId] as String?) ?? '',
    appointmentId: (r[AbsenceDecisionsCols.appointmentId] as String?) ?? '',
    ticketId: r[AbsenceDecisionsCols.ticketId] as String?,
    contactId: (r[AbsenceDecisionsCols.contactId] as String?) ?? '',
    kind: AbsenceChoiceKind.fromValue(r[AbsenceDecisionsCols.kind]),
    substituteDoctorId: r[AbsenceDecisionsCols.substituteDoctorId] as String?,
    newAppointmentId: r[AbsenceDecisionsCols.newAppointmentId] as String?,
    newDoctorId: r[AbsenceDecisionsCols.newDoctorId] as String?,
    newDate: _day(r[AbsenceDecisionsCols.newDate]),
    newStartsMin: _int(r[AbsenceDecisionsCols.newStartsMin]),
    newPeriodId: r[AbsenceDecisionsCols.newPeriodId] as String?,
    newBookingNo: _int(r[AbsenceDecisionsCols.newBookingNo]),
    oldPriceMinor: _int(r[AbsenceDecisionsCols.oldPriceMinor]),
    newPriceMinor: _int(r[AbsenceDecisionsCols.newPriceMinor]),
    wasDoctorId: r[AbsenceDecisionsCols.wasDoctorId] as String?,
    wasDate: _day(r[AbsenceDecisionsCols.wasDate]),
    wasStartsMin: _int(r[AbsenceDecisionsCols.wasStartsMin]),
    wasStatus: r[AbsenceDecisionsCols.wasStatus] as String?,
    note: r[AbsenceDecisionsCols.note] as String?,
    reversesId: r[AbsenceDecisionsCols.reversesId] as String?,
    round: _int(r[AbsenceDecisionsCols.round]) ?? 0,
    decidedAt: DateTime.tryParse((r[AbsenceDecisionsCols.decidedAt] as String?) ?? ''),
  );

  /// The row to insert (the id included; the database adds the stamps).
  static DbRow toRow(AbsenceDecision d, {required String decidedBy, required String decidedAt}) =>
      <String, Object?>{
        CommonCols.id: d.id,
        AbsenceDecisionsCols.absenceId: d.absenceId,
        AbsenceDecisionsCols.branchId: d.branchId,
        AbsenceDecisionsCols.appointmentId: d.appointmentId,
        AbsenceDecisionsCols.ticketId: d.ticketId,
        AbsenceDecisionsCols.contactId: d.contactId,
        AbsenceDecisionsCols.kind: d.kind.value,
        AbsenceDecisionsCols.substituteDoctorId: d.substituteDoctorId,
        AbsenceDecisionsCols.newAppointmentId: d.newAppointmentId,
        AbsenceDecisionsCols.newDoctorId: d.newDoctorId,
        AbsenceDecisionsCols.newDate: d.newDate,
        AbsenceDecisionsCols.newStartsMin: d.newStartsMin,
        AbsenceDecisionsCols.newPeriodId: d.newPeriodId,
        AbsenceDecisionsCols.newBookingNo: d.newBookingNo,
        AbsenceDecisionsCols.oldPriceMinor: d.oldPriceMinor,
        AbsenceDecisionsCols.newPriceMinor: d.newPriceMinor,
        AbsenceDecisionsCols.wasDoctorId: d.wasDoctorId,
        AbsenceDecisionsCols.wasDate: d.wasDate,
        AbsenceDecisionsCols.wasStartsMin: d.wasStartsMin,
        AbsenceDecisionsCols.wasStatus: d.wasStatus,
        AbsenceDecisionsCols.note: d.note,
        AbsenceDecisionsCols.reversesId: d.reversesId,
        AbsenceDecisionsCols.round: d.round,
        AbsenceDecisionsCols.decidedBy: decidedBy,
        AbsenceDecisionsCols.decidedAt: decidedAt,
      };

  static int? _int(Object? v) => (v as num?)?.toInt();

  static String? _day(Object? v) => v is String && v.isNotEmpty ? v.split('T').first : null;
}
