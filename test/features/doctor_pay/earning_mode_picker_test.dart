import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/presentation/widgets/earning_mode_picker.dart';

import '../../helpers/pump_app.dart';

void main() {
  testWidgets('offers the clinic default first, explains the mode in force, and picks a mode', (
    WidgetTester tester,
  ) async {
    EarningMode? picked = EarningMode.onInvoice;
    int calls = 0;
    await pumpTranslatedComponent(
      tester,
      StatefulBuilder(
        builder: (BuildContext context, StateSetter set) {
          final EffectiveEarningMode inForce = EarningModes.resolve(doctor: picked);
          return Material(
            child: EarningModePicker(
              label: 'When the doctor earns',
              value: picked,
              inherited: const EffectiveEarningMode(
                EarningMode.onCollection,
                EarningModeLevel.clinic,
              ),
              explanation: EarningModeWords.explain(
                inForce.mode,
                doctor: 'Dr Ahmed',
                rate: EarningModeWords.rate(ShareKind.percent, 4000, const CurrencyCode('EGP', 2)),
              ),
              onChanged: (EarningMode? m) => set(() {
                picked = m;
                calls++;
              }),
            ),
          );
        },
      ),
      size: const Size(900, 900),
    );
    final Finder explanation = find.byKey(const ValueKey<String>('earning_mode_explanation'));
    expect(tester.widget<Text>(explanation).data, contains('Dr Ahmed'));
    expect(tester.widget<Text>(explanation).data, contains('40%'));
    expect(tester.widget<Text>(explanation).data, contains('whole case at once'));

    await tester.tap(find.byKey(const ValueKey<String>('app_select')));
    await tester.pumpAndSettle();
    // The inherited choice says what it is.
    expect(find.text('Clinic default (From each payment the patient makes)'), findsWidgets);
    await tester.tap(find.text('From each payment the patient makes').last);
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(picked, EarningMode.onCollection);
    expect(tester.widget<Text>(explanation).data, contains('of each payment the patient makes'));

    // Back to "as the clinic": null, and where it comes from is said.
    await tester.tap(find.byKey(const ValueKey<String>('app_select')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clinic default (From each payment the patient makes)').last);
    await tester.pumpAndSettle();
    expect(picked, isNull);
    expect(find.text('From: the clinic default'), findsOneWidget);
  });
}
