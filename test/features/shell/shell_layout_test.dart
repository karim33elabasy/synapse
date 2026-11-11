import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/shell/presentation/widgets/app_rail.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/pump_app.dart';

void main() {
  setUp(() {
    DevTools.debugOverride = false;
    registerFakeLocator();
  });
  tearDown(() async {
    DevTools.debugOverride = null;
    await getIt.reset();
  });

  for (final Locale locale in const <Locale>[Locale('ar'), Locale('en')]) {
    for (final double width in <double>[1366, 1024, 800]) {
      testWidgets('shell at $width in ${locale.languageCode} has no overflow', (
        WidgetTester tester,
      ) async {
        await pumpApp(
          tester,
          router: AppRouter.create(),
          locale: locale,
          size: Size(width, 768),
        );
        expect(tester.takeException(), isNull);
        final double railWidth = tester.getSize(find.byType(AppRail)).width;
        expect(railWidth, width >= 1280 ? 232 : 72);
        final double railLeft = tester.getTopLeft(find.byType(AppRail)).dx;
        if (locale.languageCode == 'ar') {
          expect(
            railLeft,
            width - railWidth,
            reason: 'rail sits on the right in Arabic',
          );
        } else {
          expect(railLeft, 0);
        }
      });
    }
  }

  testWidgets('opens on Patients; Calendar shows coming soon with a way back', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, router: AppRouter.create());
    expect(find.text('No patients yet'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('rail_calendar')));
    await tester.pumpAndSettle();
    expect(find.text('This part is coming soon'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('coming_soon_back')));
    await tester.pumpAndSettle();
    expect(find.text('No patients yet'), findsOneWidget);
  });

  testWidgets('language switch changes every label and mirrors the layout', (
    WidgetTester tester,
  ) async {
    await pumpApp(
      tester,
      router: AppRouter.create(),
      locale: const Locale('ar'),
    );
    expect(find.text('المرضى'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey<String>('language_switch')));
    await tester.pumpAndSettle();
    expect(find.text('Patients'), findsWidgets);
    expect(find.text('المرضى'), findsNothing);
    expect(tester.getTopLeft(find.byType(AppRail)).dx, 0);
  });

  testWidgets('appearance switch turns the app dark', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, router: AppRouter.create());
    expect(
      Theme.of(tester.element(find.byType(AppRail))).brightness,
      Brightness.light,
    );
    await tester.tap(find.byKey(const ValueKey<String>('theme_switch')));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(AppRail))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('status says work is saved on this device', (
    WidgetTester tester,
  ) async {
    await pumpApp(tester, router: AppRouter.create());
    expect(find.text('Saved on this device'), findsOneWidget);
  });

  testWidgets('an unknown address shows the not-found page inside the shell', (
    WidgetTester tester,
  ) async {
    await pumpApp(
      tester,
      router: AppRouter.create(initialLocation: '/coming-soon/nonsense'),
    );
    expect(find.text('We could not find this page'), findsOneWidget);
  });
}
