import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/lead_growth.dart';
import 'package:synapse/core/db/tables.dart';

/// A website request that holds a place (specs/024 FR-034a) is answered by closing its `web_request` task as
/// `booked` or `declined` (works offline). On the server the task's trigger settles the hold
/// (`_site_hold_settle`: status, audit, lead → patient on confirm). Here the same change is made at once so the
/// calendar, the patient page and the Desk follow; the connector does not send this echo (the server makes it).
abstract final class RequestHold {
  /// The open `web_request` task that names a held appointment (`[appointmentId]`).
  static const String openTask =
      'SELECT ${CommonCols.id} AS id FROM ${Tables.flowTasks} '
      "WHERE ${FlowTasksCols.kind} = 'web_request' AND ${FlowTasksCols.status} = 'open' "
      "AND ${CommonCols.deletedAt} IS NULL AND json_extract(${FlowTasksCols.data}, '\$.appointment_id') = ? "
      'LIMIT 1';

  /// The held appointment a `web_request` task names, when it is still waiting (`[taskId]`).
  static const String heldOfTask =
      'SELECT a.${CommonCols.id} AS id, a.${AppointmentsCols.contactId} AS contact_id '
      'FROM ${Tables.flowTasks} t JOIN ${Tables.appointments} a '
      "ON a.${CommonCols.id} = json_extract(t.${FlowTasksCols.data}, '\$.appointment_id') "
      "WHERE t.${CommonCols.id} = ? AND a.${AppointmentsCols.status} = '${ApptStates.requested}' "
      'AND a.${CommonCols.deletedAt} IS NULL';

  /// The local echo of the server's settle for the task [taskId] closed as [booked] (else declined, with
  /// [reason]). Does nothing when the task names no waiting hold.
  static Future<void> settleOfTask(
    DbTransaction tx, {
    required String taskId,
    required bool booked,
    String? reason,
    required DateTime now,
  }) async {
    final DbRow? h = await tx.getOptional(heldOfTask, <Object?>[taskId]);
    if (h == null) {
      return;
    }
    await tx.update(Tables.appointments, h['id']! as String, <String, Object?>{
      AppointmentsCols.status: booked ? 'booked' : 'cancelled',
      AppointmentsCols.holdExpiresAt: null,
      if (!booked) AppointmentsCols.cancelReasonCode: ApptStates.declined,
      if (!booked) AppointmentsCols.cancelReasonText: reason,
    });
    final String? contactId = h['contact_id'] as String?;
    if (booked && contactId != null) {
      await LeadGrowth.booked(tx, contactId, now);
    }
  }

  /// The columns of the echo (with the stamps), for the connector: an appointments patch made of these only,
  /// in a transaction that closes a `web_request` task as booked or declined, is not sent.
  static const Set<String> echoKeys = <String>{
    AppointmentsCols.status,
    AppointmentsCols.holdExpiresAt,
    AppointmentsCols.cancelReasonCode,
    AppointmentsCols.cancelReasonText,
  };
}
