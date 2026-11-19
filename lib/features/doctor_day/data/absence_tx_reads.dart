import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/booking/data/datasources/booking_sql.dart';
import 'package:synapse/features/booking/data/models/appointment_model.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctor_day/data/absence_sql.dart';
import 'package:synapse/features/doctor_day/data/models/absence_decision_model.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/queue/data/datasources/queue_sql.dart';
import 'package:synapse/features/queue/data/models/ticket_model.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// The rows a choice reads inside its transaction: the booking's decisions, the booking as it is
/// now and its ticket.
abstract final class AbsenceTxReads {
  static Future<List<AbsenceDecision>> decisionsOf(
    DbTransaction tx,
    String absenceId,
    String appointmentId,
  ) async => (await tx.getAll(AbsenceSql.decisionsOfBooking, <Object?>[
    absenceId,
    appointmentId,
  ])).map(AbsenceDecisionModel.fromRow).toList();

  static Future<AppointmentEntity> appointment(DbTransaction tx, String id) async {
    final DbRow? r = await tx.getOptional(BookingSql.byIds('?'), <Object?>[id]);
    if (r == null) {
      throw const NotFoundFailure();
    }
    return AppointmentModel.fromRow(r);
  }

  static Future<TicketEntity?> ticket(DbTransaction tx, String appointmentId) async {
    final DbRow? id = await tx.getOptional(AbsenceSql.ticketOf, <Object?>[appointmentId]);
    if (id == null) {
      return null;
    }
    final DbRow? r = await tx.getOptional(QueueSql.ticket, <Object?>[id['id']]);
    return r == null ? null : TicketModel.fromRow(r);
  }
}
