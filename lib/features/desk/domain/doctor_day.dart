import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';

/// Where a patient of the doctor's day stands.
enum DayStage { inRoom, called, waiting, booked, done, left, noShow }

/// One line of "Dr X today".
class DayRow {
  const DayRow({
    required this.id,
    required this.stage,
    required this.name,
    this.ticket,
    this.appointment,
    this.turn,
    this.late = false,
  });

  /// The ticket id, or the appointment id while the patient is not here yet.
  final String id;
  final DayStage stage;
  final String name;
  final TicketEntity? ticket;
  final AppointmentEntity? appointment;

  /// Place in the waiting line, from 1.
  final int? turn;

  /// Booked, not here, and the time has passed.
  final bool late;
}

/// The doctor's day in the order reception reads it: who is inside, the waiting line in turn
/// order, who is still to come by time, then who is finished.
List<DayRow> doctorDay(DeskSnapshot s, String doctorId, {QueueRule rule = QueueRule.firstDue}) {
  final List<DayRow> out = <DayRow>[];
  final String Function(TicketEntity t) nameOf = ticketLabel;

  for (final TicketEntity t in s.ticketsOf(doctorId, TicketStatus.inRoom)) {
    out.add(DayRow(id: t.id, stage: DayStage.inRoom, name: nameOf(t), ticket: t));
  }
  // The same line, in the same order, as the Desk card and the Queue tab.
  final List<TicketEntity> line = QueueLine.of(s.tickets, doctorId, rule, s.clinicMinute);
  for (int i = 0; i < line.length; i++) {
    out.add(
      DayRow(
        id: line[i].id,
        stage: line[i].status == TicketStatus.called ? DayStage.called : DayStage.waiting,
        name: nameOf(line[i]),
        ticket: line[i],
        turn: i + 1,
      ),
    );
  }
  final List<AppointmentEntity> coming = <AppointmentEntity>[
    for (final AppointmentEntity a in s.appts)
      if (a.doctorId == doctorId &&
          (a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed))
        a,
  ]..sort(_byTime);
  for (final AppointmentEntity a in coming) {
    out.add(
      DayRow(
        id: a.id,
        stage: DayStage.booked,
        name: a.patientName ?? '',
        appointment: a,
        late: a.startsMin != null && a.startsMin! < s.clinicMinute,
      ),
    );
  }
  for (final TicketEntity t in s.tickets) {
    if (t.doctorId == doctorId &&
        (t.status == TicketStatus.done || t.status == TicketStatus.left)) {
      out.add(
        DayRow(
          id: t.id,
          stage: t.status == TicketStatus.done ? DayStage.done : DayStage.left,
          name: nameOf(t),
          ticket: t,
        ),
      );
    }
  }
  // A patient who left has a ticket row already ("Left"); only those who never came are added.
  final Set<String> withTicket = <String>{for (final TicketEntity t in s.tickets) t.appointmentId};
  for (final AppointmentEntity a in s.appts) {
    if (a.doctorId == doctorId &&
        a.status == AppointmentStatus.noShow &&
        !withTicket.contains(a.id)) {
      out.add(DayRow(id: a.id, stage: DayStage.noShow, name: a.patientName ?? '', appointment: a));
    }
  }
  return out;
}

int _byTime(AppointmentEntity a, AppointmentEntity b) {
  final int x = a.startsMin ?? (24 * 60 + (a.bookingNo ?? 0));
  final int y = b.startsMin ?? (24 * 60 + (b.bookingNo ?? 0));
  return x.compareTo(y);
}
