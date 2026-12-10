import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/entities/schedule_entity.dart';
import 'package:synapse/features/doctors/domain/rules/period_rules.dart';
import 'package:synapse/features/doctors/domain/rules/schedule_resolver.dart';

PeriodEntity _p({int weekday = 1, required int startsMin, required int endsMin, String id = 'p'}) =>
    PeriodEntity(
      id: id,
      scheduleId: 's',
      doctorId: 'd',
      branchId: 'b',
      weekday: weekday,
      startsMin: startsMin,
      endsMin: endsMin,
    );

int _t(int h, [int m = 0]) => h * 60 + m;

ScheduleEntity _dated(String id, DateTime from, DateTime to) =>
    ScheduleEntity(id: id, doctorId: 'd', kind: ScheduleKind.dated, validFrom: from, validTo: to);

void main() {
  group('overlap', () {
    test('same day: 17:00-20:00 and 19:00-21:00 overlap; back to back do not', () {
      expect(
        PeriodRules.overlaps(
          _p(startsMin: _t(17), endsMin: _t(20)),
          _p(startsMin: _t(19), endsMin: _t(21)),
        ),
        isTrue,
      );
      expect(
        PeriodRules.overlaps(
          _p(startsMin: _t(17), endsMin: _t(18)),
          _p(startsMin: _t(18), endsMin: _t(19)),
        ),
        isFalse,
      );
    });

    test('Thursday 18:00-01:00 overlaps Friday 00:30-02:00', () {
      final PeriodEntity thu = _p(weekday: 4, startsMin: _t(18), endsMin: _t(1));
      final PeriodEntity fri = _p(weekday: 5, startsMin: _t(0, 30), endsMin: _t(2));
      expect(PeriodRules.overlaps(thu, fri), isTrue);
    });

    test('Sunday 23:00-01:00 overlaps Monday 00:30-01:30 (the week wraps)', () {
      final PeriodEntity sun = _p(weekday: 7, startsMin: _t(23), endsMin: _t(1));
      final PeriodEntity mon = _p(weekday: 1, startsMin: _t(0, 30), endsMin: _t(1, 30));
      expect(PeriodRules.overlaps(sun, mon), isTrue);
    });
  });

  group('validate', () {
    test('a period of 16 hours 05 minutes is refused', () {
      final Failure? f = PeriodRules.validate(_p(startsMin: _t(8), endsMin: _t(0, 5)));
      expect(f?.messageKey, DoctorsStrings.validationPeriodLength);
    });

    test('a 10-minute period is refused', () {
      final Failure? f = PeriodRules.validate(_p(startsMin: _t(10), endsMin: _t(10, 10)));
      expect(f?.messageKey, DoctorsStrings.validationPeriodLength);
    });

    test('a time off the 5-minute step is refused', () {
      final Failure? f = PeriodRules.validate(_p(startsMin: _t(10, 3), endsMin: _t(11)));
      expect(f?.messageKey, DoctorsStrings.validationPeriodStep);
    });

    test('17:00-23:00 is valid', () {
      expect(PeriodRules.validate(_p(startsMin: _t(17), endsMin: _t(23))), isNull);
    });
  });

  group('schedules', () {
    test('a dated schedule wins inside its range only; outside it the regular week applies', () {
      final ScheduleEntity regular = const ScheduleEntity(
        id: 'r',
        doctorId: 'd',
        kind: ScheduleKind.regular,
      );
      final ScheduleEntity ramadan = _dated('x', DateTime(2026, 2, 18), DateTime(2026, 3, 19));
      final List<ScheduleEntity> all = <ScheduleEntity>[regular, ramadan];
      expect(ScheduleResolver.inForce(all, DateTime(2026, 3, 1)), ramadan);
      expect(ScheduleResolver.inForce(all, DateTime(2026, 3, 19)), ramadan);
      expect(ScheduleResolver.inForce(all, DateTime(2026, 3, 20)), regular);
    });

    test(
      'two dated ranges sharing a day overlap; touching ranges that do not share a day do not',
      () {
        final ScheduleEntity a = _dated('a', DateTime(2026, 3, 1), DateTime(2026, 3, 10));
        final ScheduleEntity b = _dated('b', DateTime(2026, 3, 10), DateTime(2026, 3, 20));
        final ScheduleEntity c = _dated('c', DateTime(2026, 3, 11), DateTime(2026, 3, 20));
        expect(ScheduleResolver.datedOverlap(a, b), isTrue);
        expect(ScheduleResolver.datedOverlap(a, c), isFalse);
      },
    );

    test('a dated schedule is in use from its first day, the regular week always', () {
      final ScheduleEntity future = _dated('f', DateTime(2026, 4, 1), DateTime(2026, 4, 5));
      expect(ScheduleResolver.isInUse(future, DateTime(2026, 3, 31)), isFalse);
      expect(ScheduleResolver.isInUse(future, DateTime(2026, 4, 1)), isTrue);
      expect(
        ScheduleResolver.isInUse(
          const ScheduleEntity(id: 'r', doctorId: 'd', kind: ScheduleKind.regular),
          DateTime(2020),
        ),
        isTrue,
      );
    });
  });

  group('day view', () {
    final DoctorEntity doc = DoctorEntity.fake(id: 'd1', departmentId: 'dent');
    final ScheduleEntity regular = const ScheduleEntity(
      id: 'reg',
      doctorId: 'd1',
      kind: ScheduleKind.regular,
    );
    PeriodEntity period(String id, int weekday, int starts, int ends) => PeriodEntity(
      id: id,
      scheduleId: 'reg',
      doctorId: 'd1',
      branchId: 'b1',
      weekday: weekday,
      startsMin: starts,
      endsMin: ends,
    );

    test('a period now, later and finished, grouped at 18:00 on a Monday', () {
      final List<DoctorDay> day = ScheduleResolver.dayView(
        doctors: <DoctorEntity>[doc],
        schedules: <ScheduleEntity>[regular],
        periods: <PeriodEntity>[
          period('early', 1, _t(8), _t(12)),
          period('now', 1, _t(17), _t(23)),
          period('late', 1, _t(20), _t(21)),
        ],
        branchId: 'b1',
        date: DateTime(2026, 11, 16),
        nowMinutes: _t(18),
      );
      expect(day.map((DoctorDay d) => d.period.id), <String>['now', 'late', 'early']);
      expect(day.map((DoctorDay d) => d.group), <DayGroup>[
        DayGroup.now,
        DayGroup.later,
        DayGroup.finished,
      ]);
    });

    test('a period from the day before that runs past midnight counts until it ends', () {
      // Sunday 23:00 to 01:00 Monday: at 00:30 on Monday it is still on.
      final List<DoctorDay> at0030 = ScheduleResolver.dayView(
        doctors: <DoctorEntity>[doc],
        schedules: <ScheduleEntity>[regular],
        periods: <PeriodEntity>[period('night', 7, _t(23), _t(1))],
        branchId: 'b1',
        date: DateTime(2026, 11, 16),
        nowMinutes: _t(0, 30),
      );
      expect(at0030.single.group, DayGroup.now);
      expect(at0030.single.endsMin, _t(1));

      final List<DoctorDay> at0200 = ScheduleResolver.dayView(
        doctors: <DoctorEntity>[doc],
        schedules: <ScheduleEntity>[regular],
        periods: <PeriodEntity>[period('night', 7, _t(23), _t(1))],
        branchId: 'b1',
        date: DateTime(2026, 11, 16),
        nowMinutes: _t(2),
      );
      expect(at0200.single.group, DayGroup.finished);
    });

    test(
      'a dated schedule on the day replaces the regular week; a doctor of another branch is left out',
      () {
        final ScheduleEntity ramadan = ScheduleEntity(
          id: 'rm',
          doctorId: 'd1',
          kind: ScheduleKind.dated,
          validFrom: DateTime(2026, 11, 15),
          validTo: DateTime(2026, 11, 20),
        );
        final List<DoctorDay> day = ScheduleResolver.dayView(
          doctors: <DoctorEntity>[doc],
          schedules: <ScheduleEntity>[regular, ramadan],
          periods: <PeriodEntity>[
            period('regular-mon', 1, _t(9), _t(10)),
            PeriodEntity(
              id: 'rm-mon',
              scheduleId: 'rm',
              doctorId: 'd1',
              branchId: 'b1',
              weekday: 1,
              startsMin: _t(20),
              endsMin: _t(22),
            ),
          ],
          branchId: 'b1',
          date: DateTime(2026, 11, 16),
          nowMinutes: _t(12),
        );
        expect(day.map((DoctorDay d) => d.period.id), <String>['rm-mon']);

        final List<DoctorDay> otherBranch = ScheduleResolver.dayView(
          doctors: <DoctorEntity>[doc],
          schedules: <ScheduleEntity>[regular],
          periods: <PeriodEntity>[period('p', 1, _t(9), _t(10))],
          branchId: 'b2',
          date: DateTime(2026, 11, 16),
          nowMinutes: _t(12),
        );
        expect(otherBranch, isEmpty);
      },
    );
  });
}
