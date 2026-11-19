import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/when_closed.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/period_entity.dart';
import 'package:synapse/features/doctors/domain/rules/day_status_rules.dart';

PeriodEntity _p(String id, int from, int to) => PeriodEntity(
  id: id,
  scheduleId: 's',
  doctorId: 'doc-1',
  branchId: 'br-1',
  weekday: 3,
  startsMin: from,
  endsMin: to,
);

void main() {
  const DoctorDayStatus whole = DoctorDayStatus(
    doctorId: 'doc-1',
    branchId: 'br-1',
    date: '2026-11-25',
    kind: DayStatusKind.absent,
    reason: DayAbsenceReason.sick,
  );
  final DoctorDayStatus evening = whole.copyWith(fromMin: 18 * 60, toMin: 22 * 60);
  final List<PeriodEntity> periods = <PeriodEntity>[_p('m', 600, 840), _p('e', 1080, 1320)];

  group('a whole-day absence', () {
    test('hides every period and refuses any booking as away', () {
      expect(DayStatusRules.openPeriods(periods, whole), isEmpty);
      expect(DayStatusRules.refuseNew(whole, liveCount: 0, startsMin: 600), DayRefusal.away);
      expect(DayStatusRules.refuseNew(whole, liveCount: 0, urgent: true), DayRefusal.away);
      expect(DayStatusRules.canTakeNext(whole, WhenClosed.keepBooked, nowMin: 600), isFalse);
    });
  });

  group('part of a day', () {
    test('hides only the periods that overlap the window', () {
      expect(DayStatusRules.openPeriods(periods, evening).map((PeriodEntity p) => p.id), <String>[
        'm',
      ]);
    });

    test('refuses a time or a period inside, accepts the morning', () {
      expect(DayStatusRules.refuseNew(evening, liveCount: 0, startsMin: 600, endsMin: 615), isNull);
      expect(
        DayStatusRules.refuseNew(evening, liveCount: 0, startsMin: 1110, endsMin: 1125),
        DayRefusal.away,
      );
      expect(
        DayStatusRules.refuseNew(evening, liveCount: 0, periodStartsMin: 1080, periodEndsMin: 1320),
        DayRefusal.away,
      );
      expect(DayStatusRules.refuseNew(evening, liveCount: 0, nowMin: 700), isNull);
    });

    test('takes the next patient outside the window only', () {
      expect(DayStatusRules.canTakeNext(evening, WhenClosed.keepBooked, nowMin: 700), isTrue);
      expect(DayStatusRules.canTakeNext(evening, WhenClosed.keepBooked, nowMin: 1100), isFalse);
    });
  });

  group('start and end of the shift', () {
    const DoctorDayStatus late = DoctorDayStatus(
      doctorId: 'doc-1',
      branchId: 'br-1',
      date: '2026-11-25',
      kind: DayStatusKind.available,
      startMin: 660,
      endsMin: 1200,
    );

    test('bound the periods', () {
      final List<PeriodEntity> open = DayStatusRules.openPeriods(periods, late);
      expect(open.first.startsMin, 660);
      expect(open.last.endsMin, 1200);
    });

    test('refuse a time before the start or after the end', () {
      expect(
        DayStatusRules.refuseNew(late, liveCount: 0, startsMin: 600, endsMin: 615),
        DayRefusal.startsLate,
      );
      expect(
        DayStatusRules.refuseNew(late, liveCount: 0, startsMin: 1190, endsMin: 1205),
        DayRefusal.leaves,
      );
      expect(DayStatusRules.refuseNew(late, liveCount: 0, startsMin: 700, endsMin: 715), isNull);
    });
  });

  test('the old "leaves at" rows still cut the day', () {
    const DoctorDayStatus leaves = DoctorDayStatus(
      doctorId: 'doc-1',
      branchId: 'br-1',
      date: '2026-11-25',
      kind: DayStatusKind.leavesAt,
      leavesAtMin: 900,
    );
    expect(DayStatusRules.openPeriods(periods, leaves).map((PeriodEntity p) => p.id), <String>[
      'm',
    ]);
    expect(DayStatusRules.refuseNew(leaves, liveCount: 0, nowMin: 910), DayRefusal.leaves);
  });
}
