import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/doctors_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// The call bar's words for a ticket: the patient's gender and birth date, the doctor's name and
/// title, and the doctor's room today (the same room the Desk card shows: the day's first period).
class LocalCallInfoDatasource {
  const LocalCallInfoDatasource({required this.db});

  final AppDatabase db;

  static const String _sql =
      '''
SELECT c.${ContactsCols.fullName} AS full_name, c.${ContactsCols.gender} AS gender,
       c.${ContactsCols.birthDate} AS birth_date, c.${ContactsCols.spokenName} AS spoken,
       d.${DoctorsCols.title} AS doctor_title, d.${DoctorsCols.name} AS doctor_name,
       d.${DoctorsCols.spokenName} AS doctor_spoken, d.${DoctorsCols.gender} AS doctor_gender,
       (SELECT p.${DoctorPeriodsCols.room} FROM ${Tables.doctorPeriods} p
         WHERE p.${DoctorPeriodsCols.doctorId} = ? AND p.${DoctorPeriodsCols.branchId} = ?
           AND p.${DoctorPeriodsCols.weekday} = ? AND p.deleted_at IS NULL
         ORDER BY p.${DoctorPeriodsCols.starts} LIMIT 1) AS room
FROM (SELECT 1) one
LEFT JOIN ${Tables.contacts} c ON c.id = ?
LEFT JOIN ${Tables.doctors} d ON d.id = ?
''';

  Future<CallInfo> load(TicketEntity t) async {
    final DateTime? day = DateTime.tryParse(t.date);
    final DbRow? r = await db.getOptional(_sql, <Object?>[
      t.doctorId,
      t.branchId,
      day?.weekday ?? 0,
      t.contactId,
      t.doctorId,
    ]);
    final String title = (r?['doctor_title'] as String? ?? '').trim();
    final String doctor = (r?['doctor_name'] as String? ?? '').trim();
    final String? room = (r?['room'] as String?)?.trim();
    final String spoken = (r?['spoken'] as String? ?? '').trim();
    final String doctorSpoken = (r?['doctor_spoken'] as String? ?? '').trim();
    return CallInfo(
      ticketId: t.id,
      ticketNo: t.ticketNo,
      doctorId: t.doctorId,
      patientName: (r?['full_name'] as String? ?? t.patientName ?? '').trim(),
      doctorName: title.isEmpty ? doctor : '$title $doctor',
      gender: PatientGender.fromValue(r?['gender'] as String?),
      birthDate: DateTime.tryParse(r?['birth_date'] as String? ?? ''),
      room: room == null || room.isEmpty ? null : room,
      patientSpoken: spoken.isEmpty ? null : spoken,
      doctorSpoken: doctorSpoken.isEmpty
          ? null
          : (title.isEmpty ? doctorSpoken : '$title $doctorSpoken'),
      doctorGender: PatientGender.fromValue(r?['doctor_gender'] as String?),
    );
  }
}
