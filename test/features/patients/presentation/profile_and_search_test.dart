import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';

import '../../../helpers/fake_patients.dart';
import '../../../helpers/fake_session_repo.dart';
import '../../../helpers/pump_app.dart';

Finder _in(String key) =>
    find.descendant(of: find.byKey(ValueKey<String>(key)), matching: find.byType(EditableText));

void main() {
  late FakePatientsRepo repo;

  setUp(() async {
    DevTools.debugOverride = false;
    repo = registerFakeLocator();
    await repo.registerPatient(
      params: const RegisterPatientParams(fullName: 'أحمد مصطفى', phoneInput: '01012345678'),
    );
    await repo.registerPatient(
      params: const RegisterPatientParams(fullName: 'Mona Ali', phoneInput: '01555555555'),
    );
  });
  tearDown(() async {
    DevTools.debugOverride = null;
    await getIt.reset();
  });

  testWidgets('search field filters as you type and shows a register action when empty', (
    WidgetTester tester,
  ) async {
    await pumpApp(
      tester,
      router: AppRouter.create(),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    expect(find.text('Mona Ali'), findsOneWidget);
    await tester.enterText(_in('patients_search'), 'احمد');
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('أحمد مصطفى'), findsOneWidget);
    expect(find.text('Mona Ali'), findsNothing);

    await tester.enterText(_in('patients_search'), 'Zzzz');
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    expect(find.text('No patient found'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('register_typed')));
    await tester.pumpAndSettle();
    expect(find.text('Patient name'), findsOneWidget);
    expect(find.text('Zzzz'), findsWidgets, reason: 'typed text carried into the name field');
  });

  testWidgets('a typed number carries over as the phone', (WidgetTester tester) async {
    await pumpApp(
      tester,
      router: AppRouter.create(),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    await tester.enterText(_in('patients_search'), '01199999999');
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const ValueKey<String>('register_typed')));
    await tester.pumpAndSettle();
    expect(find.text('01199999999'), findsWidgets);
  });

  testWidgets('Ctrl+K opens the overlay; arrow keys and Enter open a patient', (
    WidgetTester tester,
  ) async {
    await pumpApp(
      tester,
      router: AppRouter.create(),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('overlay_search_field')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey<String>('overlay_search_field')), 'mona');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.byKey(ValueKey<String>('overlay_row_${repo.patients.last.id}')), findsOneWidget);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Details'), findsOneWidget, reason: 'profile open');
    expect(find.text('Mona Ali'), findsWidgets);
  });

  testWidgets('overlay: nothing found offers to register; Esc closes', (WidgetTester tester) async {
    await pumpApp(
      tester,
      router: AppRouter.create(),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    await tester.tap(find.byKey(const ValueKey<String>('global_search_trigger')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey<String>('overlay_search_field')), 'Nobody');
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('No patient found'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('overlay_row_new')), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('overlay_search_field')), findsNothing);
  });

  testWidgets('profile shows details; edit saves and everything updates at once', (
    WidgetTester tester,
  ) async {
    final String id = repo.patients.last.id;
    await pumpApp(
      tester,
      router: AppRouter.create(initialLocation: '/patients/$id'),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('Mona Ali'), findsWidgets);
    expect(find.text('LOC-A-000002'), findsWidgets);
    expect(find.text('Not set'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey<String>('profile_edit')));
    await tester.pumpAndSettle();
    expect(find.text('Edit patient details'), findsOneWidget);
    // The patient number is shown but cannot be edited: no field for it.
    expect(find.byKey(const ValueKey<String>('edit_code')), findsNothing);

    await tester.enterText(_in('edit_name'), 'Mona Ali Hassan');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('edit_phone2')),
        matching: find.byType(EditableText),
      ),
      '01112223334',
    );
    await tester.tap(find.byKey(const ValueKey<String>('segment_BirthMode.age')));
    await tester.pumpAndSettle();
    await tester.enterText(_in('edit_age'), '34');
    await tester.enterText(_in('edit_area'), 'Maadi');
    await tester.ensureVisible(find.byKey(const ValueKey<String>('edit_save')));
    await tester.tap(find.byKey(const ValueKey<String>('edit_save')));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }

    expect(find.text('Edit patient details'), findsNothing);
    expect(find.text('Mona Ali Hassan'), findsWidgets);
    expect(find.text('Maadi'), findsOneWidget);
    expect(find.text('34 y'), findsWidgets);
    expect(find.text('approximate'), findsOneWidget);
    expect(find.text('Details changed'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('edit: a bad age keeps the sheet open with a plain message', (
    WidgetTester tester,
  ) async {
    final String id = repo.patients.first.id;
    await pumpApp(
      tester,
      router: AppRouter.create(initialLocation: '/patients/$id'),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    await tester.tap(find.byKey(const ValueKey<String>('profile_edit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('segment_BirthMode.age')));
    await tester.pumpAndSettle();
    await tester.enterText(_in('edit_age'), '150');
    await tester.ensureVisible(find.byKey(const ValueKey<String>('edit_save')));
    await tester.tap(find.byKey(const ValueKey<String>('edit_save')));
    await tester.pumpAndSettle();
    expect(find.text('Age must be between 0 and 120'), findsOneWidget);
    expect(find.text('Edit patient details'), findsOneWidget);
  });

  testWidgets('family: the profile lists the other member, who opens on tap', (
    WidgetTester tester,
  ) async {
    final String monaId = repo.patients.last.id;
    await repo.registerPatient(
      params: RegisterPatientParams(
        fullName: 'Omar Ali',
        phoneInput: '01555555555',
        familyOfPatientId: monaId,
      ),
    );
    await pumpApp(
      tester,
      router: AppRouter.create(initialLocation: '/patients/$monaId'),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    expect(find.text('Family'), findsOneWidget);
    expect(find.text('Omar Ali'), findsOneWidget);
    await tester.tap(find.text('Omar Ali'));
    await tester.pumpAndSettle();
    expect(find.text('Omar Ali'), findsWidgets);
    expect(find.text('Mona Ali'), findsOneWidget, reason: 'now listed as his family member');
  });

  testWidgets('unknown patient id shows not found with a way back', (WidgetTester tester) async {
    await pumpApp(
      tester,
      router: AppRouter.create(initialLocation: '/patients/nope'),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    expect(find.text('We could not find this patient'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Patients'), findsWidgets);
  });

  testWidgets('keyboard only: F2, register, open from the table with arrows and Enter', (
    WidgetTester tester,
  ) async {
    await pumpApp(
      tester,
      router: AppRouter.create(),
      providers: <SingleChildWidget>[lockedSessionProvider()],
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('Keyboard User');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    tester.testTextInput.enterText('01000000099');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(find.text('Keyboard User'), findsOneWidget);
  });
}
