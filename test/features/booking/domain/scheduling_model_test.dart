import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/entry_service.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/domain/rules/intake_rules.dart';
import 'package:synapse/features/booking/domain/rules/slot_grid.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';

int _t(int h, [int m = 0]) => h * 60 + m;

PeriodEntity _p(int from, int to, {String id = 'p', BookingPolicy? policy}) => PeriodEntity(
  id: id,
  scheduleId: 's',
  doctorId: 'd',
  branchId: 'b',
  weekday: 1,
  startsMin: from,
  endsMin: to,
  policy: policy,
);

ServiceEntity _svc(String id, ServiceType t, {int minutes = 30, int? slots, String dep = 'dep'}) =>
    ServiceEntity(
      id: id,
      departmentId: dep,
      serviceType: t,
      name: id,
      nameI18n: const <String, String>{},
      durationMin: minutes,
      slots: slots,
      isActive: true,
    );

AppointmentEntity _booked(int starts, int ends) => AppointmentEntity(
  id: 'a$starts',
  branchId: 'b',
  doctorId: 'd',
  contactId: 'c',
  kind: AppointmentKind.newVisit,
  source: AppointmentSource.desk,
  date: '2026-11-16',
  status: AppointmentStatus.booked,
  startsMin: starts,
  endsMin: ends,
);

void main() {
  group('SlotGrid', () {
    test('a service takes its own slots, else its length in whole slots (1 to 4)', () {
      expect(SlotGrid.slotsOf(_svc('a', ServiceType.procedure, slots: 3), 15), 3);
      expect(SlotGrid.slotsOf(_svc('b', ServiceType.procedure, minutes: 40), 15), 3);
      expect(SlotGrid.slotsOf(_svc('c', ServiceType.procedure, minutes: 180), 15), 4);
      expect(SlotGrid.slotsOf(null, 15), 1);
      expect(SlotGrid.minutesOf(_svc('d', ServiceType.procedure, slots: 2), 15), 30);
    });

    test('the estimated time of the n-th patient is one slot each', () {
      expect(SlotGrid.estimateFor(periodStartMin: _t(19), place: 4, slotMinutes: 15), _t(19, 45));
      expect(SlotGrid.estimateFor(periodStartMin: _t(19), place: 1, slotMinutes: 15), _t(19));
    });
  });

  group('FreeTimes on the grid', () {
    const BookingSettings grid15 = BookingSettings(defaultMinutes: 15);

    test('a two-slot visit needs two free slots in a row (no 15-minute orphans offered)', () {
      final List<FreeTime> f = FreeTimes.of(
        periods: <PeriodEntity>[_p(_t(18), _t(19))],
        booked: <AppointmentEntity>[_booked(_t(18, 15), _t(18, 30))],
        minutes: 30,
        settings: grid15,
      );
      expect(f.map((FreeTime t) => t.startsMin), <int>[_t(18, 30)]);
    });

    test(
      'a period that books by place offers no times; overlapping periods offer each time once',
      () {
        final List<FreeTime> f = FreeTimes.of(
          periods: <PeriodEntity>[
            _p(_t(9), _t(10), id: 'm', policy: BookingPolicy.period),
            _p(_t(18), _t(18, 30), id: 'e1'),
            _p(_t(18), _t(18, 30), id: 'e2'),
          ],
          booked: const <AppointmentEntity>[],
          minutes: 15,
          settings: grid15,
        );
        expect(f.map((FreeTime t) => t.startsMin), <int>[_t(18), _t(18, 15)]);
      },
    );

    test('past times are not offered today', () {
      final List<FreeTime> f = FreeTimes.of(
        periods: <PeriodEntity>[_p(_t(18), _t(19))],
        booked: const <AppointmentEntity>[],
        minutes: 15,
        settings: grid15,
        notBeforeMin: _t(18, 35),
      );
      expect(f.first.startsMin, _t(18, 45));
    });
  });

  group('IntakeRules', () {
    test('a fixed-time doctor without walk-ins between takes no walk-in', () {
      final WalkInVerdict v = IntakeRules.walkIn(
        settings: const BookingSettings(walkInsBetween: false),
        periods: <PeriodEntity>[_p(_t(18), _t(22))],
        nowMin: _t(19),
      );
      expect(v.refusal, WalkInRefusal.bookingsOnly);
    });

    test('the evening that is first come takes walk-ins even when the doctor books by time', () {
      final WalkInVerdict v = IntakeRules.walkIn(
        settings: const BookingSettings(walkInsBetween: false),
        periods: <PeriodEntity>[
          _p(_t(9), _t(12)),
          _p(_t(18), _t(22), id: 'e', policy: BookingPolicy.period),
        ],
        nowMin: _t(18, 30),
      );
      expect(v.refusal, isNull);
    });

    test('near the end (cut-off) or after the doctor left only "Add anyway" adds', () {
      const BookingSettings s = BookingSettings(walkInCutoffMin: 30);
      final List<PeriodEntity> day = <PeriodEntity>[_p(_t(18), _t(22))];
      expect(IntakeRules.walkIn(settings: s, periods: day, nowMin: _t(21)).refusal, isNull);
      final WalkInVerdict late = IntakeRules.walkIn(settings: s, periods: day, nowMin: _t(21, 40));
      expect(late.refusal, WalkInRefusal.afterCutoff);
      expect(late.lastMin, _t(21, 30));
      expect(late.canOverride, isTrue);
      expect(
        IntakeRules.walkIn(settings: s, periods: day, nowMin: _t(22, 10)).refusal,
        WalkInRefusal.dayOver,
      );
    });

    test('hours on other days but none today: refused, only a manager adds', () {
      final WalkInVerdict v = IntakeRules.walkIn(
        settings: const BookingSettings(policy: BookingPolicy.walkIn),
        periods: const <PeriodEntity>[],
        nowMin: _t(11),
        hasAnyHours: true,
      );
      expect(v.refusal, WalkInRefusal.dayOff);
      expect(v.needsManager, isTrue);
      expect(v.canOverride, isFalse, reason: 'not the plain "Add anyway" of the cut-off');
    });

    test('no hours set: the policy alone decides', () {
      expect(
        IntakeRules.walkIn(
          settings: const BookingSettings(policy: BookingPolicy.walkIn),
          periods: const <PeriodEntity>[],
          nowMin: _t(3),
        ).refusal,
        isNull,
      );
    });
  });

  group('EntryService', () {
    final List<ServiceEntity> offered = <ServiceEntity>[
      _svc('other-consult', ServiceType.consultation, dep: 'other'),
      _svc('consult', ServiceType.consultation),
      _svc('fu', ServiceType.followUp),
    ];

    test('a new visit opens with the consultation of the doctor\'s specialty', () {
      expect(EntryService.pick(offered: offered, departmentId: 'dep')?.id, 'consult');
    });

    test(
      'a reduced follow-up opens with the follow-up service, a full-fee one with the consultation',
      () {
        expect(
          EntryService.pick(
            offered: offered,
            departmentId: 'dep',
            followUp: true,
            fee: FollowUpFee.paid,
          )?.id,
          'fu',
        );
        expect(
          EntryService.pick(
            offered: offered,
            departmentId: 'dep',
            followUp: true,
            fee: FollowUpFee.full,
          )?.id,
          'consult',
        );
        expect(
          EntryService.pick(
            offered: offered,
            departmentId: 'dep',
            followUp: true,
            fee: FollowUpFee.free,
          ),
          isNull,
        );
      },
    );
  });
}
