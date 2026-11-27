import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

import 'desk_fixtures.dart';

DeskSnapshot _day({
  required int minute,
  DoctorDayStatus? status,
  List<AppointmentEntity> appts = const <AppointmentEntity>[],
  List<AppointmentEntity> tomorrow = const <AppointmentEntity>[],
}) => DeskSnapshot(
  now: t0,
  clinicMinute: minute,
  doctors: const <DoctorLite>[
    DoctorLite(id: 'd1', name: 'Dr Hany', startMin: 18 * 60, endMin: 22 * 60),
  ],
  appts: appts,
  dayStatuses: <String, DoctorDayStatus>{'d1': ?status},
  unconfirmedTomorrow: <String>[for (final AppointmentEntity a in tomorrow) a.id],
  tomorrowAppts: tomorrow,
);

List<DoNowItem> _items(DeskSnapshot s, BookingSettings st) => doNow(s, st);

void main() {
  const BookingSettings check = BookingSettings(attendanceCheck: true, lateAfterMin: 15);

  test('the attendance card shows from an hour before the start and turns urgent when late', () {
    expect(_items(_day(minute: 16 * 60 + 30), check), isEmpty);
    final DoNowItem card = _items(_day(minute: 17 * 60 + 10), check).single;
    expect(card.kind, DoNowKind.doctorArrival);
    expect(card.action, DoNowAction.doctorArrived);
    expect(card.overdue, isFalse);
    expect(_items(_day(minute: 18 * 60 + 20), check).single.overdue, isTrue);
  });

  test('no card once arrived, when the option is off, or for an absent doctor', () {
    final DoctorDayStatus arrived = DoctorDayStatus(
      doctorId: 'd1',
      branchId: 'b1',
      date: '2026-11-17',
      kind: DayStatusKind.available,
      arrivedAt: t0,
    );
    expect(_items(_day(minute: 18 * 60, status: arrived), check), isEmpty);
    expect(_items(_day(minute: 18 * 60), const BookingSettings()), isEmpty);
    final DoctorDayStatus away = DoctorDayStatus.fake(kind: DayStatusKind.absent).copyWith();
    expect(
      _items(
        _day(
          minute: 18 * 60,
          status: DoctorDayStatus(
            doctorId: 'd1',
            branchId: 'b1',
            date: away.date,
            kind: DayStatusKind.absent,
            reason: away.reason,
          ),
        ),
        check,
      ),
      isEmpty,
    );
  });

  test('a late start moves the card with it', () {
    const DoctorDayStatus late = DoctorDayStatus(
      doctorId: 'd1',
      branchId: 'b1',
      date: '2026-11-17',
      kind: DayStatusKind.available,
      startMin: 19 * 60,
    );
    expect(_items(_day(minute: 18 * 60 + 20, status: late), check).single.overdue, isFalse);
  });

  test('a doctor who confirms the same day: today\'s bookings before their time', () {
    const BookingSettings same = BookingSettings(confirmBookings: ConfirmBookings.sameDay);
    final List<DoNowItem> l = _items(
      _day(
        minute: 10 * 60,
        appts: <AppointmentEntity>[
          appt('a1', start: 19 * 60),
          appt('a2', start: 9 * 60),
        ],
      ),
      same,
    );
    expect(
      l.where((DoNowItem i) => i.kind == DoNowKind.confirmToday).map((DoNowItem i) => i.subjectId),
      <String>['a1'],
    );
  });

  test('tomorrow\'s calls only for doctors who confirm the day before', () {
    final List<AppointmentEntity> tomorrow = <AppointmentEntity>[
      appt('t1', start: 600, date: '2026-11-18'),
    ];
    expect(
      _items(_day(minute: 13 * 60, tomorrow: tomorrow), const BookingSettings()).single.kind,
      DoNowKind.confirmTomorrow,
    );
    expect(
      _items(
        _day(minute: 13 * 60, tomorrow: tomorrow),
        const BookingSettings(confirmBookings: ConfirmBookings.none),
      ),
      isEmpty,
    );
  });
}
