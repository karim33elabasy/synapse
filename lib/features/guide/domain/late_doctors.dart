import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

/// Doctors who have not started (specs/013 research P8): their first booking today began
/// [lateAfterMin] minutes ago or more, patients are waiting, nobody has gone in, and reception has not
/// already marked the doctor absent or late.
List<GuideLateDoctor> lateDoctorsOf(DeskSnapshot s, {required int lateAfterMin}) {
  final List<GuideLateDoctor> out = <GuideLateDoctor>[];
  for (final DoctorLite d in s.doctors) {
    final DoctorDayStatus? status = s.dayStatuses[d.id];
    if (status != null && (status.kind == DayStatusKind.absent || status.lateMin != null)) {
      continue;
    }
    int? first;
    for (final AppointmentEntity a in s.appts) {
      final int? start = a.startsMin;
      if (a.doctorId == d.id &&
          start != null &&
          a.status != AppointmentStatus.cancelled &&
          a.status != AppointmentStatus.noShow &&
          (first == null || start < first)) {
        first = start;
      }
    }
    if (first == null || s.clinicMinute - first < lateAfterMin) {
      continue;
    }
    bool started = false;
    bool waiting = false;
    for (final TicketEntity t in s.tickets) {
      if (t.doctorId != d.id) {
        continue;
      }
      if (t.status == TicketStatus.inRoom || t.status == TicketStatus.done || t.inRoomAt != null) {
        started = true;
      }
      if (t.status == TicketStatus.waiting || t.status == TicketStatus.called) {
        waiting = true;
      }
    }
    if (started || !waiting) {
      continue;
    }
    final int late = s.clinicMinute - first;
    out.add(
      GuideLateDoctor(
        id: d.id,
        name: d.name,
        lateMinutes: late,
        since: s.now.subtract(Duration(minutes: late)),
      ),
    );
  }
  return out;
}
