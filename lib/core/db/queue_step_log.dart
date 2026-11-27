import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/absence_cols.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// The day's steps of a queue ticket, kept so the last one can be undone at any time today (queue
/// flow review, point 3). Every step writes one insert-only `queue_moves` row with what the ticket
/// (and its booking) was before it: `snapshot = {"from": {...}, "to": "<status after>"}`. A
/// correction puts `from` back and writes a `step_undone` row naming the step (`undoes`).
///
/// Shared by the queue's room writer and the doctor's day (moving a patient to another doctor), so
/// it lives in core like [ArrivalHooks]. It works offline: the rows sync like any other.
abstract class QueueStepLog {
  /// The ticket's own columns a step changes; a correction writes them back as they were.
  static const List<String> snapCols = <String>[
    QueueTicketsCols.status,
    QueueTicketsCols.calledAt,
    QueueTicketsCols.inRoomAt,
    QueueTicketsCols.doneAt,
    QueueTicketsCols.dueKey,
    QueueTicketsCols.pinned,
    QueueTicketsCols.doctorId,
    QueueTicketsCols.bookingNo,
    QueueTicketsCols.missCount,
    // specs/011 US5: a substitute covering a waiting patient; undone together with the doctor.
    CoveredForCols.coveredForDoctorId,
  ];

  /// One ticket with its booking's status, doctor and period (`[ticketId]`).
  static const String ticketById =
      'SELECT t.id, t.status, t.appointment_id, t.contact_id, t.doctor_id, t.date, t.ticket_no, '
      't.called_at, t.in_room_at, t.done_at, t.due_key, t.pinned, t.booking_no, t.miss_count, '
      't.covered_for_doctor_id, a.status AS appt_status, a.doctor_id AS appt_doctor_id, '
      'a.period_id AS appt_period_id, a.covered_for_doctor_id AS appt_covered_for '
      'FROM ${Tables.queueTickets} t LEFT JOIN ${Tables.appointments} a ON a.id = t.appointment_id '
      'WHERE t.id = ?';

  /// A ticket's step rows, oldest first (`[ticketId]`).
  static const String stepsOf =
      'SELECT id, ticket_id, action, moved_by, at, reason_code, reason_text, snapshot, undoes '
      'FROM ${Tables.queueMoves} WHERE ticket_id = ? ORDER BY at, created_at';

  /// What a ticket (and its booking) is now, to put back later.
  static Map<String, Object?> snapshot(DbRow r) => <String, Object?>{
    for (final String c in snapCols) c: r[c],
    'appt_status': r['appt_status'],
    'appt_doctor_id': r['appt_doctor_id'],
    'appt_period_id': r['appt_period_id'],
    'appt_covered_for': r['appt_covered_for'],
  };

  /// Puts back the columns [from] holds (a [snapshot], or part of one) on ticket [id].
  static Future<void> restore(
    DbTransaction tx,
    String id,
    String appointmentId,
    Map<String, Object?> from,
  ) async {
    await tx.update(Tables.queueTickets, id, <String, Object?>{
      for (final String c in snapCols)
        // A ticket from before misses were counted has none: zero (the server column is not null).
        if (from.containsKey(c)) c: c == QueueTicketsCols.missCount ? (from[c] ?? 0) : from[c],
      // Lets the server accept a ticket leaving done or left.
      QueueTicketsCols.undoOf: id,
    });
    // Only what differs: a booking's doctor needs appointments.manage on the server, its status
    // only queue.manage.
    final DbRow? now = await tx.getOptional(
      'SELECT status, doctor_id, period_id, covered_for_doctor_id FROM ${Tables.appointments} '
      'WHERE id = ?',
      <Object?>[appointmentId],
    );
    final bool otherDoctor =
        from['appt_doctor_id'] != null && from['appt_doctor_id'] != now?['doctor_id'];
    final Map<String, Object?> appt = <String, Object?>{
      if (from['appt_status'] != null && from['appt_status'] != now?['status'])
        AppointmentsCols.status: from['appt_status'],
      if (otherDoctor) AppointmentsCols.doctorId: from['appt_doctor_id'],
      if (otherDoctor) AppointmentsCols.periodId: from['appt_period_id'],
      // Older steps have no cover to put back (the key is missing).
      if (otherDoctor && from.containsKey('appt_covered_for'))
        CoveredForCols.coveredForDoctorId: from['appt_covered_for'],
    };
    if (appt.isNotEmpty) {
      await tx.update(Tables.appointments, appointmentId, appt);
    }
  }

  /// Writes the step row of ticket [before] (read with [ticketById] before the step), after the
  /// ticket was changed in the same transaction: [action] took it to [to]. Returns the row id.
  static Future<String> write(
    DbTransaction tx, {
    required DbRow before,
    required String action,
    required String to,
    required String at,
    String? undoes,
    String? reasonCode,
    String? reasonText,
    double? toKey,
    String? actionId,
    String? undoesAction,
    Map<String, Object?> extra = const <String, Object?>{},
  }) async {
    final String id = before['id']! as String;
    // The member who changed the ticket in this transaction (the stamp), as the server requires.
    final DbRow? who = await tx.getOptional(
      'SELECT updated_by FROM ${Tables.queueTickets} WHERE id = ?',
      <Object?>[id],
    );
    return tx.insert(Tables.queueMoves, <String, Object?>{
      QueueMovesCols.ticketId: id,
      QueueMovesCols.appointmentId: before['appointment_id'],
      QueueMovesCols.action: action,
      QueueMovesCols.fromKey: before[QueueTicketsCols.dueKey],
      QueueMovesCols.toKey: toKey ?? before[QueueTicketsCols.dueKey],
      QueueMovesCols.reasonCode: reasonCode,
      QueueMovesCols.reasonText: reasonText,
      QueueMovesCols.movedBy: who?['updated_by'],
      QueueMovesCols.at: at,
      QueueMovesCols.snapshot: jsonEncode(<String, Object?>{
        'from': snapshot(before),
        'to': to,
        ...extra,
      }),
      QueueMovesCols.undoes: undoes,
      QueueMovesCols.actionId: actionId,
      QueueMovesCols.undoesAction: undoesAction,
    });
  }
}
