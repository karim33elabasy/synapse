import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';
import 'package:synapse/core/utils/dev_tools.dart';

import '../helpers/pump_app.dart';

/// Whole-screen pictures. They are the visual record of each story and guard the layout.
void main() {
  setUp(() => DevTools.debugOverride = false);
  tearDown(() => DevTools.debugOverride = null);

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
}
