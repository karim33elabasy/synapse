import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/room_signals_cols.dart';
import 'package:synapse/core/db/queue_step_log.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:uuid/uuid.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctor_pay/data/shift_auto_mark.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/entities/undo_outcome.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';

/// The only place that calls patients and moves them in and out of the room (Desk "Next" /
/// "Went in" / "Out", the Queue tab and the room screen, and their 5-second Undo). Each change is
/// one transaction that re-checks the stored stages first (compare-and-set), so two PCs never put
/// two patients in one room or finish the same patient twice. The rules are in [QueueSteps].
class QueueRoomWriter {
  const QueueRoomWriter({required this.db, required this.clock, this.identity});

  final AppDatabase db;
  final ClockService clock;

  /// Who acts, for the audit row of an Undo (review E, B7). Null in tests that do not check it.
  final CurrentIdentity? identity;

  static const String ticketById = QueueStepLog.ticketById;

  static const Uuid _uuid = Uuid();

  String get _stamp => clock.now().toUtc().toIso8601String();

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
      final String action = _uuid.v4();
      final List<Map<String, Object?>> back = <Map<String, Object?>>[];
      if (plan.outgoing != null) {
        final DbRow? outgoing = await tx.getOptional(ticketById, <Object?>[plan.outgoing!.id]);
        await _finish(tx, outgoing!, at);
        back.add(
          await _logged(tx, outgoing, QueueMoveAction.done, TicketStatus.done, at, action: action),
        );
      }
      if (assumed != null) {
        // Nobody confirmed, and "Next" was pressed again: the patient went in when called.
        await _finish(tx, assumed, at, inRoomAt: (assumed['called_at'] as String?) ?? at);
        back.add(
          await _logged(tx, assumed, QueueMoveAction.done, TicketStatus.done, at, action: action),
        );
      }
      List<Map<String, Object?>> signals = const <Map<String, Object?>>[];
      if (incoming != null) {
        // The doctor's "ready" is answered: the next patient is called or goes in. Kept with the
        // step row so an undo read back from the history can turn it on again.
        signals = await _clearSignals(tx, plan.doctorId, date, at);
        if (plan.call) {
          await _call(tx, incoming, at);
          back.add(
            await _logged(
              tx,
              incoming,
              QueueMoveAction.called,
              TicketStatus.called,
              at,
              action: action,
              signals: signals,
            ),
          );
        } else {
          await _enter(tx, incoming, at);
          back.add(
            await _logged(
              tx,
              incoming,
              QueueMoveAction.wentIn,
              TicketStatus.inRoom,
              at,
              action: action,
              signals: signals,
            ),
          );
        }
      }
      return Done(_token(at: at, back: back, signals: signals, action: action));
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
      final String action = _uuid.v4();
      await _finish(tx, row, at);
      final Map<String, Object?> back = await _logged(
        tx,
        row,
        QueueMoveAction.done,
        TicketStatus.done,
        at,
        action: action,
      );
      return Done(_token(at: at, back: <Map<String, Object?>>[back], action: action));
    });
  }

  /// Closes tickets left open on past days (before [today], `yyyy-MM-dd`): someone in the room or
  /// called but never confirmed is taken as seen (done), someone still waiting as did not come
  /// (left). Each is a logged step like any other. Returns how many were closed.
  Future<int> closePastDays(String today) {
    return db.writeTransaction((DbTransaction tx) async {
      final List<DbRow> open = await tx.getAll(
        'SELECT id FROM ${Tables.queueTickets} '
        "WHERE date < ? AND status IN ('waiting', 'called', 'in_room') AND deleted_at IS NULL",
        <Object?>[today],
      );
      final String at = _stamp;
      int closed = 0;
      for (final DbRow o in open) {
        final DbRow? row = await tx.getOptional(ticketById, <Object?>[o['id']]);
        if (row == null) {
          continue;
        }
        final TicketStatus s = TicketStatus.fromValue(row['status']);
        if (s == TicketStatus.waiting) {
          await markLeft(tx, row, at);
          await _logged(tx, row, QueueMoveAction.left, TicketStatus.left, at);
        } else {
          final String? since = (row['in_room_at'] as String?) ?? (row['called_at'] as String?);
          await _finish(tx, row, at, inRoomAt: s == TicketStatus.called ? (since ?? at) : null);
          await _logged(tx, row, QueueMoveAction.done, TicketStatus.done, at);
        }
        closed++;
      }
      return closed;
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
      final String action = _uuid.v4();
      await markLeft(tx, row, at);
      final Map<String, Object?> back = await _logged(
        tx,
        row,
        QueueMoveAction.left,
        TicketStatus.left,
        at,
        action: action,
      );
      return Done(_token(at: at, back: <Map<String, Object?>>[back], action: action));
    });
  }

  /// "Not here ✗" for the called patient [ticketId]: back in the line at [placeKey] (pinned there),
  /// or, with [placeKey] null, marked left; the day's miss count goes up. Then [callNext] (if any)
  /// calls the next patient, all in one transaction. [Changed] when the patient is no longer called.
  Future<NextInResult> notHere({
    required String ticketId,
    required double? placeKey,
    NextInPlan? callNext,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(ticketById, <Object?>[ticketId]);
      if (row == null || row['status'] != TicketStatus.called.value) {
        return const Changed();
      }
      final String at = _stamp;
      final String action = _uuid.v4();
      final int misses = ((row[QueueTicketsCols.missCount] as num?)?.toInt() ?? 0) + 1;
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
      final List<Map<String, Object?>> back = <Map<String, Object?>>[
        placeKey == null
            ? await _logged(tx, row, QueueMoveAction.left, TicketStatus.left, at, action: action)
            : await _logged(
                tx,
                row,
                QueueMoveAction.notHere,
                TicketStatus.waiting,
                at,
                toKey: placeKey,
                action: action,
              ),
      ];
      List<Map<String, Object?>> signals = const <Map<String, Object?>>[];
      final TicketEntity? next = callNext?.incoming;
      if (next != null && next.id != ticketId) {
        final DbRow? n = await tx.getOptional(ticketById, <Object?>[next.id]);
        final TicketStatus? s = n == null ? null : TicketStatus.fromValue(n['status']);
        if (n != null &&
            n['doctor_id'] == row['doctor_id'] &&
            (s == TicketStatus.waiting || s == TicketStatus.called)) {
          signals = await _clearSignals(
            tx,
            row['doctor_id']! as String,
            row['date']! as String,
            at,
          );
          await _call(tx, n, at);
          back.add(
            await _logged(
              tx,
              n,
              QueueMoveAction.called,
              TicketStatus.called,
              at,
              action: action,
              signals: signals,
            ),
          );
        }
      }
      return Done(_token(at: at, back: back, signals: signals, action: action));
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
    return db.writeTransaction((DbTransaction tx) => _undoIn(tx, t));
  }

  /// Ctrl+Z (review E item 11): reverses this member's last desk action on this PC, read back from
  /// the step history (so it survives leaving the screen and a restart), whole (every patient it
  /// moved and the doctor's ready signal), within [QueueSteps.actionUndoWindow]. Never an arrival:
  /// only room actions carry an action id. Refused, with nothing written, when a patient of the
  /// action was changed since, on this PC or another.
  Future<UndoOutcome> undoLast() {
    final CurrentIdentity? who = identity;
    if (who == null) {
      return Future<UndoOutcome>.value(const UndoOutcome(UndoKind.nothing));
    }
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? last = await tx.getOptional(
        'SELECT action_id, MAX(at) AS at FROM ${Tables.queueMoves} '
        "WHERE action_id IS NOT NULL AND action <> 'step_undone' AND moved_by = ? AND device_id = ? "
        'GROUP BY action_id ORDER BY MAX(at) DESC, MAX(created_at) DESC LIMIT 1',
        <Object?>[who.memberId, who.deviceId],
      );
      final String? action = last?['action_id'] as String?;
      if (action == null) {
        return const UndoOutcome(UndoKind.nothing);
      }
      return undoActionIn(tx, action, window: QueueSteps.actionUndoWindow);
    });
  }

  /// Reverses the whole action [action] inside [tx] (Ctrl+Z, and the ↶ on a patient whose last step
  /// belongs to an action). [window] limits how old it may be.
  Future<UndoOutcome> undoActionIn(DbTransaction tx, String action, {Duration? window}) async {
    {
      final List<DbRow> rows = await tx.getAll(
        'SELECT m.id, m.ticket_id, m.appointment_id, m.action, m.snapshot, m.at, t.ticket_no '
        'FROM ${Tables.queueMoves} m LEFT JOIN ${Tables.queueTickets} t ON t.id = m.ticket_id '
        'WHERE m.action_id = ? ORDER BY m.created_at',
        <Object?>[action],
      );
      final UndoOutcome done = UndoOutcome(
        UndoKind.done,
        action: (rows.isEmpty ? '' : rows.first['action'] as String?) ?? '',
        tickets: <String>[for (final DbRow r in rows) '${r['ticket_no'] ?? ''}'],
      );
      final DbRow? undone = await tx.getOptional(
        'SELECT id FROM ${Tables.queueMoves} WHERE undoes_action = ?',
        <Object?>[action],
      );
      if (undone != null) {
        return const UndoOutcome(UndoKind.nothing);
      }
      if (rows.isEmpty) {
        return const UndoOutcome(UndoKind.nothing);
      }
      final String at = rows
          .map((DbRow r) => r['at']! as String)
          .reduce((String a, String b) => a.compareTo(b) >= 0 ? a : b);
      if (window != null && clock.now().toUtc().difference(DateTime.parse(at)) > window) {
        return UndoOutcome(UndoKind.tooOld, action: done.action, tickets: done.tickets);
      }
      // A later step on any of its patients (another action, or another PC) makes it stale.
      final DbRow? later = await tx.getOptional(
        'SELECT id FROM ${Tables.queueMoves} WHERE ticket_id IN '
        '(SELECT ticket_id FROM ${Tables.queueMoves} WHERE action_id = ?) '
        "AND (action_id IS NULL OR action_id <> ?) AND at > ? AND action <> 'step_undone' "
        'AND id NOT IN (SELECT undoes FROM ${Tables.queueMoves} WHERE undoes IS NOT NULL) LIMIT 1',
        <Object?>[action, action, at],
      );
      if (later != null) {
        return UndoOutcome(UndoKind.changed, action: done.action, tickets: done.tickets);
      }
      final List<Map<String, Object?>> back = <Map<String, Object?>>[];
      List<Object?> signals = const <Object?>[];
      for (final DbRow r in rows) {
        final Map<String, Object?> snap =
            (jsonDecode(r['snapshot']! as String) as Map<Object?, Object?>).cast<String, Object?>();
        back.add(<String, Object?>{
          'id': r['ticket_id'],
          'appointment_id': r['appointment_id'],
          'expect': snap['to'],
          'from': snap['from'],
          'move': r['id'],
        });
        if (snap['signals'] is List<Object?>) {
          signals = snap['signals']! as List<Object?>;
        }
      }
      final bool ok = await _undoIn(tx, <String, Object?>{
        'back': back,
        'signals': signals,
        'at': at,
        'action': action,
      });
      return ok ? done : UndoOutcome(UndoKind.changed, action: done.action, tickets: done.tickets);
    }
  }

  /// Reverses the room change [t] describes (a token's content) inside [tx]; false when a ticket is
  /// no longer where the action left it, or the action was undone already.
  Future<bool> _undoIn(DbTransaction tx, Map<String, Object?> t) async {
    final String? action = t['action'] as String?;
    final List<Map<String, Object?>> back = <Map<String, Object?>>[
      for (final Object? b in (t['back'] as List<Object?>?) ?? const <Object?>[])
        (b! as Map<Object?, Object?>).cast<String, Object?>(),
    ];
    if (action != null &&
        await tx.getOptional(
              'SELECT id FROM ${Tables.queueMoves} WHERE undoes_action = ?',
              <Object?>[action],
            ) !=
            null) {
      return false;
    }
    {
      final List<DbRow> now = <DbRow>[];
      for (final Map<String, Object?> b in back) {
        final DbRow? r = await tx.getOptional(ticketById, <Object?>[b['id']]);
        if (r == null || r['status'] != b['expect']) {
          return false;
        }
        now.add(r);
      }
      final String stamp = _stamp;
      for (int i = 0; i < back.length; i++) {
        final Map<String, Object?> b = back[i];
        final Map<String, Object?> from = (b['from']! as Map<Object?, Object?>)
            .cast<String, Object?>();
        await QueueStepLog.restore(tx, b['id']! as String, b['appointment_id']! as String, from);
        // The step stays in the history, marked undone, so "Undo last step" skips it.
        await QueueStepLog.write(
          tx,
          before: now[i],
          action: QueueMoveAction.stepUndone.value,
          to: from[QueueTicketsCols.status]! as String,
          at: stamp,
          undoes: b['move'] as String?,
          // The server lets an action be undone once (unique index on undoes_action).
          undoesAction: i == 0 ? action : null,
        );
      }
      // The doctor's ready signal comes back as it was before the patient was called.
      for (final Object? s in (t['signals'] as List<Object?>?) ?? const <Object?>[]) {
        final Map<String, Object?> m = (s! as Map<Object?, Object?>).cast<String, Object?>();
        await tx.update(Tables.roomSignals, m['id']! as String, <String, Object?>{
          RoomSignalsCols.clearedAt: m['clearedAt'],
        });
      }
      // One audit row for the whole room change undone (every ticket it put back).
      final CurrentIdentity? who = identity;
      if (who != null && back.isNotEmpty) {
        await tx.insert(Tables.auditLog, <String, Object?>{
          'actor_member_id': who.memberId,
          'entity': 'queue_tickets',
          'entity_id': back.first['id'],
          // An existing audit action (no constraint change): `undo: room_action` tells it from the
          // per-ticket "Undo last step".
          'action': 'queue_step_undone',
          'diff': jsonEncode(<String, Object?>{
            'undo': 'room_action',
            'tickets': <Object?>[
              for (final Map<String, Object?> b in back)
                <String, Object?>{
                  'id': b['id'],
                  'from': b['expect'],
                  'to': (b['from']! as Map<Object?, Object?>)[QueueTicketsCols.status],
                },
            ],
            'action_at': t['at'],
            'action_id': ?action,
          }),
          'at': stamp,
        });
      }
      return true;
    }
  }

  /// Keeps the step [before] → [to] in the ticket's history (after the ticket was changed), and
  /// returns its way back for the 5-second Undo: the stage it must still be in, what it was before,
  /// and the step row.
  static Future<Map<String, Object?>> _logged(
    DbTransaction tx,
    DbRow before,
    QueueMoveAction step,
    TicketStatus to,
    String at, {
    double? toKey,
    String? action,
    List<Map<String, Object?>> signals = const <Map<String, Object?>>[],
  }) async => <String, Object?>{
    'id': before['id'],
    'appointment_id': before['appointment_id'],
    'expect': to.value,
    'from': QueueStepLog.snapshot(before),
    'move': await QueueStepLog.write(
      tx,
      before: before,
      action: step.value,
      to: to.value,
      at: at,
      toKey: toKey,
      actionId: action,
      extra: <String, Object?>{if (signals.isNotEmpty) 'signals': signals},
    ),
  };

  static String _token({
    required String at,
    required List<Map<String, Object?>> back,
    List<Map<String, Object?>> signals = const <Map<String, Object?>>[],
    String? action,
  }) =>
      jsonEncode(<String, Object?>{'back': back, 'signals': signals, 'at': at, 'action': ?action});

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
    // The first patient in marks the doctor's shift attended (specs/015 T027).
    await ShiftAutoMark.firstPatientIn(tx, t['id']! as String, at);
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
