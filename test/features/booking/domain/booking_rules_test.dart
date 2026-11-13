import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/booking_rules.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

int _t(int h, [int m = 0]) => h * 60 + m;

const PeriodEntity _evening = PeriodEntity(
  id: 'p',
  scheduleId: 's',
  doctorId: 'd',
  branchId: 'b',
  weekday: 1,
  startsMin: 18 * 60,
  endsMin: 20 * 60,
);

AppointmentEntity _booked(int starts, int ends, {AppointmentStatus s = AppointmentStatus.booked}) =>
    AppointmentEntity(
      id: 'a$starts',
      branchId: 'b',
      doctorId: 'd',
      contactId: 'c',
      kind: AppointmentKind.newVisit,
      source: AppointmentSource.desk,
      date: '2026-11-16',
      status: s,
      startsMin: starts,
      endsMin: ends,
    );

List<int> _starts(List<FreeTime> f) => f.map((FreeTime t) => t.startsMin).toList();

void main() {
  test('FreeTimes steps by the service length and stops at the end of the period', () {
    final List<FreeTime> f = FreeTimes.of(
      periods: <PeriodEntity>[_evening],
      booked: const <AppointmentEntity>[],
      minutes: 45,
      settings: const BookingSettings(),
    );
    expect(_starts(f), <int>[_t(18), _t(18, 45)]);
  });

  test('FreeTimes skips a live booking and ignores a cancelled one', () {
    final List<FreeTime> f = FreeTimes.of(
      periods: <PeriodEntity>[_evening],
      booked: <AppointmentEntity>[
        _booked(_t(18, 30), _t(19)),
        _booked(_t(19), _t(19, 30), s: AppointmentStatus.cancelled),
      ],
      minutes: 30,
      settings: const BookingSettings(),
    );
    expect(_starts(f), <int>[_t(18), _t(19), _t(19, 30)]);
  });

  test('FreeTimes stops at the maximum, or marks times over it when allowed', () {
    final List<AppointmentEntity> two = <AppointmentEntity>[
      _booked(_t(18), _t(18, 30)),
      _booked(_t(18, 30), _t(19)),
    ];
    expect(
      FreeTimes.of(
        periods: <PeriodEntity>[_evening],
        booked: two,
        minutes: 30,
        settings: const BookingSettings(maxPerPeriod: 2),
      ),
      isEmpty,
    );
    final List<FreeTime> over = FreeTimes.of(
      periods: <PeriodEntity>[_evening],
      booked: two,
      minutes: 30,
      settings: const BookingSettings(maxPerPeriod: 2, allowOver: true),
    );
    expect(over.every((FreeTime t) => t.overLimit), isTrue);
    expect(over, hasLength(2));
  });

  test('the status machine refuses changes after done and allows arrival', () {
    expect(AppointmentStatusRules.can(AppointmentStatus.done, AppointmentAction.cancel), isNotNull);
    expect(AppointmentStatusRules.can(AppointmentStatus.done, AppointmentAction.arrive), isNotNull);
    expect(
      AppointmentStatusRules.can(AppointmentStatus.confirmed, AppointmentAction.arrive),
      isNull,
    );
  });

  test('follow-up inside and outside the window', () {
    final DateTime day = DateTime(2026, 11, 20);
    expect(FollowUp.isFollowUp(lastDone: DateTime(2026, 11, 10), day: day, days: 14), isTrue);
    expect(FollowUp.isFollowUp(lastDone: DateTime(2026, 10, 1), day: day, days: 14), isFalse);
    expect(FollowUp.isFollowUp(day: day, days: 14), isFalse);
  });

  test('NextWorkingDay skips days with no bookings', () {
    final DateTime thursday = DateTime(2026, 11, 12);
    expect(
      NextWorkingDay.of(today: thursday, bookedDays: <DateTime>{DateTime(2026, 11, 14, 18)}),
      DateTime(2026, 11, 14),
    );
    expect(NextWorkingDay.of(today: thursday, bookedDays: <DateTime>{}), isNull);
  });

  test('ClashFinder marks overlapping bookings of one doctor made on two PCs', () {
    AppointmentEntity on(String id, String device, int starts) => AppointmentEntity(
      id: id,
      branchId: 'b',
      doctorId: 'd',
      contactId: 'c$id',
      kind: AppointmentKind.newVisit,
      source: AppointmentSource.desk,
      date: '2026-11-16',
      status: AppointmentStatus.booked,
      startsMin: starts,
      endsMin: starts + 30,
      deviceId: device,
    );
    expect(
      ClashFinder.ids(<AppointmentEntity>[
        on('x', 'pc1', _t(18)),
        on('y', 'pc2', _t(18, 15)),
        on('z', 'pc1', _t(19)),
      ]),
      <String>{'x', 'y'},
    );
  });
}
