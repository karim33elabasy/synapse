import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';

export 'package:synapse/features/queue/domain/rules/queue_flow.dart'
    show Changed, Done, NextInPlan, NextInResult, QueueEmpty;

/// "Next in" on the Desk (research R12): the queue's own plan, read from the Desk snapshot.
/// `expectedInRoomTicketId` is what the card showed.
NextInPlan planNextIn(
  DeskSnapshot s,
  String doctorId,
  String? expectedInRoomTicketId, {
  QueueRule rule = QueueRule.firstDue,
}) => planRoom(
  tickets: s.tickets,
  doctorId: doctorId,
  expectedInRoomTicketId: expectedInRoomTicketId,
  rule: rule,
  clinicMinute: s.clinicMinute,
  signalReady: s.signalOf(doctorId) != null,
);

/// The doctor's line in the order "Next in" takes it (called first, then waiting): the card shows
/// the same next patient and the same count as the Queue tab.
List<TicketEntity> planOrder(DeskSnapshot s, String doctorId, QueueRule rule) =>
    QueueLine.of(s.tickets, doctorId, rule, s.clinicMinute);
