import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/patient_rules.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/patient_rules_page.dart';

import '../../helpers/pump_app.dart';

class _MockRulesCubit extends MockCubit<ClinicRulesState> implements ClinicRulesCubit {}

bool _hijri(WidgetTester t) =>
    t.widget<AppSegmented<bool>>(find.byKey(const ValueKey<String>('rules_hijri'))).value;

void main() {
  testWidgets('country SA sets Hijri on and the Iqama label; Undo restores', (
    WidgetTester tester,
  ) async {
    final _MockRulesCubit cubit = _MockRulesCubit();
    when(() => cubit.state).thenReturn(const ClinicRulesState(rules: ClinicRules()));
    await pumpComponent(
      tester,
      BlocProvider<ClinicRulesCubit>.value(value: cubit, child: const PatientRulesPage()),
      size: const Size(1366, 900),
    );
    await tester.pumpAndSettle();
    expect(_hijri(tester), isFalse);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('rules_country')),
        matching: find.byKey(const ValueKey<String>('app_select')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('settings.region.countries.SA'));
    await tester.pumpAndSettle();

    expect(_hijri(tester), isTrue);
    expect(find.byKey(const ValueKey<String>('rules_undo')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('rules_undo')));
    await tester.pumpAndSettle();
    expect(_hijri(tester), isFalse);
  });

  test('country SA defaults name the ID "Iqama"; Egypt does not', () {
    expect(
      PatientRules.defaultsFor('SA').labelFor('en', CountryProfile.of('SA')),
      contains('Iqama'),
    );
    expect(
      PatientRules.defaultsFor('EG').labelFor('en', CountryProfile.of('EG')),
      isNot(contains('Iqama')),
    );
  });
}
