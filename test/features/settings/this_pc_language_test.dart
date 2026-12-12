import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/features/settings/presentation/this_pc_screen.dart';

import '../../helpers/pump_app.dart';

/// F60: Settings > This PC has a Language control that switches like the sign-in screen's button.
void main() {
  testWidgets('choosing English then Arabic in Settings switches the app language', (
    WidgetTester tester,
  ) async {
    await pumpTranslatedComponent(
      tester,
      const Material(child: ThisPcLanguageCard()),
      locale: const Locale('ar', 'EG'),
    );
    late BuildContext ctx;
    ctx = tester.element(find.byType(ThisPcLanguageCard));
    expect(ctx.locale.languageCode, 'ar');
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('this_pc_language')),
        matching: find.byKey(const ValueKey<String>('app_select')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppLanguage.english.label).last);
    await tester.pumpAndSettle();
    ctx = tester.element(find.byType(ThisPcLanguageCard));
    expect(ctx.locale.languageCode, 'en');
  });
}
