import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/absence_cols.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';

abstract class AppointmentModel {
  static AppointmentEntity fromRow(DbRow r) {
    final String? starts = r[AppointmentsCols.starts] as String?;
    final String? ends = r[AppointmentsCols.ends] as String?;
    return AppointmentEntity(
      id: r['id']! as String,
      branchId: r[AppointmentsCols.branchId]! as String,
      doctorId: r[AppointmentsCols.doctorId]! as String,
      contactId: r[AppointmentsCols.contactId]! as String,
      itemId: r[AppointmentsCols.itemId] as String?,
      kind: AppointmentKind.fromValue(r[AppointmentsCols.kind]),
      source: AppointmentSource.fromValue(r[AppointmentsCols.source]),
      date: r[AppointmentsCols.date]! as String,
      startsMin: starts == null ? null : PeriodModel.parseClock(starts),
      endsMin: ends == null ? null : PeriodModel.parseClock(ends),
      status: AppointmentStatus.fromValue(r[AppointmentsCols.status]),
      cancelReasonCode: r[AppointmentsCols.cancelReasonCode] as String?,
      cancelReasonText: r[AppointmentsCols.cancelReasonText] as String?,
      confirmState: ConfirmState.fromValue(r[AppointmentsCols.confirmState]),
      notes: r[AppointmentsCols.notes] as String?,
      deviceId: r['device_id'] as String?,
      patientName: r['patient_name'] as String?,
      patientPhone: r['patient_phone'] as String?,
      doctorName: r['doctor_name'] as String?,
      serviceName: r['service_name'] as String?,
      bookingMode: AppointmentBookingMode.fromValue(r[AppointmentsCols.bookingMode]),
      periodId: r[AppointmentsCols.periodId] as String?,
      bookingNo: (r[AppointmentsCols.bookingNo] as num?)?.toInt(),
      policySnapshot: _snapshot(r[AppointmentsCols.policySnapshot]),
      isExtra: _flag(r[AppointmentsCols.isExtra]),
      extraReasonCode: r[AppointmentsCols.extraReasonCode] as String?,
      extraReasonText: r[AppointmentsCols.extraReasonText] as String?,
      extraBy: r[AppointmentsCols.extraBy] as String?,
      extraApprovedBy: r[AppointmentsCols.extraApprovedBy] as String?,
      extraApprovalId: r[AppointmentsCols.extraApprovalId] as String?,
      periodStartsMin: r['period_starts'] is String
          ? PeriodModel.parseClock(r['period_starts']! as String)
          : null,
      coveredForDoctorId: r[CoveredForCols.coveredForDoctorId] as String?,
      coveredForName: r['covered_for_name'] as String?,
      holdCounts: HoldCounts.fromValue(r[AppointmentsCols.holdCounts]),
      holdExpiresAt: r[AppointmentsCols.holdExpiresAt] as String?,
    );
  }

  static bool _flag(Object? v) => v == 1 || v == true;

  static Map<String, Object?>? _snapshot(Object? v) {
    if (v is! String || v.isEmpty) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(v);
      return decoded is Map ? decoded.cast<String, Object?>() : null;
    } on FormatException {
      return null;
    }
  }

  static String day(DateTime d) => ScheduleModel.formatDate(d);
}
