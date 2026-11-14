import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';

void main() {
  final DateTime visit = DateTime(2026, 11, 1);

  test('the doctor wins over the specialty, which wins over the clinic', () {
    const FollowUpPolicy clinic = FollowUpPolicy(days: 14);
    const FollowUpPolicy dental = FollowUpPolicy(days: 7);
    expect(FollowUpPolicy.resolve(specialty: dental, clinic: clinic).days, 7);
    expect(FollowUpPolicy.resolve(clinic: clinic).days, 14);
    expect(
      FollowUpPolicy.fromMap(<String, dynamic>{'days': 3}),
      isNull,
      reason: 'no mode = inherit',
    );
  });

  test('auto: a follow-up inside the days, a new visit after them', () {
    const FollowUpPolicy p = FollowUpPolicy(days: 14);
    final LastVisit last = LastVisit(date: visit);
    final VisitAdvice inside = VisitKindAdvisor.advise(
      policy: p,
      last: last,
      day: DateTime(2026, 11, 15),
    );
    expect(inside.kind, AppointmentKind.followUp);
    expect(inside.free, isTrue);
    final VisitAdvice after = VisitKindAdvisor.advise(
      policy: p,
      last: last,
      day: DateTime(2026, 11, 16),
    );
    expect(after.kind, AppointmentKind.newVisit);
    expect(after.reason, AdviceReason.followUpEnded);
  });

  test('doctor decides: only with a grant, and paid when the doctor said so', () {
    const FollowUpPolicy p = FollowUpPolicy(mode: FollowUpMode.doctorDecides);
    expect(
      VisitKindAdvisor.advise(
        policy: p,
        last: LastVisit(date: visit),
        day: visit,
      ).reason,
      AdviceReason.doctorGaveNone,
    );
    final VisitAdvice granted = VisitKindAdvisor.advise(
      policy: p,
      last: LastVisit(date: visit, grantUntil: DateTime(2026, 12, 1), grantFee: FollowUpFee.paid),
      day: DateTime(2026, 11, 20),
    );
    expect(granted.kind, AppointmentKind.followUp);
    expect(granted.free, isFalse);
  });

  test('free follow-ups used up are suggested as paid; none means always new; first visit', () {
    const FollowUpPolicy p = FollowUpPolicy(maxFree: 1);
    final VisitAdvice used = VisitKindAdvisor.advise(
      policy: p,
      last: LastVisit(date: visit, followUpsUsed: 1),
      day: DateTime(2026, 11, 5),
    );
    expect(used.reason, AdviceReason.freeUsedUp);
    expect(used.free, isFalse);
    expect(
      VisitKindAdvisor.advise(
        policy: const FollowUpPolicy(mode: FollowUpMode.none),
        last: LastVisit(date: visit),
        day: visit,
      ).kind,
      AppointmentKind.newVisit,
    );
    expect(
      VisitKindAdvisor.advise(policy: p, last: null, day: visit).reason,
      AdviceReason.firstVisit,
    );
  });
}
