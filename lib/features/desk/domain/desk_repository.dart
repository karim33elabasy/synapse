import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/next_in.dart';

/// What the Desk reads and does on this PC (slice 010, research R11/R12).
abstract class DeskRepository {
  /// Everything the Desk derives its lists from, re-emitted whenever any source table changes.
  Stream<DeskSnapshot> watch(String branchId, DateTime date);

  /// Applies a plan in one transaction. Compare-and-set on the in-room ticket: if another PC moved
  /// the room, nothing is written and [Changed] is returned.
  Future<NextInResult> applyNextIn(NextInPlan plan);

  /// Marks the in-room ticket done ("Out"). [Changed] when [expectedTicketId] is no longer in the room.
  Future<NextInResult> out(String doctorId, String expectedTicketId);

  /// Reverses a [Done] token, valid for 5 seconds. Returns false when it is too late.
  Future<bool> undo(String token);
}
