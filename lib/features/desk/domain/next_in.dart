import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';

export 'package:synapse/features/queue/domain/rules/queue_flow.dart'
    show Changed, Done, NextInPlan, NextInResult, QueueEmpty;

/// "Next" on the Desk (research R12): the queue's own plan, read from the Desk snapshot. It calls
/// the head of the line; nobody goes in until somebody confirms. `expectedInRoomTicketId` is what
/// the card showed.
NextInPlan planNextIn(
  DeskSnapshot s,
  String doctorId,
  String? expectedInRoomTicketId, {
  QueueRule rule = QueueRule.firstDue,
}) => planNext(
  tickets: s.tickets,
  doctorId: doctorId,
  expectedInRoomTicketId: expectedInRoomTicketId,
  rule: rule,
  clinicMinute: s.clinicMinute,
  signalReady: s.signalOf(doctorId) != null,
);

/// "Went in ✓" for a called (or waiting) patient: [ticketId] is in the room; the patient inside,
/// if any, is out at the same moment.
NextInPlan planWentIn(DeskSnapshot s, String ticketId, {QueueRule rule = QueueRule.firstDue}) {
  final TicketEntity? t = s.tickets.where((TicketEntity x) => x.id == ticketId).firstOrNull;
  if (t == null) {
    return const NextInPlan(doctorId: '', mismatch: true);
  }
  return planRoom(
    tickets: s.tickets,
    doctorId: t.doctorId,
    expectedInRoomTicketId: s.inRoomOf(t.doctorId)?.id,
    rule: rule,
    clinicMinute: s.clinicMinute,
    signalReady: s.signalOf(t.doctorId) != null,
    sendIn: ticketId,
  );
}

/// The doctor's line in the order "Next" takes it (called first, then waiting): the card shows
/// the same next patient and the same count as the Queue tab.
List<TicketEntity> planOrder(DeskSnapshot s, String doctorId, QueueRule rule) =>
    QueueLine.of(s.tickets, doctorId, rule, s.clinicMinute);
