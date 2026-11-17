import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';

/// The doctor's signal: idle → (Ready) → ready → (Next in) → idle.
enum RoomReadyState { idle, ready }

/// The patient in the room, with what the doctor needs at a glance.
class RoomPatient {
  const RoomPatient({
    required this.ticketId,
    required this.contactId,
    required this.name,
    this.alertKinds = const <AlertKind>[],
  });

  final String ticketId;
  final String contactId;
  final String name;
  final List<AlertKind> alertKinds;
}

/// One doctor's room screen: current patient, the next three, the ready state.
class RoomView {
  const RoomView({
    this.current,
    this.next = const <RoomPatient>[],
    this.ready = RoomReadyState.idle,
    this.waitingCount = 0,
  });

  final RoomPatient? current;
  final List<RoomPatient> next;
  final RoomReadyState ready;

  /// All waiting, not just the three shown.
  final int waitingCount;

  bool get canSignalReady => ready == RoomReadyState.idle;
}

RoomPatient _p(TicketEntity t) => RoomPatient(
  ticketId: t.id,
  contactId: t.contactId,
  name: t.patientName ?? '',
  alertKinds: t.alertKinds,
);

/// Pure view of [doctorId]'s room from the desk snapshot (specs/010 US7).
RoomView roomView(DeskSnapshot s, String doctorId, {QueueRule rule = QueueRule.firstDue}) {
  final TicketEntity? cur = s.inRoomOf(doctorId);
  final List<TicketEntity> waiting = QueueOrder.of(
    s.ticketsOf(doctorId, TicketStatus.waiting),
    rule,
    s.clinicMinute,
  );
  return RoomView(
    current: cur == null ? null : _p(cur),
    next: <RoomPatient>[for (final TicketEntity t in waiting.take(3)) _p(t)],
    ready: s.signalOf(doctorId) != null ? RoomReadyState.ready : RoomReadyState.idle,
    waitingCount: waiting.length,
  );
}
