import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/room/domain/room_view.dart';

TicketEntity _t(String id, TicketStatus s, double key, {String doc = 'd1'}) => TicketEntity(
  id: id,
  appointmentId: 'a$id',
  branchId: 'b1',
  doctorId: doc,
  contactId: 'c$id',
  date: '2026-11-17',
  ticketNo: 'A-$id',
  dueKey: key,
  status: s,
  patientName: 'P$id',
);

DeskSnapshot _s(List<TicketEntity> t, {List<RoomSignalLite> sig = const <RoomSignalLite>[]}) =>
    DeskSnapshot(
      now: DateTime.utc(2026, 11, 17, 9),
      clinicMinute: 600,
      tickets: t,
      roomSignals: sig,
    );

void main() {
  test('current patient, next three in order, count of all waiting', () {
    final RoomView v = roomView(
      _s(<TicketEntity>[
        _t('1', TicketStatus.inRoom, 1),
        for (int i = 2; i <= 6; i++) _t('$i', TicketStatus.waiting, i.toDouble()),
        _t('9', TicketStatus.waiting, 0, doc: 'd2'),
      ]),
      'd1',
    );
    expect(v.current!.name, 'P1');
    expect(v.next.map((RoomPatient p) => p.name), <String>['P2', 'P3', 'P4']);
    expect(v.waitingCount, 5);
  });

  test('empty room is a view with no current patient', () {
    final RoomView v = roomView(_s(const <TicketEntity>[]), 'd1');
    expect(v.current, isNull);
    expect(v.next, isEmpty);
  });

  test('ready state: idle, ready, idle again once cleared', () {
    final DateTime at = DateTime.utc(2026, 11, 17, 9);
    expect(roomView(_s(const <TicketEntity>[]), 'd1').ready, RoomReadyState.idle);
    expect(
      roomView(
        _s(
          const <TicketEntity>[],
          sig: <RoomSignalLite>[RoomSignalLite(doctorId: 'd1', readyAt: at)],
        ),
        'd1',
      ).ready,
      RoomReadyState.ready,
    );
    expect(
      roomView(
        _s(
          const <TicketEntity>[],
          sig: <RoomSignalLite>[
            RoomSignalLite(
              doctorId: 'd1',
              readyAt: at,
              clearedAt: at.add(const Duration(minutes: 1)),
            ),
          ],
        ),
        'd1',
      ).ready,
      RoomReadyState.idle,
    );
  });

  test("another doctor's signal does not make this room ready", () {
    final DateTime at = DateTime.utc(2026, 11, 17, 9);
    expect(
      roomView(
        _s(
          const <TicketEntity>[],
          sig: <RoomSignalLite>[RoomSignalLite(doctorId: 'd2', readyAt: at)],
        ),
        'd1',
      ).ready,
      RoomReadyState.idle,
    );
  });

  test('specs/011 T072: "marked away" only inside a part-of-a-day window', () {
    DeskSnapshot at(int minute) => DeskSnapshot(
      now: DateTime.utc(2026, 11, 17, 9),
      clinicMinute: minute,
      tickets: const <TicketEntity>[],
      dayStatuses: const <String, DoctorDayStatus>{
        'd1': DoctorDayStatus(
          doctorId: 'd1',
          branchId: 'b1',
          date: '2026-11-17',
          kind: DayStatusKind.absent,
          fromMin: 18 * 60,
          toMin: 22 * 60,
        ),
      },
    );
    expect(roomView(at(10 * 60), 'd1').away, isFalse);
    expect(roomView(at(19 * 60), 'd1').away, isTrue);
  });
}
