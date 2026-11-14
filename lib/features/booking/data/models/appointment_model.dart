import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/region/booking_settings.dart';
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
    );
  }

  static String day(DateTime d) => ScheduleModel.formatDate(d);
}

abstract class BookingSettingsModel {
  static BookingSettings fromRow(DbRow r, BookingSettings fallback) =>
      BookingSettings.fromMap(<String, dynamic>{
        DoctorBookingSettingsCols.mode: r[DoctorBookingSettingsCols.mode],
        DoctorBookingSettingsCols.queueRule: r[DoctorBookingSettingsCols.queueRule],
        DoctorBookingSettingsCols.defaultMinutes: r[DoctorBookingSettingsCols.defaultMinutes],
        DoctorBookingSettingsCols.maxPerPeriod: r[DoctorBookingSettingsCols.maxPerPeriod],
        DoctorBookingSettingsCols.allowOver: r[DoctorBookingSettingsCols.allowOver],
        DoctorBookingSettingsCols.lateAfterMin: r[DoctorBookingSettingsCols.lateAfterMin],
        DoctorBookingSettingsCols.followUpDays: r[DoctorBookingSettingsCols.followUpDays],
        DoctorBookingSettingsCols.followUpMode: r[DoctorBookingSettingsCols.followUpMode],
        DoctorBookingSettingsCols.followUpFee: r[DoctorBookingSettingsCols.followUpFee],
        DoctorBookingSettingsCols.followUpMaxFree: r[DoctorBookingSettingsCols.followUpMaxFree],
      }, fallback: fallback);

  static DbRow toRow(String doctorId, BookingSettings s) => <String, Object?>{
    DoctorBookingSettingsCols.doctorId: doctorId,
    DoctorBookingSettingsCols.mode: s.mode.value,
    DoctorBookingSettingsCols.queueRule: s.queueRule.value,
    DoctorBookingSettingsCols.defaultMinutes: s.defaultMinutes,
    DoctorBookingSettingsCols.maxPerPeriod: s.maxPerPeriod,
    DoctorBookingSettingsCols.allowOver: s.allowOver ? 1 : 0,
    DoctorBookingSettingsCols.lateAfterMin: s.lateAfterMin,
    DoctorBookingSettingsCols.followUpDays: s.followUpDays,
    DoctorBookingSettingsCols.followUpMode: s.followUpMode,
    DoctorBookingSettingsCols.followUpFee: s.followUpMode == null ? null : s.followUpFee,
    DoctorBookingSettingsCols.followUpMaxFree: s.followUpMode == null ? null : s.followUpMaxFree,
  };
}
