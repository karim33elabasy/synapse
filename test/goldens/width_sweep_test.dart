import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_lock_screen.dart';
import 'package:synapse/core/widgets/app_person_tile.dart';

import '../helpers/pump_app.dart';

String _t(Locale l, String en, String ar) => l.languageCode == 'ar' ? ar : en;

/// The lock screen at the two narrower PC widths of specs/020 T086 (the 760 picture lives in
/// `lock_components_test.dart`): the vault figure shrinks with the height, the tiles stay in one column.
void main() {
  const List<({String tag, Size size})> sizes = <({String tag, Size size})>[
    (tag: '1024', size: Size(1024, 768)),
    (tag: '800', size: Size(800, 600)),
    (tag: '1707', size: Size(1707, 900)),
    (tag: '1093', size: Size(1093, 800)),
  ];
  for (final ({String tag, Size size}) s in sizes) {
    for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
      final Locale l = combo.locale;
      testWidgets('lock screen ${s.tag} ${combo.name}', (WidgetTester tester) async {
        await pumpTranslatedComponent(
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
              ],
            ),
          ),
          locale: l,
          dark: combo.dark,
          size: s.size,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
        // 80% and 125% display sizes are only checked for overflow, not pictured.
        if (s.tag == '1707' || s.tag == '1093') {
          return;
        }
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('images/lock_screen_${s.tag}_${combo.name}.png'),
        );
      });
    }
  }
}
