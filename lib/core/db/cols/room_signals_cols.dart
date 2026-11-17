// Column names of room_signals (slice 010): the doctor's "ready for the next patient" signal.

abstract class RoomSignalsCols {
  static const String branchId = 'branch_id';
  static const String doctorId = 'doctor_id';
  static const String date = 'date';
  static const String readyAt = 'ready_at';
  static const String readyBy = 'ready_by';
  static const String clearedAt = 'cleared_at';
}
