import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_rules.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';

void main() {
  final DateTime today = DateTime(2026, 11, 24);
  AbsenceDraft draft({
    DateTime? from,
    DateTime? to,
    int? fromMin,
    int? toMin,
    DayAbsenceReason reason = DayAbsenceReason.sick,
    String note = '',
    String? substitute,
  }) => AbsenceDraft(
    doctorId: 'hany',
    from: from ?? DateTime(2026, 11, 25),
    to: to ?? from ?? DateTime(2026, 11, 25),
    fromMin: fromMin,
    toMin: toMin,
    reason: reason,
    reasonText: note,
    defaultSubstituteId: substitute,
  );

  test('a future day with a reason is fine', () {
    expect(AbsenceRules.validate(draft(), today), isEmpty);
  });

  test('today is not in the past', () {
    expect(AbsenceRules.validate(draft(from: today), today), isEmpty);
  });

  test('inPast: starting yesterday', () {
    expect(
      AbsenceRules.validate(draft(from: DateTime(2026, 11, 23), to: today), today),
      contains(AbsenceProblem.inPast),
    );
  });

  test('toBeforeFrom', () {
    expect(
      AbsenceRules.validate(draft(from: DateTime(2026, 11, 27), to: DateTime(2026, 11, 25)), today),
      contains(AbsenceProblem.toBeforeFrom),
    );
  });

  test('tooLong: 91 days, 90 is fine', () {
    expect(
      AbsenceRules.validate(draft(from: today, to: DateTime(2026, 11, 24 + 90)), today),
      contains(AbsenceProblem.tooLong),
    );
    expect(
      AbsenceRules.validate(draft(from: today, to: DateTime(2026, 11, 24 + 89)), today),
      isEmpty,
    );
  });

  test('windowOnRange: part of a day over two days', () {
    expect(
      AbsenceRules.validate(draft(to: DateTime(2026, 11, 26), fromMin: 1080, toMin: 1320), today),
      contains(AbsenceProblem.windowOnRange),
    );
  });

  test('windowOrder: the end before the start, or one side missing', () {
    expect(
      AbsenceRules.validate(draft(fromMin: 1320, toMin: 1080), today),
      contains(AbsenceProblem.windowOrder),
    );
    expect(AbsenceRules.validate(draft(fromMin: 600), today), contains(AbsenceProblem.windowOrder));
    expect(AbsenceRules.validate(draft(fromMin: 1080, toMin: 1320), today), isEmpty);
  });

  test('reasonNoteMissing: other without a note', () {
    expect(AbsenceRules.validate(draft(reason: DayAbsenceReason.other), today), <AbsenceProblem>[
      AbsenceProblem.reasonNoteMissing,
    ]);
    expect(
      AbsenceRules.validate(draft(reason: DayAbsenceReason.other, note: 'Wedding'), today),
      isEmpty,
    );
  });

  test('substituteIsSelf', () {
    expect(AbsenceRules.validate(draft(substitute: 'hany'), today), <AbsenceProblem>[
      AbsenceProblem.substituteIsSelf,
    ]);
    expect(AbsenceRules.validate(draft(substitute: 'mona'), today), isEmpty);
  });
}
