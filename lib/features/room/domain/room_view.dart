import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/next_in.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';

/// The doctor's signal: idle → (Ready) → ready → (Next) → idle.
enum RoomReadyState { idle, ready }

/// The patient in the room, with what the doctor needs at a glance.
class RoomPatient {
  const RoomPatient({
    required this.ticketId,
    required this.contactId,
    required this.name,
    this.alertKinds = const <AlertKind>[],
    this.ticket,
  });

  final String ticketId;
  final String contactId;
  final String name;
  final List<AlertKind> alertKinds;

  /// The ticket itself, for the call bar (null in views built by hand).
  final TicketEntity? ticket;

  /// Called by reception ("Call next") but not in the room yet.
  bool get isCalled => ticket?.status == TicketStatus.called;
}

/// One doctor's room screen: current patient, the next three, the ready state.
class RoomView {
  const RoomView({
    this.current,
    this.next = const <RoomPatient>[],
    this.ready = RoomReadyState.idle,
    this.waitingCount = 0,
    this.away = false,
    this.closedStopped = false,
    this.nextIn,
    this.wentIn = const <String, NextInPlan>{},
  });

  final RoomPatient? current;
  final List<RoomPatient> next;
  final RoomReadyState ready;

  /// All waiting, not just the three shown.
  final int waitingCount;

  /// The doctor takes nobody in today: marked "Not available today" (`doctor_day_status` absent),
  /// or the bookings are closed and the clinic stops such a doctor completely ([closedStopped]).
  final bool away;

  /// [away] because the bookings are closed and the clinic's rule is to stop completely.
  final bool closedStopped;

  /// What "Next" does now (the same plan as the Desk card); null in views built by hand.
  final NextInPlan? nextIn;

  /// "Came in ✓" for each called patient shown, by ticket id: the doctor's own confirmation.
  final Map<String, NextInPlan> wentIn;

  bool get canSignalReady => ready == RoomReadyState.idle;
}

RoomPatient _p(TicketEntity t) => RoomPatient(
  ticketId: t.id,
  contactId: t.contactId,
  name: t.patientName ?? '',
  alertKinds: t.alertKinds,
  ticket: t,
);

/// Pure view of [doctorId]'s room from the desk snapshot (specs/010 US7).
RoomView roomView(DeskSnapshot s, String doctorId, {QueueRule rule = QueueRule.firstDue}) {
  final TicketEntity? cur = s.inRoomOf(doctorId);
  // The same line as the Desk and the Queue tab: called patients first, then the waiting list.
  final List<TicketEntity> waiting = QueueLine.of(s.tickets, doctorId, rule, s.clinicMinute);
  return RoomView(
    current: cur == null ? null : _p(cur),
    next: <RoomPatient>[for (final TicketEntity t in waiting.take(3)) _p(t)],
    ready: s.signalOf(doctorId) != null ? RoomReadyState.ready : RoomReadyState.idle,
    waitingCount: waiting.length,
    away: !s.canTakeNext(doctorId),
    closedStopped: s.closedAndStopped(doctorId),
    nextIn: planNextIn(s, doctorId, cur?.id, rule: rule),
    wentIn: <String, NextInPlan>{
      for (final TicketEntity t in waiting.take(3))
        if (t.status == TicketStatus.called) t.id: planWentIn(s, t.id, rule: rule),
    },
  );
}
