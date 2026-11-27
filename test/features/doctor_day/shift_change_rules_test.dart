import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_day/domain/entities/shift_change.dart';

// Review B item 4: the times are checked against the SCHEDULED hours (17:00–23:00 here), never the
// already-changed day, and a reason is required (specs/011 FR-005).
void main() {
  ShiftChange c({int? start, int? end, int? savedStart, int? savedEnd, String note = 'traffic'}) =>
      ShiftChange(
        doctorId: 'd',
        branchId: 'b',
        date: '2026-11-27',
        shiftStarts: 17 * 60,
        shiftEnds: 23 * 60,
        startMin: start,
        endsMin: end,
        savedStart: savedStart,
        savedEnd: savedEnd,
        note: note,
      );

  test('after "leaves 22:00" was saved, 22:30 and 23:00 (back) are allowed', () {
    expect(c(end: 22 * 60 + 30, savedEnd: 22 * 60).isValid, isTrue);
    expect(c(end: 23 * 60, savedEnd: 22 * 60).isValid, isTrue);
    expect(c(savedEnd: 22 * 60).isValid, isTrue);
  });

  test('the same values as saved are "nothing to save"', () {
    expect(c(end: 22 * 60, savedEnd: 22 * 60).problem, ShiftProblem.nothing);
    expect(c().problem, ShiftProblem.nothing);
    expect(c(start: 17 * 60).problem, ShiftProblem.nothing);
  });

  test('an earlier arrival after a recorded late start is allowed', () {
    expect(c(start: 17 * 60 + 30, savedStart: 18 * 60).isValid, isTrue);
  });

  test('outside the schedule names the bound that is wrong', () {
    expect(c(start: 16 * 60).problem, ShiftProblem.badStart);
    expect(c(start: 23 * 60).problem, ShiftProblem.badStart);
    expect(c(end: 23 * 60 + 30).problem, ShiftProblem.badEnd);
    expect(c(start: 20 * 60, end: 19 * 60).problem, ShiftProblem.badEnd);
  });

  test('a reason is required', () {
    expect(c(start: 18 * 60, note: ' ').problem, ShiftProblem.noReason);
  });

  test('the scheduled value is stored as "as scheduled" (null)', () {
    expect(c(start: 17 * 60, end: 22 * 60).effectiveStart, isNull);
    expect(c(start: 17 * 60, end: 23 * 60, savedEnd: 22 * 60).effectiveEnd, isNull);
  });
}
