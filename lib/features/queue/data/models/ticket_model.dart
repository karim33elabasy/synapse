import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/absence_cols.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/features/doctors/data/models/schedule_model.dart';
import 'package:synapse/features/patients/data/models/patient_model.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

abstract class TicketModel {
  static DateTime? _at(Object? v) => v is String ? DateTime.tryParse(v) : null;

  static bool _bool(Object? v) => v == 1 || v == true || v == '1';

  static TicketEntity fromRow(DbRow r) {
    final String? starts = r['booked_starts'] as String?;
    return TicketEntity(
      id: r['id']! as String,
      appointmentId: r[QueueTicketsCols.appointmentId]! as String,
      branchId: r[QueueTicketsCols.branchId]! as String,
      doctorId: r[QueueTicketsCols.doctorId]! as String,
      contactId: r[QueueTicketsCols.contactId]! as String,
      date: r[QueueTicketsCols.date]! as String,
      ticketNo: r[QueueTicketsCols.ticketNo]! as String,
      dueKey: (r[QueueTicketsCols.dueKey] as num?)?.toDouble() ?? 0,
      urgent: _bool(r[QueueTicketsCols.urgent]),
      bookedOnTime: _bool(r[QueueTicketsCols.bookedOnTime]),
      pinned: _bool(r[QueueTicketsCols.pinned]),
      status: TicketStatus.fromValue(r[QueueTicketsCols.status]),
      arrivedAt: _at(r[QueueTicketsCols.arrivedAt]),
      calledAt: _at(r[QueueTicketsCols.calledAt]),
      inRoomAt: _at(r[QueueTicketsCols.inRoomAt]),
      doneAt: _at(r[QueueTicketsCols.doneAt]),
      patientName: r['patient_name'] as String?,
      alertKinds: parseAlertKinds(r['alert_kinds']),
      bookedStartsMin: starts == null ? null : PeriodModel.parseClock(starts),
      lateReason: r[QueueTicketsCols.lateReason] as String?,
      bookingNo: (r[QueueTicketsCols.bookingNo] as num?)?.toInt(),
      missCount: (r[QueueTicketsCols.missCount] as num?)?.toInt() ?? 0,
      coveredForDoctorId: r[CoveredForCols.coveredForDoctorId] as String?,
      coveredForName: r['covered_for_name'] as String?,
    );
  }

  static QueueMoveEntity moveFromRow(DbRow r) => QueueMoveEntity(
    id: r['id']! as String,
    ticketId: r[QueueMovesCols.ticketId]! as String,
    action: QueueMoveAction.fromValue(r[QueueMovesCols.action]),
    reasonCode: r[QueueMovesCols.reasonCode] as String?,
    reasonText: r[QueueMovesCols.reasonText] as String?,
    movedBy: r[QueueMovesCols.movedBy]! as String,
    at: _at(r[QueueMovesCols.at]) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    ticketNo: r['ticket_no'] as String?,
    patientName: r['patient_name'] as String?,
    movedByName: r['moved_by_name'] as String?,
    snapshot: _json(r[QueueMovesCols.snapshot]),
    undoes: r[QueueMovesCols.undoes] as String?,
  );

  static Map<String, Object?>? _json(Object? v) {
    if (v is Map) {
      return v.cast<String, Object?>();
    }
    if (v is! String || v.isEmpty) {
      return null;
    }
    try {
      final Object? d = jsonDecode(v);
      return d is Map ? d.cast<String, Object?>() : null;
    } on FormatException {
      return null;
    }
  }
}
