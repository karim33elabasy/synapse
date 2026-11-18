import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/room_signals_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';

/// The only place that moves patients in and out of the room (Desk "Next in" / "Out", the Queue
/// tab's "Send in" / "Out" / "Left", and their 5-second Undo). Each change is one transaction that
/// re-checks the stored stages first (compare-and-set), so two PCs never put two patients in one
/// room or finish the same patient twice. The rules are in [QueueSteps].
class QueueRoomWriter {
  const QueueRoomWriter({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  static const String _ticketById =
      'SELECT id, status, appointment_id, contact_id, doctor_id, date '
      'FROM ${Tables.queueTickets} WHERE id = ?';

  String get _stamp => clock.now().toUtc().toIso8601String();

  /// Applies a "Next in" / "Send in" / "Out" plan.
  Future<NextInResult> apply(NextInPlan plan) {
    if (plan.mismatch) {
      return Future<NextInResult>.value(const Changed());
    }
    if (plan.isEmpty) {
      return Future<NextInResult>.value(const QueueEmpty());
    }
    return db.writeTransaction((DbTransaction tx) async {
      final String date = plan.incoming?.date ?? plan.outgoing!.date;
      if (await _inRoomId(tx, plan.doctorId, date) != plan.expectedInRoomTicketId) {
        return const Changed();
      }
      DbRow? incoming;
      if (plan.incoming != null) {
        incoming = await tx.getOptional(_ticketById, <Object?>[plan.incoming!.id]);
        if (incoming == null ||
            incoming['doctor_id'] != plan.doctorId ||
            !QueueSteps.allowed(TicketStatus.fromValue(incoming['status']), QueueStep.sendIn)) {
          return const Changed();
        }
      }
      final String at = _stamp;
      DbRow? outgoing;
      if (plan.outgoing != null) {
        outgoing = await tx.getOptional(_ticketById, <Object?>[plan.outgoing!.id]);
        await _finish(tx, outgoing!, at);
      }
      List<Map<String, Object?>> signals = const <Map<String, Object?>>[];
      if (incoming != null) {
        await _enter(tx, incoming, at);
        // A patient going in means the doctor is no longer waiting for one.
        signals = await _clearSignals(tx, plan.doctorId, date, at);
      }
      return Done(
        _token(
          doctorId: plan.doctorId,
          at: at,
          outId: outgoing?['id'] as String?,
          inId: incoming?['id'] as String?,
          inPrev: incoming?['status'] as String?,
          signals: signals,
        ),
      );
    });
  }

  /// "Out": the patient in the room is done and nobody goes in. [Changed] when
  /// [expectedTicketId] is no longer the one inside.
  Future<NextInResult> out(String doctorId, String expectedTicketId) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(_ticketById, <Object?>[expectedTicketId]);
      if (row == null ||
          row['doctor_id'] != doctorId ||
          !QueueSteps.allowed(TicketStatus.fromValue(row['status']), QueueStep.out)) {
        return const Changed();
      }
      final String at = _stamp;
      await _finish(tx, row, at);
      return Done(_token(doctorId: doctorId, at: at, outId: expectedTicketId));
    });
  }

  /// "Left": the patient went home before going in; the booking counts as "did not come".
  Future<NextInResult> left(String ticketId) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(_ticketById, <Object?>[ticketId]);
      if (row == null ||
          !QueueSteps.allowed(TicketStatus.fromValue(row['status']), QueueStep.left)) {
        return const Changed();
      }
      final String at = _stamp;
      await tx.update(Tables.queueTickets, ticketId, <String, Object?>{
        QueueTicketsCols.status: TicketStatus.left.value,
        QueueTicketsCols.doneAt: at,
      });
      // Needs appointments.manage on the server; the receptionist role has it.
      await tx.update(Tables.appointments, row['appointment_id']! as String, <String, Object?>{
        AppointmentsCols.status: AppointmentStatus.noShow.value,
      });
      await tx.insertEvent(contactId: row['contact_id']! as String, typeKey: 'patient_left');
      return Done(
        _token(
          doctorId: row['doctor_id']! as String,
          at: at,
          leftId: ticketId,
          leftPrev: row['status'] as String?,
        ),
      );
    });
  }

  /// Reverses a [Done] token within [QueueSteps.undoWindow]. False (and nothing written) when it
  /// is too late or a ticket was changed again meanwhile.
  Future<bool> undo(String token) async {
    final Map<String, Object?> t = (jsonDecode(token) as Map<String, Object?>);
    final DateTime at = DateTime.parse(t['at']! as String);
    if (clock.now().toUtc().difference(at) > QueueSteps.undoWindow) {
      return false;
    }
    final String? inId = t['inId'] as String?;
    final String? outId = t['outId'] as String?;
    final String? leftId = t['leftId'] as String?;
    return db.writeTransaction((DbTransaction tx) async {
      Future<DbRow?> still(String? id, TicketStatus s) async {
        if (id == null) {
          return null;
        }
        final DbRow? r = await tx.getOptional(_ticketById, <Object?>[id]);
        return r != null && r['status'] == s.value ? r : null;
      }

      final DbRow? inRow = await still(inId, TicketStatus.inRoom);
      final DbRow? outRow = await still(outId, TicketStatus.done);
      final DbRow? leftRow = await still(leftId, TicketStatus.left);
      if ((inId != null && inRow == null) ||
          (outId != null && outRow == null) ||
          (leftId != null && leftRow == null)) {
        return false;
      }
      if (inRow != null) {
        await tx.update(Tables.queueTickets, inId!, <String, Object?>{
          QueueTicketsCols.status: (t['inPrev'] as String?) ?? TicketStatus.waiting.value,
          QueueTicketsCols.inRoomAt: null,
          QueueTicketsCols.undoOf: inId,
        });
        await tx.update(Tables.appointments, inRow['appointment_id']! as String, <String, Object?>{
          AppointmentsCols.status: AppointmentStatus.arrived.value,
        });
      }
      if (outRow != null) {
        await tx.update(Tables.queueTickets, outId!, <String, Object?>{
          QueueTicketsCols.status: TicketStatus.inRoom.value,
          QueueTicketsCols.doneAt: null,
          QueueTicketsCols.undoOf: outId,
        });
        await tx.update(Tables.appointments, outRow['appointment_id']! as String, <String, Object?>{
          AppointmentsCols.status: AppointmentStatus.inRoom.value,
        });
      }
      if (leftRow != null) {
        await tx.update(Tables.queueTickets, leftId!, <String, Object?>{
          QueueTicketsCols.status: (t['leftPrev'] as String?) ?? TicketStatus.waiting.value,
          QueueTicketsCols.doneAt: null,
          QueueTicketsCols.undoOf: leftId,
        });
        await tx.update(
          Tables.appointments,
          leftRow['appointment_id']! as String,
          <String, Object?>{AppointmentsCols.status: AppointmentStatus.arrived.value},
        );
      }
      // The doctor's ready signal comes back as it was before the patient went in.
      for (final Object? s in (t['signals'] as List<Object?>?) ?? const <Object?>[]) {
        final Map<String, Object?> m = (s! as Map<Object?, Object?>).cast<String, Object?>();
        await tx.update(Tables.roomSignals, m['id']! as String, <String, Object?>{
          RoomSignalsCols.clearedAt: m['clearedAt'],
        });
      }
      return true;
    });
  }

  static String _token({
    required String doctorId,
    required String at,
    String? outId,
    String? inId,
    String? inPrev,
    String? leftId,
    String? leftPrev,
    List<Map<String, Object?>> signals = const <Map<String, Object?>>[],
  }) => jsonEncode(<String, Object?>{
    'doctorId': doctorId,
    'outId': outId,
    'outPrev': outId == null ? null : TicketStatus.inRoom.value,
    'inId': inId,
    'inPrev': inPrev,
    'leftId': leftId,
    'leftPrev': leftPrev,
    'signals': signals,
    'at': at,
  });

  Future<String?> _inRoomId(DbTransaction tx, String doctorId, String date) async {
    final List<DbRow> rows = await tx.getAll(
      'SELECT id FROM ${Tables.queueTickets} '
      "WHERE doctor_id = ? AND date = ? AND status = 'in_room' AND deleted_at IS NULL",
      <Object?>[doctorId, date],
    );
    return rows.isEmpty ? null : rows.first['id'] as String;
  }

  Future<void> _finish(DbTransaction tx, DbRow t, String at) async {
    await tx.update(Tables.queueTickets, t['id']! as String, <String, Object?>{
      QueueTicketsCols.status: TicketStatus.done.value,
      QueueTicketsCols.doneAt: at,
    });
    await tx.update(Tables.appointments, t['appointment_id']! as String, <String, Object?>{
      AppointmentsCols.status: AppointmentStatus.done.value,
    });
    await tx.insertEvent(contactId: t['contact_id']! as String, typeKey: 'patient_done');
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
