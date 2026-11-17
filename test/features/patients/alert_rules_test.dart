import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/patients/domain/rules/alert_rules.dart';

PatientAlert _a(String id, AlertKind k, String text, {DateTime? recheck}) => PatientAlert(
  id: id,
  contactId: 'c',
  kind: k,
  text: text,
  recordedAt: DateTime.utc(2026, 1, 1),
  recheckOn: recheck,
);

void main() {
  group('AlertRule', () {
    test('pregnancy only for female', () {
      expect(AlertRule.canAdd(AlertKind.pregnancy, PatientGender.female), isTrue);
      expect(AlertRule.canAdd(AlertKind.pregnancy, PatientGender.male), isFalse);
      expect(AlertRule.canAdd(AlertKind.pregnancy, null), isFalse);
      expect(AlertRule.canAdd(AlertKind.allergy, PatientGender.male), isTrue);
    });

    test('needsRecheck only for a due pregnancy', () {
      final DateTime today = DateTime.utc(2026, 6, 1);
      expect(
        AlertRule.needsRecheck(_a('1', AlertKind.pregnancy, 'x', recheck: today), today),
        isTrue,
      );
      expect(
        AlertRule.needsRecheck(
          _a('1', AlertKind.pregnancy, 'x', recheck: DateTime.utc(2026, 7, 1)),
          today,
        ),
        isFalse,
      );
      expect(
        AlertRule.needsRecheck(_a('1', AlertKind.allergy, 'x', recheck: today), today),
        isFalse,
      );
    });

    test('recheckDate adds months and clamps the day', () {
      expect(AlertRule.recheckDate(DateTime.utc(2026, 1, 31), 1), DateTime.utc(2026, 2, 28));
      expect(AlertRule.recheckDate(DateTime.utc(2026, 3, 15), 10), DateTime.utc(2027, 1, 15));
      expect(AlertRule.recheckDate(DateTime.utc(2026, 5, 10), 12), DateTime.utc(2027, 5, 10));
    });
  });

  group('AlertStrip', () {
    final List<PatientAlert> alerts = <PatientAlert>[
      _a('1', AlertKind.other, 'Latex'),
      _a('2', AlertKind.chronic, 'Diabetes'),
      _a('3', AlertKind.allergy, 'Penicillin'),
    ];

    test('with details: ordered, two lines, rest counted', () {
      final AlertStrip s = AlertStrip.of(alerts: alerts, canSeeDetails: true);
      expect(s.lines, <String>['Penicillin', 'Diabetes']);
      expect(s.hidden, 1);
      expect(s.kinds, <AlertKind>[AlertKind.allergy, AlertKind.chronic, AlertKind.other]);
      expect(s.kindsOnly, isFalse);
    });

    test('without details: kind words only', () {
      final AlertStrip s = AlertStrip.of(alerts: alerts, canSeeDetails: false);
      expect(s.lines, isEmpty);
      expect(s.kinds.first, AlertKind.allergy);
      expect(s.kindsOnly, isTrue);
      expect(s.isEmpty, isFalse);
    });

    test('never empty when alertKinds is not empty', () {
      final AlertStrip s = AlertStrip.of(
        alertKinds: const <AlertKind>[AlertKind.pregnancy, AlertKind.allergy, AlertKind.allergy],
        canSeeDetails: true,
      );
      expect(s.isEmpty, isFalse);
      expect(s.kinds, <AlertKind>[AlertKind.allergy, AlertKind.pregnancy]);
    });

    test('empty when nothing is known', () {
      expect(AlertStrip.of(canSeeDetails: true).isEmpty, isTrue);
    });
  });
}
