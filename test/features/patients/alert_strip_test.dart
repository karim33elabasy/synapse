import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/rules/alert_rules.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_alert_strip.dart';

import '../../helpers/pump_app.dart';

PatientAlert _alert(String id, AlertKind kind, String text) => PatientAlert(
  id: id,
  contactId: 'c1',
  kind: kind,
  text: text,
  recordedAt: DateTime.utc(2026, 1, 1),
);

void main() {
  final List<PatientAlert> alerts = <PatientAlert>[
    _alert('1', AlertKind.chronic, 'Diabetes type 2'),
    _alert('2', AlertKind.allergy, 'Penicillin'),
    _alert('3', AlertKind.medication, 'Warfarin'),
  ];

  group('AlertStrip.of', () {
    test('with permission: text lines in kind order, rest counted', () {
      final AlertStrip s = AlertStrip.of(alerts: alerts, canSeeDetails: true);
      expect(s.kindsOnly, isFalse);
      expect(s.lines, <String>['Penicillin', 'Warfarin']);
      expect(s.hidden, 1);
      expect(s.kinds, <AlertKind>[AlertKind.allergy, AlertKind.medication, AlertKind.chronic]);
    });

    test('without permission: kind words only, never the text', () {
      final AlertStrip s = AlertStrip.of(
        alerts: alerts,
        alertKinds: const <AlertKind>[AlertKind.chronic, AlertKind.allergy],
        canSeeDetails: false,
      );
      expect(s.kindsOnly, isTrue);
      expect(s.lines, isEmpty);
      expect(s.hidden, 0);
      expect(s.kinds, <AlertKind>[AlertKind.allergy, AlertKind.chronic]);
    });

    test('nothing to show when there are no alerts', () {
      expect(AlertStrip.of(canSeeDetails: true).isEmpty, isTrue);
      expect(AlertStrip.of(canSeeDetails: false).isEmpty, isTrue);
    });
  });

  group('widgets', () {
    testWidgets('strip shows the text lines and the +N more count', (WidgetTester tester) async {
      await pumpComponent(
        tester,
        PatientAlertStrip(strip: AlertStrip.of(alerts: alerts, canSeeDetails: true)),
      );
      expect(find.textContaining('Penicillin'), findsOneWidget);
      expect(find.textContaining('Warfarin'), findsOneWidget);
      expect(find.textContaining('Diabetes'), findsNothing);
      expect(find.textContaining(PatientsStrings.alertMore), findsOneWidget);
    });

    testWidgets('strip without permission hides the text', (WidgetTester tester) async {
      await pumpComponent(
        tester,
        PatientAlertStrip(
          strip: AlertStrip.of(
            alerts: alerts,
            alertKinds: const <AlertKind>[AlertKind.allergy],
            canSeeDetails: false,
          ),
        ),
      );
      expect(find.textContaining('Penicillin'), findsNothing);
      expect(find.textContaining(PatientsStrings.alertAllergy), findsOneWidget);
    });

    testWidgets('strip shows nothing when empty', (WidgetTester tester) async {
      await pumpComponent(tester, PatientAlertStrip(strip: AlertStrip.of(canSeeDetails: true)));
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('badge shows kind words, and nothing for no kinds', (WidgetTester tester) async {
      await pumpComponent(
        tester,
        const PatientAlertBadge(kinds: <AlertKind>[AlertKind.allergy, AlertKind.pregnancy]),
      );
      expect(find.textContaining(PatientsStrings.alertAllergy), findsOneWidget);
      await pumpComponent(tester, const PatientAlertBadge(kinds: <AlertKind>[]));
      expect(find.byType(Text), findsNothing);
    });
  });
}
