import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_rules.dart';
import 'package:synapse/features/doctor_day/presentation/manager/absence_form_cubit.dart';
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

  group('change (US6)', () {
    const AbsenceEntity started = AbsenceEntity(
      id: 'a',
      doctorId: 'hany',
      fromDate: '2026-11-22',
      toDate: '2026-11-28',
      reason: DayAbsenceReason.sick,
    );
    test('shorten or extend the end, never before today', () {
      expect(
        AbsenceRules.validateChange(started, DateTime(2026, 11, 22), DateTime(2026, 11, 24), today),
        isEmpty,
      );
      expect(
        AbsenceRules.validateChange(started, DateTime(2026, 11, 22), DateTime(2026, 11, 23), today),
        <AbsenceProblem>[AbsenceProblem.inPast],
      );
    });
    test('the first day moves only later, only while ahead', () {
      expect(
        AbsenceRules.validateChange(started, DateTime(2026, 11, 25), DateTime(2026, 11, 28), today),
        <AbsenceProblem>[AbsenceProblem.inPast],
      );
      const AbsenceEntity ahead = AbsenceEntity(
        id: 'b',
        doctorId: 'hany',
        fromDate: '2026-11-26',
        toDate: '2026-11-28',
        reason: DayAbsenceReason.sick,
      );
      expect(
        AbsenceRules.validateChange(ahead, DateTime(2026, 11, 27), DateTime(2026, 11, 28), today),
        isEmpty,
      );
      expect(
        AbsenceRules.validateChange(ahead, DateTime(2026, 11, 25), DateTime(2026, 11, 28), today),
        <AbsenceProblem>[AbsenceProblem.inPast],
      );
    });
  });

  test('join (US6): the form offers an open absence the new days follow, same branches', () {
    const AbsenceEntity open = AbsenceEntity(
      id: 'a',
      doctorId: 'hany',
      fromDate: '2026-11-25',
      toDate: '2026-11-26',
      reason: DayAbsenceReason.sick,
      branchIds: <String>['b1'],
    );
    AbsenceDraft d(DateTime from, DateTime to, {List<String>? branches = const <String>['b1']}) =>
        AbsenceDraft(
          doctorId: 'hany',
          from: from,
          to: to,
          reason: DayAbsenceReason.sick,
          branchIds: branches,
        );
    final List<AbsenceEntity> all = <AbsenceEntity>[open];
    expect(AbsenceFormCubit.joinable(d(DateTime(2026, 11, 27), DateTime(2026, 11, 28)), all), open);
    expect(AbsenceFormCubit.joinable(d(DateTime(2026, 11, 26), DateTime(2026, 11, 26)), all), open);
    expect(
      AbsenceFormCubit.joinable(d(DateTime(2026, 11, 28), DateTime(2026, 11, 29)), all),
      isNull,
    );
    expect(
      AbsenceFormCubit.joinable(d(DateTime(2026, 11, 24), DateTime(2026, 11, 26)), all),
      isNull,
    );
    expect(
      AbsenceFormCubit.joinable(
        d(DateTime(2026, 11, 27), DateTime(2026, 11, 28), branches: null),
        all,
      ),
      isNull,
    );
  });
}
