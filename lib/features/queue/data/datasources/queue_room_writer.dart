import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/room_signals_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';

/// The only place that calls patients and moves them in and out of the room (Desk "Next" /
/// "Went in" / "Out", the Queue tab and the room screen, and their 5-second Undo). Each change is
/// one transaction that re-checks the stored stages first (compare-and-set), so two PCs never put
/// two patients in one room or finish the same patient twice. The rules are in [QueueSteps].
class QueueRoomWriter {
  const QueueRoomWriter({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  /// The ticket's own columns a step changes; Undo writes them back as they were.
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
  ];

  static const String ticketById =
      'SELECT t.id, t.status, t.appointment_id, t.contact_id, t.doctor_id, t.date, t.ticket_no, '
      't.called_at, t.in_room_at, t.done_at, t.due_key, t.pinned, t.booking_no, t.miss_count, '
      'a.status AS appt_status, a.doctor_id AS appt_doctor_id, a.period_id AS appt_period_id '
      'FROM ${Tables.queueTickets} t LEFT JOIN ${Tables.appointments} a ON a.id = t.appointment_id '
      'WHERE t.id = ?';

  String get _stamp => clock.now().toUtc().toIso8601String();

  /// What a ticket (and its booking) is now, to put back later.
  static Map<String, Object?> snapshot(DbRow r) => <String, Object?>{
    for (final String c in snapCols) c: r[c],
    'appt_status': r['appt_status'],
    'appt_doctor_id': r['appt_doctor_id'],
    'appt_period_id': r['appt_period_id'],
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
        if (from.containsKey(c)) c: from[c],
      // Lets the server accept a ticket leaving done or left.
      QueueTicketsCols.undoOf: id,
    });
    // Only what differs: a booking's doctor needs appointments.manage on the server, its status
    // only queue.manage.
    final DbRow? now = await tx.getOptional(
      'SELECT status, doctor_id, period_id FROM ${Tables.appointments} WHERE id = ?',
      <Object?>[appointmentId],
    );
    final bool otherDoctor =
        from['appt_doctor_id'] != null && from['appt_doctor_id'] != now?['doctor_id'];
    final Map<String, Object?> appt = <String, Object?>{
      if (from['appt_status'] != null && from['appt_status'] != now?['status'])
        AppointmentsCols.status: from['appt_status'],
      if (otherDoctor) AppointmentsCols.doctorId: from['appt_doctor_id'],
      if (otherDoctor) AppointmentsCols.periodId: from['appt_period_id'],
    };
    if (appt.isNotEmpty) {
      await tx.update(Tables.appointments, appointmentId, appt);
    }
  }

  /// Applies a "Next" / "Went in" / "Out" plan.
  Future<NextInResult> apply(NextInPlan plan) {
    if (plan.mismatch) {
      return Future<NextInResult>.value(const Changed());
    }
    if (plan.isEmpty) {
      return Future<NextInResult>.value(const QueueEmpty());
    }
    return db.writeTransaction((DbTransaction tx) async {
      final String date = (plan.incoming ?? plan.outgoing ?? plan.assumed)!.date;
      if (await _inRoomId(tx, plan.doctorId, date) != plan.expectedInRoomTicketId) {
        return const Changed();
      }
      DbRow? incoming;
      if (plan.incoming != null) {
        incoming = await tx.getOptional(ticketById, <Object?>[plan.incoming!.id]);
        final TicketStatus? s = incoming == null
            ? null
            : TicketStatus.fromValue(incoming['status']);
        final bool ok =
            s != null &&
            incoming!['doctor_id'] == plan.doctorId &&
            (plan.call
                ? (s == TicketStatus.waiting || s == TicketStatus.called)
                : QueueSteps.allowed(s, QueueStep.sendIn));
        if (!ok) {
          return const Changed();
        }
      }
      DbRow? assumed;
      if (plan.assumed != null) {
        assumed = await tx.getOptional(ticketById, <Object?>[plan.assumed!.id]);
        if (assumed == null || assumed['status'] != TicketStatus.called.value) {
          return const Changed();
        }
      }
      final String at = _stamp;
      final List<Map<String, Object?>> back = <Map<String, Object?>>[];
      if (plan.outgoing != null) {
        final DbRow? outgoing = await tx.getOptional(ticketById, <Object?>[plan.outgoing!.id]);
        back.add(_back(outgoing!, TicketStatus.done));
        await _finish(tx, outgoing, at);
      }
      if (assumed != null) {
        back.add(_back(assumed, TicketStatus.done));
        // Nobody confirmed, and "Next" was pressed again: the patient went in when called.
        await _finish(tx, assumed, at, inRoomAt: (assumed['called_at'] as String?) ?? at);
      }
      List<Map<String, Object?>> signals = const <Map<String, Object?>>[];
      if (incoming != null) {
        back.add(_back(incoming, plan.call ? TicketStatus.called : TicketStatus.inRoom));
        if (plan.call) {
          await _call(tx, incoming, at);
        } else {
          await _enter(tx, incoming, at);
        }
        // The doctor's "ready" is answered: the next patient is called or goes in.
        signals = await _clearSignals(tx, plan.doctorId, date, at);
      }
      return Done(_token(at: at, back: back, signals: signals));
    });
  }

  /// "Out": the patient in the room is done and nobody goes in. [Changed] when
  /// [expectedTicketId] is no longer the one inside.
  Future<NextInResult> out(String doctorId, String expectedTicketId) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(ticketById, <Object?>[expectedTicketId]);
      if (row == null ||
          row['doctor_id'] != doctorId ||
          !QueueSteps.allowed(TicketStatus.fromValue(row['status']), QueueStep.out)) {
        return const Changed();
      }
      final String at = _stamp;
      final Map<String, Object?> back = _back(row, TicketStatus.done);
      await _finish(tx, row, at);
      return Done(_token(at: at, back: <Map<String, Object?>>[back]));
    });
  }

  /// "Left": the patient went home before going in; the booking counts as "did not come".
  Future<NextInResult> left(String ticketId) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(ticketById, <Object?>[ticketId]);
      if (row == null ||
          !QueueSteps.allowed(TicketStatus.fromValue(row['status']), QueueStep.left)) {
        return const Changed();
      }
      final String at = _stamp;
      final Map<String, Object?> back = _back(row, TicketStatus.left);
      await markLeft(tx, row, at);
      return Done(_token(at: at, back: <Map<String, Object?>>[back]));
    });
  }

  /// "Not here ✗" for the called patient [ticketId]: back in the line at [placeKey] (pinned there),
  /// or, with [placeKey] null, marked left; the day's miss count goes up. Then [callNext] (if any)
  /// calls the next patient, all in one transaction. [Changed] when the patient is no longer called.
  Future<NextInResult> notHere({
    required String ticketId,
    required double? placeKey,
    required String movedBy,
    NextInPlan? callNext,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(ticketById, <Object?>[ticketId]);
      if (row == null || row['status'] != TicketStatus.called.value) {
        return const Changed();
      }
      final String at = _stamp;
      final int misses = ((row[QueueTicketsCols.missCount] as num?)?.toInt() ?? 0) + 1;
      final List<Map<String, Object?>> back = <Map<String, Object?>>[
        _back(row, placeKey == null ? TicketStatus.left : TicketStatus.waiting),
      ];
      if (placeKey == null) {
        await markLeft(tx, row, at);
        await tx.update(Tables.queueTickets, ticketId, <String, Object?>{
          QueueTicketsCols.missCount: misses,
        });
      } else {
        await tx.update(Tables.queueTickets, ticketId, <String, Object?>{
          QueueTicketsCols.status: TicketStatus.waiting.value,
          QueueTicketsCols.calledAt: null,
          QueueTicketsCols.dueKey: placeKey,
          QueueTicketsCols.pinned: 1,
          QueueTicketsCols.missCount: misses,
        });
      }
      await tx.insert(Tables.queueMoves, <String, Object?>{
        QueueMovesCols.ticketId: ticketId,
        QueueMovesCols.appointmentId: row['appointment_id'],
        QueueMovesCols.action: 'called_later',
        QueueMovesCols.fromKey: row[QueueTicketsCols.dueKey],
        QueueMovesCols.toKey: placeKey ?? row[QueueTicketsCols.dueKey],
        QueueMovesCols.movedBy: movedBy,
        QueueMovesCols.at: at,
      });
      List<Map<String, Object?>> signals = const <Map<String, Object?>>[];
      final TicketEntity? next = callNext?.incoming;
      if (next != null && next.id != ticketId) {
        final DbRow? n = await tx.getOptional(ticketById, <Object?>[next.id]);
        final TicketStatus? s = n == null ? null : TicketStatus.fromValue(n['status']);
        if (n != null &&
            n['doctor_id'] == row['doctor_id'] &&
            (s == TicketStatus.waiting || s == TicketStatus.called)) {
          back.add(_back(n, TicketStatus.called));
          await _call(tx, n, at);
          signals = await _clearSignals(
            tx,
            row['doctor_id']! as String,
            row['date']! as String,
            at,
          );
        }
      }
      return Done(_token(at: at, back: back, signals: signals));
    });
  }

  /// Writes "left" for [row] inside a transaction (also used by "Not here" → "Mark as left").
  static Future<void> markLeft(DbTransaction tx, DbRow row, String at) async {
    await tx.update(Tables.queueTickets, row['id']! as String, <String, Object?>{
      QueueTicketsCols.status: TicketStatus.left.value,
      QueueTicketsCols.doneAt: at,
    });
    // Needs appointments.manage on the server; the receptionist role has it.
    await tx.update(Tables.appointments, row['appointment_id']! as String, <String, Object?>{
      AppointmentsCols.status: AppointmentStatus.noShow.value,
    });
    await tx.insertEvent(contactId: row['contact_id']! as String, typeKey: 'patient_left');
  }

  /// Reverses a [Done] token within [QueueSteps.undoWindow]. False (and nothing written) when it
  /// is too late or a ticket was changed again meanwhile.
  Future<bool> undo(String token) async {
    final Map<String, Object?> t = (jsonDecode(token) as Map<String, Object?>);
    final DateTime at = DateTime.parse(t['at']! as String);
    if (clock.now().toUtc().difference(at) > QueueSteps.undoWindow) {
      return false;
    }
    final List<Map<String, Object?>> back = <Map<String, Object?>>[
      for (final Object? b in (t['back'] as List<Object?>?) ?? const <Object?>[])
        (b! as Map<Object?, Object?>).cast<String, Object?>(),
    ];
    return db.writeTransaction((DbTransaction tx) async {
      for (final Map<String, Object?> b in back) {
        final DbRow? r = await tx.getOptional(ticketById, <Object?>[b['id']]);
        if (r == null || r['status'] != b['expect']) {
          return false;
        }
      }
      for (final Map<String, Object?> b in back) {
        await restore(
          tx,
          b['id']! as String,
          b['appointment_id']! as String,
          (b['from']! as Map<Object?, Object?>).cast<String, Object?>(),
        );
      }
      // The doctor's ready signal comes back as it was before the patient was called.
      for (final Object? s in (t['signals'] as List<Object?>?) ?? const <Object?>[]) {
        final Map<String, Object?> m = (s! as Map<Object?, Object?>).cast<String, Object?>();
        await tx.update(Tables.roomSignals, m['id']! as String, <String, Object?>{
          RoomSignalsCols.clearedAt: m['clearedAt'],
        });
      }
      return true;
    });
  }

  /// One ticket's way back: the stage it must still be in, and what it was before.
  static Map<String, Object?> _back(DbRow r, TicketStatus expect) => <String, Object?>{
    'id': r['id'],
    'appointment_id': r['appointment_id'],
    'expect': expect.value,
    'from': snapshot(r),
  };

  static String _token({
    required String at,
    required List<Map<String, Object?>> back,
    List<Map<String, Object?>> signals = const <Map<String, Object?>>[],
  }) => jsonEncode(<String, Object?>{'back': back, 'signals': signals, 'at': at});

  Future<String?> _inRoomId(DbTransaction tx, String doctorId, String date) async {
    final List<DbRow> rows = await tx.getAll(
      'SELECT id FROM ${Tables.queueTickets} '
      "WHERE doctor_id = ? AND date = ? AND status = 'in_room' AND deleted_at IS NULL",
      <Object?>[doctorId, date],
    );
    return rows.isEmpty ? null : rows.first['id'] as String;
  }

  Future<void> _finish(DbTransaction tx, DbRow t, String at, {String? inRoomAt}) async {
    await tx.update(Tables.queueTickets, t['id']! as String, <String, Object?>{
      QueueTicketsCols.status: TicketStatus.done.value,
      QueueTicketsCols.doneAt: at,
      QueueTicketsCols.inRoomAt: ?inRoomAt,
    });
    await tx.update(Tables.appointments, t['appointment_id']! as String, <String, Object?>{
      AppointmentsCols.status: AppointmentStatus.done.value,
    });
    await tx.insertEvent(contactId: t['contact_id']! as String, typeKey: 'patient_done');
  }

  Future<void> _call(DbTransaction tx, DbRow t, String at) async {
    await tx.update(Tables.queueTickets, t['id']! as String, <String, Object?>{
      QueueTicketsCols.status: TicketStatus.called.value,
      QueueTicketsCols.calledAt: at,
    });
    await tx.insertEvent(
      contactId: t['contact_id']! as String,
      typeKey: 'patient_called',
      data: <String, Object?>{'ticket_no': t['ticket_no']},
    );
  }

  Future<void> _enter(DbTransaction tx, DbRow t, String at) async {
    await tx.update(Tables.queueTickets, t['id']! as String, <String, Object?>{
      QueueTicketsCols.status: TicketStatus.inRoom.value,
      QueueTicketsCols.inRoomAt: at,
    });
    await tx.update(Tables.appointments, t['appointment_id']! as String, <String, Object?>{
      AppointmentsCols.status: AppointmentStatus.inRoom.value,
    });
    await tx.insertEvent(contactId: t['contact_id']! as String, typeKey: 'patient_in_room');
  }

  /// Turns off the doctor's ready signal; returns what it was, for Undo.
  Future<List<Map<String, Object?>>> _clearSignals(
    DbTransaction tx,
    String doctorId,
    String date,
    String at,
  ) async {
    final List<DbRow> rows = await tx.getAll(
      'SELECT id, ready_at, cleared_at FROM ${Tables.roomSignals} '
      'WHERE doctor_id = ? AND date = ? AND deleted_at IS NULL',
      <Object?>[doctorId, date],
    );
    final List<Map<String, Object?>> was = <Map<String, Object?>>[];
    for (final DbRow r in rows) {
      final String? ready = r[RoomSignalsCols.readyAt] as String?;
      final String? cleared = r[RoomSignalsCols.clearedAt] as String?;
      final bool on = ready != null && (cleared == null || cleared.compareTo(ready) < 0);
      if (!on) {
        continue;
      }
      was.add(<String, Object?>{'id': r['id'], 'clearedAt': cleared});
      await tx.update(Tables.roomSignals, r['id']! as String, <String, Object?>{
        RoomSignalsCols.clearedAt: at,
      });
    }
    return was;
  }
}
