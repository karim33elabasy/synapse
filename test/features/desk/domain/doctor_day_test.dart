import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/doctor_day.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

import 'desk_fixtures.dart';

void main() {
  test('the day reads in order: inside, the line by turn, still to come by time, finished', () {
    final List<DayRow> rows = doctorDay(
      snap(
        minute: 630,
        tickets: [
          ticket('t4', status: TicketStatus.done),
          ticket('t3', key: 620),
          ticket('t2', key: 610),
          ticket('t1', status: TicketStatus.inRoom),
          ticket('t9', doctor: 'd2'),
        ],
        appts: [
          appt('a2', start: 700),
          appt('a1', start: 600),
          appt('a3', start: 500, status: AppointmentStatus.noShow),
          appt('a4', start: 640, status: AppointmentStatus.arrived),
        ],
      ),
      'd1',
    );
    expect(rows.map((DayRow r) => r.id), ['t1', 't2', 't3', 'a1', 'a2', 't4', 'a3']);
    expect(rows.map((DayRow r) => r.stage), [
      DayStage.inRoom,
      DayStage.waiting,
      DayStage.waiting,
      DayStage.booked,
      DayStage.booked,
      DayStage.done,
      DayStage.noShow,
    ]);
    expect(rows[1].turn, 1);
    expect(rows[2].turn, 2);
    // 10:00 has passed at 10:30; 11:40 has not.
    expect(rows[3].late, isTrue);
    expect(rows[4].late, isFalse);
  });

  test('a doctor with nobody today has an empty day', () {
    expect(doctorDay(snap(tickets: [ticket('t1')]), 'd2'), isEmpty);
  });
}
