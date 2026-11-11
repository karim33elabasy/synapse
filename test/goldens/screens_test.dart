import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';

import '../helpers/fake_patients.dart';
import '../helpers/pump_app.dart';

/// Whole-screen pictures. They are the visual record of each story and guard the layout.
void main() {
  setUp(() {
    DevTools.debugOverride = false;
    registerFakeLocator();
  });
  tearDown(() async {
    DevTools.debugOverride = null;
    await getIt.reset();
  });

  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    testWidgets('shell empty patients ${combo.name}', (
      WidgetTester tester,
    ) async {
      await pumpApp(
        tester,
        router: AppRouter.create(),
        locale: combo.locale,
        mode: combo.dark ? ThemeModeSetting.dark : ThemeModeSetting.light,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/shell_empty_${combo.name}.png'),
      );
    });
  }

  testWidgets('shell at tablet width ar', (WidgetTester tester) async {
    await pumpApp(
      tester,
      router: AppRouter.create(),
      locale: const Locale('ar'),
      size: const Size(800, 768),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('images/shell_tablet_ar.png'),
    );
  });

  Future<void> seed(FakePatientsRepo repo) async {
    const List<(String, String)> people = <(String, String)>[
      ('أحمد مصطفى', '01012345678'),
      ('فاطمة الزهراء محمود', '01198765432'),
      ('Mohamed Ahmed', '01234567890'),
      ('منى علي', '01555555555'),
      ('عمر علي', '01555555555'),
      ('Sara Ibrahim', '01000011122'),
    ];
    for (final (String, String) p in people) {
      await repo.registerPatient(
        params: RegisterPatientParams(fullName: p.$1, phoneInput: p.$2),
      );
    }
  }

  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    testWidgets('patients list ${combo.name}', (WidgetTester tester) async {
      await seed(getIt<PatientsRepo>() as FakePatientsRepo);
      await pumpApp(
        tester,
        router: AppRouter.create(),
        locale: combo.locale,
        mode: combo.dark ? ThemeModeSetting.dark : ThemeModeSetting.light,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/patients_list_${combo.name}.png'),
      );
    });

    testWidgets('register sheet with shared phone ${combo.name}', (
      WidgetTester tester,
    ) async {
      await seed(getIt<PatientsRepo>() as FakePatientsRepo);
      await pumpApp(
        tester,
        router: AppRouter.create(
          initialLocation: '/patients/new?phone=01555555555',
        ),
        locale: combo.locale,
        mode: combo.dark ? ThemeModeSetting.dark : ThemeModeSetting.light,
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/register_shared_phone_${combo.name}.png'),
      );
    });
  }

  testWidgets('register sheet with errors ar', (WidgetTester tester) async {
    await pumpApp(
      tester,
      router: AppRouter.create(initialLocation: '/patients/new'),
      locale: const Locale('ar'),
    );
    await tester.tap(find.byKey(const ValueKey<String>('register_save')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('images/register_errors_ar.png'),
    );
  });

  testWidgets('search with no result en', (WidgetTester tester) async {
    await seed(getIt<PatientsRepo>() as FakePatientsRepo);
    await pumpApp(tester, router: AppRouter.create());
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('patients_search')),
        matching: find.byType(EditableText),
      ),
      'Zzz',
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('images/search_no_result_en.png'),
    );
  });
}
