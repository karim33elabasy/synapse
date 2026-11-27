import 'package:equatable/equatable.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// The step "Undo last step" reverts, in the words reception sees.
enum StepKind { arrived, called, wentIn, done, notHere, left, calledLater, doctorChanged }

/// The last step done on a ticket today, and what undoing it puts back (queue flow review, point 3).
class LastStep extends Equatable {
  const LastStep({
    required this.kind,
    required this.backTo,
    this.moveId,
    this.restore = const <String, Object?>{},
  });

  final StepKind kind;

  /// The stage the ticket goes back to; [TicketStatus.undone] for an arrival (the booking is
  /// "booked" again).
  final TicketStatus backTo;

  /// The step row reverted; null when the stage was set before steps were kept (or by checkout),
  /// and only the stage is put back.
  final String? moveId;

  /// The ticket columns written back (`status`, the times, the place, the doctor…).
  final Map<String, Object?> restore;

  /// Names this exact step, so a correction confirmed on a stale screen changes nothing.
  String get key => moveId ?? '${kind.name}:${backTo.value}';

  bool get isArrival => kind == StepKind.arrived;

  @override
  List<Object?> get props => <Object?>[kind, backTo, moveId, restore];
}

/// The step "Undo last step" reverts on [t], from its day's step rows [moves] (any order). Pure.
///
/// The newest step row not already undone is used when it led to the stage the ticket is in now;
/// otherwise (rows from before steps were kept, or a stage set by checkout) the stage itself is
/// stepped back one: called → waiting, in room → called, done → in room, left → waiting. A waiting
/// patient with no step left has nothing to undo (null): "Undo last step" never undoes an arrival
/// (review E, B2); that is "Undo arrival", with a reason. Null for an undone ticket.
LastStep? lastStep(TicketEntity t, Iterable<QueueMoveEntity> moves) {
  final Set<String> undone = <String>{
    for (final QueueMoveEntity m in moves)
      if (m.action == QueueMoveAction.stepUndone && m.undoes != null) m.undoes!,
  };
  // Newest first; rows of the same instant keep the order they were read in (oldest first).
  final List<QueueMoveEntity> all = moves.toList();
  final List<QueueMoveEntity> steps =
      all
          .where(
            (QueueMoveEntity m) =>
                m.ticketId == t.id &&
                m.snapshot != null &&
                m.action != QueueMoveAction.stepUndone &&
                !undone.contains(m.id),
          )
          .toList()
        ..sort((QueueMoveEntity a, QueueMoveEntity b) {
          final int c = b.at.compareTo(a.at);
          return c != 0 ? c : all.indexOf(b).compareTo(all.indexOf(a));
        });
  final QueueMoveEntity? latest = steps.firstOrNull;
  if (latest != null && latest.snapshot!['to'] == t.status.value) {
    final Object? from = latest.snapshot!['from'];
    if (from is Map) {
      final Map<String, Object?> restore = from.cast<String, Object?>();
      final StepKind? kind = _kindOf(latest.action);
      if (kind != null) {
        return LastStep(
          kind: kind,
          backTo: TicketStatus.fromValue(restore['status']),
          moveId: latest.id,
          restore: restore,
        );
      }
    }
  }
  String? at(DateTime? d) => d?.toUtc().toIso8601String();
  return switch (t.status) {
    TicketStatus.waiting => null,
    TicketStatus.called => const LastStep(
      kind: StepKind.called,
      backTo: TicketStatus.waiting,
      restore: <String, Object?>{'status': 'waiting', 'called_at': null},
    ),
    TicketStatus.inRoom => LastStep(
      kind: StepKind.wentIn,
      backTo: TicketStatus.called,
      restore: <String, Object?>{
        'status': 'called',
        'in_room_at': null,
        'called_at': at(t.calledAt ?? t.inRoomAt),
        'appt_status': 'arrived',
      },
    ),
    TicketStatus.done => const LastStep(
      kind: StepKind.done,
      backTo: TicketStatus.inRoom,
      restore: <String, Object?>{'status': 'in_room', 'done_at': null, 'appt_status': 'in_room'},
    ),
    TicketStatus.left => const LastStep(
      kind: StepKind.left,
      backTo: TicketStatus.waiting,
      restore: <String, Object?>{'status': 'waiting', 'done_at': null, 'appt_status': 'arrived'},
    ),
    TicketStatus.undone => null,
  };
}

StepKind? _kindOf(QueueMoveAction a) => switch (a) {
  QueueMoveAction.called => StepKind.called,
  QueueMoveAction.wentIn => StepKind.wentIn,
  QueueMoveAction.done => StepKind.done,
  QueueMoveAction.notHere => StepKind.notHere,
  QueueMoveAction.left => StepKind.left,
  QueueMoveAction.calledLater => StepKind.calledLater,
  QueueMoveAction.doctorChanged => StepKind.doctorChanged,
  QueueMoveAction.move ||
  QueueMoveAction.urgent ||
  QueueMoveAction.notUrgent ||
  QueueMoveAction.undoArrival ||
  QueueMoveAction.stepUndone => null,
};
