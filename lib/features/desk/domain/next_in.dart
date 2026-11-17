import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';

/// What the repository did with a plan.
sealed class NextInResult {
  const NextInResult();
}

class Done extends NextInResult {
  const Done(this.undo);

  /// Token for the 5-second Undo.
  final String undo;
}

class Changed extends NextInResult {
  const Changed();
}

class QueueEmpty extends NextInResult {
  const QueueEmpty();
}

/// One tap on "Next in": the in-room ticket goes out and the head of the queue goes in.
class NextInPlan {
  const NextInPlan({
    required this.doctorId,
    this.outgoing,
    this.incoming,
    this.expectedInRoomTicketId,
    this.clearRoomSignal = false,
    this.mismatch = false,
  });

  final String doctorId;
  final TicketEntity? outgoing;
  final TicketEntity? incoming;

  /// The in-room ticket the card showed; the repository re-checks it.
  final String? expectedInRoomTicketId;
  final bool clearRoomSignal;

  /// The card was stale: another PC moved the room.
  final bool mismatch;

  bool get isEmpty => incoming == null && outgoing == null;
}

/// Pure plan for "Next in" (research R12). `expectedInRoomTicketId` is what the card showed.
NextInPlan planNextIn(
  DeskSnapshot s,
  String doctorId,
  String? expectedInRoomTicketId, {
  QueueRule rule = QueueRule.firstDue,
}) {
  final TicketEntity? current = s.inRoomOf(doctorId);
  if (current?.id != expectedInRoomTicketId) {
    return NextInPlan(
      doctorId: doctorId,
      expectedInRoomTicketId: expectedInRoomTicketId,
      mismatch: true,
    );
  }
  final List<TicketEntity> ordered = QueueOrder.of(
    s.ticketsOf(doctorId, TicketStatus.waiting),
    rule,
    s.clinicMinute,
  );
  return NextInPlan(
    doctorId: doctorId,
    outgoing: current,
    incoming: ordered.isEmpty ? null : ordered.first,
    expectedInRoomTicketId: expectedInRoomTicketId,
    clearRoomSignal: s.signalOf(doctorId) != null,
  );
}

/// The doctor's waiting line in the order "Next in" takes it: the card shows the same next patient.
List<TicketEntity> planOrder(DeskSnapshot s, String doctorId, QueueRule rule) =>
    QueueOrder.of(s.ticketsOf(doctorId, TicketStatus.waiting), rule, s.clinicMinute);
