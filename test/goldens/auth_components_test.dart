import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_password_field.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

import '../helpers/pump_app.dart';

String _t(Locale l, String en, String ar) => l.languageCode == 'ar' ? ar : en;

/// Goldens for the slice 002 sign-in components in light/dark x Arabic/English.
void main() {
  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    final Locale l = combo.locale;

    testWidgets('sign-in fields ${combo.name}', (WidgetTester tester) async {
      final TextEditingController password = TextEditingController(text: 'secret-pass');
      addTearDown(password.dispose);
      await pumpComponent(
        tester,
        SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppTextField(
                label: _t(l, 'Sign-in name', 'اسم الدخول'),
                hint: _t(
                  l,
                  'Letters and digits, for example mona.ali',
                  'حروف وأرقام، مثال: mona.ali',
                ),
                ltr: true,
                controller: TextEditingController(text: 'mona.ali'),
              ),
              const SizedBox(height: AppSizes.s16),
              AppPasswordField(
                label: _t(l, 'Password', 'كلمة السر'),
                showLabel: _t(l, 'Show password', 'أظهري كلمة السر'),
                hideLabel: _t(l, 'Hide password', 'اخفي كلمة السر'),
                controller: password,
              ),
              const SizedBox(height: AppSizes.s16),
              AppPasswordField(
                label: _t(l, 'Password', 'كلمة السر'),
                showLabel: _t(l, 'Show password', 'أظهري كلمة السر'),
                hideLabel: _t(l, 'Hide password', 'اخفي كلمة السر'),
                errorText: _t(l, 'At least 8 characters', '8 حروف على الأقل'),
              ),
              const SizedBox(height: AppSizes.s16),
              AppPasswordField(
                label: _t(l, 'Password', 'كلمة السر'),
                showLabel: 'x',
                hideLabel: 'y',
                enabled: false,
              ),
            ],
          ),
        ),
        locale: l,
        dark: combo.dark,
        size: const Size(440, 520),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/components_password_${combo.name}.png'),
      );
    });

    testWidgets('info rows ${combo.name}', (WidgetTester tester) async {
      await pumpComponent(
        tester,
        SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AppInfoRow(
                label: _t(l, 'Clinic', 'العيادة'),
                value: _t(l, 'Nile Dental', 'نيل لطب الأسنان'),
              ),
              AppInfoRow(
                label: _t(l, 'PC name', 'اسم الجهاز'),
                value: _t(l, 'Reception 2', 'الاستقبال 2'),
              ),
              AppInfoRow(label: _t(l, 'PC code', 'كود الجهاز'), value: 'MN-B', ltrValue: true),
              AppInfoRow(
                label: _t(l, 'App version', 'نسخة التطبيق'),
                value: '0.2.0',
                ltrValue: true,
              ),
            ],
          ),
        ),
        locale: l,
        dark: combo.dark,
        size: const Size(440, 300),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/components_info_row_${combo.name}.png'),
      );
    });
  }

  testWidgets('the password is hidden until the eye is pressed', (WidgetTester tester) async {
    await pumpComponent(
      tester,
      const SizedBox(
        width: 360,
        child: AppPasswordField(label: 'Password', showLabel: 'Show', hideLabel: 'Hide'),
      ),
    );
    expect(tester.widget<EditableText>(find.byType(EditableText)).obscureText, isTrue);
    await tester.tap(find.byTooltip('Show'));
    await tester.pump();
    expect(tester.widget<EditableText>(find.byType(EditableText)).obscureText, isFalse);
    expect(find.byTooltip('Hide'), findsOneWidget);
  });
}
