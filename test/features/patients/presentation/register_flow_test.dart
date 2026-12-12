import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/services_locator.dart';

import '../../../helpers/fake_patients.dart';
import '../../../helpers/fake_session_repo.dart';
import '../../../helpers/pump_app.dart';

const ValueKey<String> _name = ValueKey<String>('register_name');
const ValueKey<String> _phone = ValueKey<String>('register_phone');

Finder _field(ValueKey<String> key) =>
    find.descendant(of: find.byKey(key), matching: find.byType(EditableText));

void main() {
  late FakePatientsRepo repo;

  setUp(() {
    DevTools.debugOverride = false;
    repo = registerFakeLocator();
  });
  tearDown(() async {
    DevTools.debugOverride = null;
    await getIt.reset();
  });

  Future<void> open(WidgetTester tester) => pumpApp(
    tester,
    router: AppRouter.create(),
    providers: <SingleChildWidget>[lockedSessionProvider()],
  );

  testWidgets('F2, name, Enter, phone, Enter registers with the keyboard only', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.pumpAndSettle();
    expect(find.text('Patient name'), findsOneWidget);
    // The cursor is already in the name field.
    expect(tester.widget<EditableText>(_field(_name)).focusNode.hasFocus, isTrue);

    tester.testTextInput.enterText('Mona Ali');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(tester.widget<EditableText>(_field(_phone)).focusNode.hasFocus, isTrue);
    tester.testTextInput.enterText('01012345678');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    // Several frames: the sheet slides out, then its route is removed.
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }

    expect(repo.patients.single.fullName, 'Mona Ali');
    expect(repo.patients.single.code, 'LOC-A-000001');
    expect(find.text('Patient name'), findsNothing, reason: 'sheet closed');
    expect(find.text('Mona Ali'), findsOneWidget, reason: 'row in the list');
    expect(find.text('Mona Ali registered · LOC-A-000001'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(find.text('Mona Ali registered · LOC-A-000001'), findsNothing, reason: 'toast leaves');
  });

  testWidgets('empty name: nothing saved, plain message, focus on the name', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('register_save')));
    await tester.pumpAndSettle();
    expect(repo.patients, isEmpty);
    expect(find.text("Enter the patient's name"), findsOneWidget);
    expect(tester.widget<EditableText>(_field(_name)).focusNode.hasFocus, isTrue);
    expect(find.text('Patient name'), findsOneWidget, reason: 'sheet stays open');
  });

  testWidgets('invalid phone keeps what was typed and explains', (WidgetTester tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
    await tester.pumpAndSettle();
    await tester.enterText(_field(_name), 'Omar');
    await tester.enterText(_field(_phone), '123');
    await tester.tap(find.byKey(const ValueKey<String>('register_save')));
    await tester.pumpAndSettle();
    expect(repo.patients, isEmpty);
    expect(find.textContaining('This phone number is not valid'), findsOneWidget);
    expect(find.text('Omar'), findsOneWidget);
    expect(find.text('123'), findsOneWidget);
  });

  testWidgets('Arabic-Indic digits are accepted', (WidgetTester tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
    await tester.pumpAndSettle();
    await tester.enterText(_field(_name), 'سارة');
    await tester.enterText(_field(_phone), '٠١٠١٢٣٤٥٦٧٩');
    await tester.tap(find.byKey(const ValueKey<String>('register_save')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.patients.single.phone, '+201012345679');
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('a double press on Save creates exactly one patient', (WidgetTester tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
    await tester.pumpAndSettle();
    await tester.enterText(_field(_name), 'Double Tap');
    await tester.enterText(_field(_phone), '01012345678');
    await tester.tap(find.byKey(const ValueKey<String>('register_save')));
    await tester.tap(find.byKey(const ValueKey<String>('register_save')), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(repo.patients.length, 1);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('Esc with nothing typed closes; with text it asks once', (WidgetTester tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Patient name'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
    await tester.pumpAndSettle();
    await tester.enterText(_field(_name), 'Half typed');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Discard what you typed?'), findsOneWidget);
    await tester.tap(find.text('Keep typing'));
    await tester.pumpAndSettle();
    expect(find.text('Half typed'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, discard'));
    await tester.pumpAndSettle();
    expect(find.text('Patient name'), findsNothing);
    expect(repo.patients, isEmpty);
  });

  testWidgets('F2 works again after the sheet was closed', (WidgetTester tester) async {
    await open(tester);
    for (int i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();
      expect(find.text('Patient name'), findsOneWidget, reason: 'round $i');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Patient name'), findsNothing);
    }
  });

  group('a similar name on another phone', () {
    Future<void> seedMona(WidgetTester tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
      await tester.pumpAndSettle();
      await tester.enterText(_field(_name), 'عبد الله سعيد');
      await tester.enterText(_field(_phone), '01012345678');
      await tester.tap(find.byKey(const ValueKey<String>('register_save')));
      await tester.pumpAndSettle(const Duration(seconds: 5));
    }

    Future<void> typeSimilar(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
      await tester.pumpAndSettle();
      await tester.enterText(_field(_name), 'عبدالله سعيد');
      await tester.enterText(_field(_phone), '01155555555');
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('warns, offers Open existing and Create anyway, and never blocks', (
      WidgetTester tester,
    ) async {
      await seedMona(tester);
      await typeSimilar(tester);
      expect(find.byKey(const ValueKey<String>('name_matches_panel')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('register_save')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey<String>('name_match_create_anyway')));
      await tester.tap(find.byKey(const ValueKey<String>('name_match_create_anyway')));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(repo.patients.length, 2, reason: 'Create anyway registers the new person');
    });

    testWidgets('Save once keeps the warning in view, Save again creates the patient', (
      WidgetTester tester,
    ) async {
      await seedMona(tester);
      await typeSimilar(tester);
      await tester.tap(find.byKey(const ValueKey<String>('register_save')));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(repo.patients.length, 1);
      expect(find.byKey(const ValueKey<String>('name_matches_panel')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('register_save')));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(repo.patients.length, 2);
    });

    testWidgets('Open existing leaves the sheet without creating anything', (
      WidgetTester tester,
    ) async {
      await seedMona(tester);
      await typeSimilar(tester);
      final Finder open = find.byKey(
        ValueKey<String>('name_match_open_${repo.patients.single.id}'),
      );
      await tester.ensureVisible(open);
      await tester.tap(open);
      await tester.pumpAndSettle();
      expect(repo.patients.length, 1);
      expect(find.text('Patient name'), findsNothing);
    });
  });

  group('a phone that is already registered', () {
    Future<void> seedMona(WidgetTester tester) async {
      await open(tester);
      await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
      await tester.pumpAndSettle();
      await tester.enterText(_field(_name), 'Mona Ali');
      await tester.enterText(_field(_phone), '01012345678');
      await tester.tap(find.byKey(const ValueKey<String>('register_save')));
      await tester.pumpAndSettle(const Duration(seconds: 5));
    }

    Future<void> typeSecond(WidgetTester tester, String name) async {
      await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
      await tester.pumpAndSettle();
      await tester.enterText(_field(_name), name);
      await tester.enterText(_field(_phone), '01012345678');
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
    }

    testWidgets('shows the people and both choices; family member saves and links', (
      WidgetTester tester,
    ) async {
      await seedMona(tester);
      await typeSecond(tester, 'Omar Ali');
      expect(find.byKey(const ValueKey<String>('phone_matches_panel')), findsOneWidget);
      expect(find.textContaining('Same person, or a family member?'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('register_save')), findsNothing);

      await tester.ensureVisible(find.byKey(const ValueKey<String>('family_member')));
      await tester.tap(find.byKey(const ValueKey<String>('family_member')));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(repo.patients.length, 2);
      expect(repo.patients.last.code, 'LOC-A-000002');
      expect(repo.patients.first.familyId, isNotNull);
      expect(repo.patients.first.familyId, repo.patients.last.familyId);
    });

    testWidgets('same person creates nothing and leaves the list', (WidgetTester tester) async {
      await seedMona(tester);
      await typeSecond(tester, 'Mona');
      final Finder same = find.byKey(ValueKey<String>('same_person_${repo.patients.single.id}'));
      await tester.ensureVisible(same);
      await tester.tap(same);
      await tester.pumpAndSettle();
      expect(repo.patients.length, 1);
      expect(find.text('Patient name'), findsNothing);
    });

    testWidgets('same name and same number asks once more', (WidgetTester tester) async {
      await seedMona(tester);
      await typeSecond(tester, 'mona  ali');
      await tester.ensureVisible(find.byKey(const ValueKey<String>('family_member')));
      await tester.tap(find.byKey(const ValueKey<String>('family_member')));
      await tester.pumpAndSettle();
      expect(find.text('Same name and same number'), findsOneWidget);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(repo.patients.length, 1);
    });

    testWidgets('pressing Enter fast cannot skip the question', (WidgetTester tester) async {
      await seedMona(tester);
      await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
      await tester.pumpAndSettle();
      await tester.enterText(_field(_name), 'Omar Ali');
      await tester.enterText(_field(_phone), '01012345678');
      await tester.tap(find.byKey(const ValueKey<String>('register_save')));
      await tester.pumpAndSettle();
      expect(repo.patients.length, 1, reason: 'not saved without a choice');
      expect(find.byKey(const ValueKey<String>('phone_matches_panel')), findsOneWidget);
    });
  });
}
