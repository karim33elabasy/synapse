import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_lock_screen.dart';
import 'package:synapse/core/widgets/app_person_tile.dart';
import 'package:synapse/core/widgets/app_pin_field.dart';
import 'package:synapse/core/widgets/app_pin_pad.dart';

import '../helpers/pump_app.dart';

String _t(Locale l, String en, String ar) => l.languageCode == 'ar' ? ar : en;

/// Goldens for the lock-screen components in light/dark x Arabic/English.
void main() {
  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    final Locale l = combo.locale;

    testWidgets('pin field and pad ${combo.name}', (WidgetTester tester) async {
      await pumpComponent(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AppPinField(value: '', onChanged: (_) {}, autofocus: false),
            const SizedBox(height: AppSizes.s16),
            AppPinField(value: '2580', onChanged: (_) {}, autofocus: false),
            const SizedBox(height: AppSizes.s16),
            AppPinField(
              value: '',
              onChanged: (_) {},
              autofocus: false,
              errorText: _t(l, 'Wrong PIN. 3 tries left.', 'الرقم السري غلط. فاضل 3 محاولات.'),
            ),
            const SizedBox(height: AppSizes.s16),
            AppPinField(value: '', onChanged: (_) {}, autofocus: false, blocked: true),
            const SizedBox(height: AppSizes.s16),
            AppPinField(value: '', onChanged: (_) {}, autofocus: false, enabled: false),
            const SizedBox(height: AppSizes.s24),
            AppPinPad(
              onDigit: (_) {},
              onBackspace: () {},
              onSubmit: () {},
              backspaceLabel: 'x',
              submitLabel: 'y',
            ),
          ],
        ),
        locale: l,
        dark: combo.dark,
        size: const Size(460, 700),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/components_pin_${combo.name}.png'),
      );
    });

    // Review D item 8: the two start panels on a wide window, with the real words.
    for (final ({String key, LockBrand brand}) b in <({String key, LockBrand brand})>[
      (key: 'product', brand: const ProductBrand()),
      (
        key: 'clinic',
        brand: ClinicBrand(
          name: _t(l, 'Nile Dental Center', 'مركز النيل لطب الأسنان'),
          branchName: _t(l, 'Maadi', 'المعادي'),
          greeting: _t(l, 'Good morning', 'صباح الخير'),
          syncLine: _t(l, 'Up to date · 3 min ago', 'متزامن · من 3 دقيقة'),
          dailyIndex: 1,
        ),
      ),
    ]) {
      testWidgets('brand panel ${b.key} ${combo.name}', (WidgetTester tester) async {
        await pumpTranslatedComponent(
          tester,
          AppLockScreen(
            heading: BrandConstants.productName,
            brand: b.brand,
            title: _t(l, 'Sign in', 'تسجيل الدخول'),
            child: const SizedBox(height: 160),
          ),
          locale: l,
          dark: combo.dark,
          size: const Size(1440, 900),
        );
        await tester.pump(const Duration(milliseconds: 600));
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('images/brand_panel_${b.key}_${combo.name}.png'),
        );
      });
    }

    testWidgets('person tiles and lock frame ${combo.name}', (WidgetTester tester) async {
      await pumpComponent(
        tester,
        AppLockScreen(
          heading: _t(l, 'Nile Dental', 'نيل لطب الأسنان'),
          title: _t(l, 'Who is working?', 'مين اللي شغّال؟'),
          intro: _t(
            l,
            'Choose your name, then type your PIN.',
            'اختاري اسمك وبعدين اكتبي الرقم السري.',
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSizes.s8,
            children: <Widget>[
              AppPersonTile(
                name: _t(l, 'Mona Ali', 'منى علي'),
                roleLabel: _t(l, 'Receptionist', 'موظفة الاستقبال'),
                selected: true,
                onPressed: () {},
              ),
              AppPersonTile(
                name: _t(l, 'Hala Samir', 'هالة سمير'),
                roleLabel: _t(l, 'Owner', 'صاحب العيادة'),
                onPressed: () {},
              ),
              AppPersonTile(
                name: _t(l, 'Omar Adel', 'عمر عادل'),
                blockedLabel: _t(l, 'Sign in again', 'سجّلي دخول تاني'),
                onPressed: () {},
              ),
            ],
          ),
        ),
        locale: l,
        dark: combo.dark,
        size: const Size(760, 640),
      );
      // The step fades in: show it after the entrance, so the picture holds the tiles.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/components_lock_${combo.name}.png'),
      );
    });
  }

  group('AppPinField input', () {
    Future<void> pump(
      WidgetTester tester,
      String value,
      void Function(String) onChanged, {
      void Function(String)? onSubmitted,
      bool blocked = false,
    }) {
      return pumpComponent(
        tester,
        AppPinField(value: value, onChanged: onChanged, onSubmitted: onSubmitted, blocked: blocked),
      );
    }

    testWidgets('digits, numpad digits and backspace edit the value; Enter submits at 4+', (
      WidgetTester tester,
    ) async {
      String value = '';
      String? submitted;
      Future<void> build() =>
          pump(tester, value, (String v) => value = v, onSubmitted: (String v) => submitted = v);
      await build();
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      expect(value, '2');
      await build();
      await tester.sendKeyEvent(LogicalKeyboardKey.numpad5);
      expect(value, '25');
      await build();
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      expect(value, '2');
      value = '2580';
      await build();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(submitted, '2580');
    });

    testWidgets(
      'Enter does nothing below the minimum, letters are ignored, six digits is the cap',
      (WidgetTester tester) async {
        String value = '123';
        String? submitted;
        await pump(
          tester,
          value,
          (String v) => value = v,
          onSubmitted: (String v) => submitted = v,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        expect(submitted, isNull);
        expect(value, '123');
        value = '123456';
        await pump(tester, value, (String v) => value = v);
        await tester.sendKeyEvent(LogicalKeyboardKey.digit7);
        expect(value, '123456');
      },
    );

    testWidgets('a blocked field takes no input; digits are never rendered', (
      WidgetTester tester,
    ) async {
      String value = '';
      await pump(tester, value, (String v) => value = v, blocked: true);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      expect(value, '');
      await pump(tester, '2580', (_) {});
      expect(find.text('2'), findsNothing);
      expect(find.text('2580'), findsNothing);
      expect(find.byKey(const ValueKey<String>('pin_dot_3')), findsOneWidget);
    });
  });

  testWidgets('the pad sends digits, backspace and submit', (WidgetTester tester) async {
    final List<String> log = <String>[];
    await pumpComponent(
      tester,
      AppPinPad(
        onDigit: (String d) => log.add('d$d'),
        onBackspace: () => log.add('b'),
        onSubmit: () => log.add('s'),
        backspaceLabel: 'Delete',
        submitLabel: 'Unlock',
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('pin_key_2')));
    await tester.tap(find.byKey(const ValueKey<String>('pin_key_0')));
    await tester.tap(find.byKey(const ValueKey<String>('pin_key_backspace')));
    await tester.tap(find.byKey(const ValueKey<String>('pin_key_submit')));
    expect(log, <String>['d2', 'd0', 'b', 's']);
  });
}
