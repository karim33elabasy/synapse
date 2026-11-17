import 'package:synapse/features/room/domain/room_view.dart';

/// What the doctor's room screen reads and does on this PC (slice 010 US7).
abstract class RoomRepository {
  /// The room of [doctorId], re-emitted whenever the queue or the signal changes.
  Stream<RoomView> watch(String doctorId, String branchId, DateTime date);

  /// "Ready for next": raises the doctor's signal for today. Idempotent while already ready.
  Future<void> setReady(String doctorId, String branchId);
}
