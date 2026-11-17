import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';

import 'desk_fixtures.dart';

void main() {
  const BookingSettings st = BookingSettings(waitLimitMin: 30, lateAfterMin: 15);
  List<DoNowKind> kinds(DeskSnapshot s) => doNow(s, st).map((DoNowItem i) => i.kind).toList();

  test('nothing to do gives an empty list', () {
    expect(doNow(snap(), st), isEmpty);
  });

  test('doctor_ready needs a signal and someone waiting', () {
    final signal = RoomSignalLite(doctorId: 'd1', readyAt: t0);
    expect(kinds(snap(signals: [signal])), isEmpty);
    expect(
      kinds(
        snap(
          signals: [signal],
          tickets: [ticket('t1', arrived: DateTime.now())],
        ),
      ),
      contains(DoNowKind.doctorReady),
    );
  });

  test('room_empty: waiting patients, nobody inside, no signal', () {
    expect(kinds(snap(tickets: [ticket('t1', arrived: t0.add(const Duration(minutes: 55)))])), [
      DoNowKind.roomEmpty,
    ]);
    expect(
      kinds(
        snap(
          tickets: [
            ticket('t1', arrived: t0.add(const Duration(minutes: 55))),
            ticket('t2', status: TicketStatus.inRoom, arrived: t0.add(const Duration(minutes: 55))),
          ],
        ),
      ),
      isEmpty,
    );
  });

  test('to_pay: no invoice or a balance; paid in full disappears', () {
    UnpaidVisit v({bool inv = false, num paid = 0}) => UnpaidVisit(
      visitId: 'v1',
      contactId: 'c1',
      doctorId: 'd1',
      patientName: 'X',
      total: 100,
      hasInvoice: inv,
      paid: paid,
    );
    expect(kinds(snap(unpaid: [v()])), [DoNowKind.toPay]);
    expect(kinds(snap(unpaid: [v(inv: true, paid: 40)])), [DoNowKind.toPay]);
    expect(kinds(snap(unpaid: [v(inv: true, paid: 100)])), isEmpty);
  });

  test('to_pay: out with nothing recorded is a checkout; billed is a collect with the amount', () {
    const UnpaidVisit out = UnpaidVisit(
      visitId: '',
      appointmentId: 'a1',
      recorded: false,
      contactId: 'c1',
      doctorId: 'd1',
      patientName: 'X',
      total: 0,
    );
    final DoNowItem checkout = doNow(snap(unpaid: [out]), st).single;
    expect(checkout.action, DoNowAction.checkout);
    expect(checkout.subjectId, 'a1');
    // The doctor enters the services: reception has nothing to do yet.
    expect(doNow(snap(unpaid: [out]), st, workModeOf: (_) => 'doctor_records'), isEmpty);

    const UnpaidVisit billed = UnpaidVisit(
      visitId: 'v1',
      contactId: 'c1',
      doctorId: 'd1',
      patientName: 'X',
      total: 100,
      paid: 40,
      hasInvoice: true,
    );
    final DoNowItem collect = doNow(snap(unpaid: [billed]), st).single;
    expect(collect.action, DoNowAction.collect);
    expect(collect.amount, 60);
  });

  test('a late booking is a phone call; a long wait shows the queue', () {
    final DoNowItem late = doNow(snap(minute: 616, appts: [appt('a1', start: 600)]), st).single;
    expect(late.action, DoNowAction.call);
    expect(late.startsMin, 600);
    final DoNowItem wait = doNow(
      snap(
        tickets: [
          ticket('t1', status: TicketStatus.inRoom),
          ticket('t2'),
        ],
      ),
      st,
    ).single;
    expect(wait.kind, DoNowKind.longWait);
    expect(wait.action, DoNowAction.seeQueue);
    expect(wait.doctorId, 'd1');
  });

  test('confirm_tomorrow with the booking at hand is a phone call from the Desk', () {
    final DoNowItem i = doNow(
      snap(
        minute: 720,
        tomorrow: ['a9'],
        tomorrowAppts: [appt('a9', start: 600, date: '2026-11-18', name: 'Mona')],
      ),
      st,
    ).single;
    expect(i.action, DoNowAction.call);
    expect(i.label, 'Mona');
  });

  test('long_wait beyond wait_limit_min', () {
    // now = t0 + 60 min; arrived at t0 → 60 min waiting.
    final List<DoNowKind> k = kinds(
      snap(
        tickets: [
          ticket('t1', arrived: t0),
          ticket('t2', status: TicketStatus.inRoom),
        ],
      ),
    );
    expect(k, [DoNowKind.longWait]);
  });

  test('late_arrival past late_after_min', () {
    expect(kinds(snap(minute: 616, appts: [appt('a1', start: 600)])), [DoNowKind.lateArrival]);
    expect(kinds(snap(minute: 615, appts: [appt('a1', start: 600)])), isEmpty);
    expect(
      kinds(snap(minute: 700, appts: [appt('a1', start: 600, status: AppointmentStatus.arrived)])),
      isEmpty,
    );
  });

  test('complete_on_arrival, approval_pending, cash_not_opened', () {
    final fresh = DateTime.now();
    expect(
      kinds(
        snap(
          tickets: [
            ticket('t1', arrived: fresh),
            ticket('t2', status: TicketStatus.inRoom, arrived: fresh),
          ],
          needs: {'c1'},
        ),
      ),
      [DoNowKind.completeOnArrival],
    );
    expect(
      kinds(
        snap(
          approvals: [ApprovalLite(id: 'p1', createdAt: t0)],
        ),
      ),
      [DoNowKind.approvalPending],
    );
    expect(kinds(snap(cashClosed: true)), isEmpty);
    expect(kinds(snap(cashClosed: true, feeDue: true)), [DoNowKind.cashNotOpened]);
  });

  test('confirm_tomorrow only from 12:00', () {
    expect(kinds(snap(minute: 719, tomorrow: ['a9'])), isEmpty);
    expect(kinds(snap(minute: 720, tomorrow: ['a9'])), [DoNowKind.confirmTomorrow]);
  });

  test('ranked by kind then age; ids are stable', () {
    final s = snap(
      minute: 720,
      tomorrow: ['a9'],
      approvals: [ApprovalLite(id: 'p1', createdAt: t0)],
      unpaid: [
        UnpaidVisit(
          visitId: 'v2',
          contactId: 'c',
          doctorId: 'd1',
          patientName: 'B',
          total: 5,
          endedAt: t0.add(const Duration(minutes: 5)),
        ),
        UnpaidVisit(
          visitId: 'v1',
          contactId: 'c',
          doctorId: 'd1',
          patientName: 'A',
          total: 5,
          endedAt: t0,
        ),
      ],
    );
    final List<DoNowItem> items = doNow(s, st);
    expect(items.map((DoNowItem i) => i.id), [
      'to_pay:v1',
      'to_pay:v2',
      'approval_pending:p1',
      'confirm_tomorrow:a9',
    ]);
    expect(doNow(s, st).map((DoNowItem i) => i.id), items.map((DoNowItem i) => i.id));
  });
}
