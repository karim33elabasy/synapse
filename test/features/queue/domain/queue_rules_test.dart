import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';

int _t(int h, [int m = 0]) => h * 60 + m;

TicketEntity _ticket(
  String no,
  double due, {
  bool onTime = false,
  bool urgent = false,
  bool pinned = false,
}) => TicketEntity(
  id: no,
  appointmentId: 'a$no',
  branchId: 'b',
  doctorId: 'd',
  contactId: 'c$no',
  date: '2026-11-16',
  ticketNo: no,
  dueKey: due,
  status: TicketStatus.waiting,
  bookedOnTime: onTime,
  urgent: urgent,
  pinned: pinned,
);

AppointmentEntity _appt(int? starts, {AppointmentKind kind = AppointmentKind.newVisit}) =>
    AppointmentEntity(
      id: 'a',
      branchId: 'b',
      doctorId: 'd',
      contactId: 'c',
      kind: kind,
      source: AppointmentSource.desk,
      date: '2026-11-16',
      status: AppointmentStatus.booked,
      startsMin: starts,
      endsMin: starts == null ? null : starts + 30,
    );

ClinicNow _at(int minutes) => ClinicNow(date: DateTime(2026, 11, 16), minutes: minutes);

// Spec User Story 4: A booked at 18:30 came early, B walked in at 18:10, C is urgent.
final TicketEntity _a = _ticket('A-1', _t(18, 30).toDouble(), onTime: true);
final TicketEntity _b = _ticket('A-2', _t(18, 10).toDouble());
final TicketEntity _c = _ticket('A-3', _t(18, 20).toDouble(), urgent: true);

List<String> _order(QueueRule rule, int minute) => QueueOrder.of(
  <TicketEntity>[_a, _b, _c],
  rule,
  minute,
).map((TicketEntity t) => t.ticketNo).toList();

void main() {
  test('DueKey: on time gives the booked start, late or walk-in gives the arrival', () {
    expect(DueKey.at(a: _appt(_t(18, 30)), arrival: _at(_t(18)), lateAfterMin: 15), (
      key: _t(18, 30).toDouble(),
      onTime: true,
    ));
    expect(DueKey.at(a: _appt(_t(18, 30)), arrival: _at(_t(18, 50)), lateAfterMin: 15), (
      key: _t(18, 50).toDouble(),
      onTime: false,
    ));
    expect(
      DueKey.at(
        a: _appt(null, kind: AppointmentKind.walkIn),
        arrival: _at(_t(18, 10)),
        lateAfterMin: 15,
      ).onTime,
      isFalse,
    );
  });

  test('first due, first served: urgent first, then by due time', () {
    expect(_order(QueueRule.firstDue, _t(18, 15)), <String>['A-3', 'A-2', 'A-1']);
  });

  test('booked when due: the booked patient goes first once the booked time comes', () {
    expect(_order(QueueRule.bookedWhenDue, _t(18, 15)), <String>['A-3', 'A-2', 'A-1']);
    expect(_order(QueueRule.bookedWhenDue, _t(18, 30)), <String>['A-3', 'A-1', 'A-2']);
  });

  test('booked always: booked patients before walk-ins', () {
    expect(_order(QueueRule.bookedAlways, _t(18, 15)), <String>['A-3', 'A-1', 'A-2']);
  });

  test('keyBetween lands between its neighbours, open ends go one minute out', () {
    expect(QueueOrder.keyBetween(10, 20), 15);
    expect(QueueOrder.keyBetween(null, 20), 19);
    expect(QueueOrder.keyBetween(10, null), 11);
  });

  test('a ticket moved by hand keeps its place under booked when due', () {
    // At 18:40 A (booked 18:30) is due and first; B is moved above it by hand.
    final double key = QueueOrder.keyBetween(
      null,
      QueueOrder.effectiveKey(_a, QueueRule.bookedWhenDue, _t(18, 40)),
    );
    final TicketEntity moved = _b.copyWith(dueKey: key, pinned: true);
    List<String> at(int minute) => QueueOrder.of(
      <TicketEntity>[_a, moved],
      QueueRule.bookedWhenDue,
      minute,
    ).map((TicketEntity t) => t.ticketNo).toList();
    expect(at(_t(18, 40)), <String>['A-2', 'A-1']);
    expect(at(_t(19, 30)), <String>['A-2', 'A-1']);
  });

  test('called again later goes just after the next patient', () {
    final List<TicketEntity> ordered = <TicketEntity>[
      _ticket('A-1', 10),
      _ticket('A-2', 20),
      _ticket('A-3', 30),
    ];
    expect(
      QueueOrder.afterNext(ordered.skip(1).toList(), ordered.first, QueueRule.firstDue, 0),
      25,
    );
  });
}
