import 'package:synapse/core/db/tables.dart';

abstract class RoomSql {
  static const String signalOfDay =
      'SELECT id, ready_at, cleared_at FROM ${Tables.roomSignals} '
      'WHERE doctor_id = ? AND branch_id = ? AND date = ? AND deleted_at IS NULL LIMIT 1';
}
