import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_lock_screen.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/hairline/hairline_figure.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/hairline_sections.dart';

import '../helpers/pump_app.dart';

String _t(Locale l, String en, String ar) => l.languageCode == 'ar' ? ar : en;

/// Goldens for the Hairline figures (specs/020 US6): each figure at rest on the card surface, the
/// empty state and a page header that carry one, the lock screen with the vault and the gallery
/// section, in light/dark x Arabic/English. The clock is frozen (test/flutter_test_config.dart), so
/// every figure is drawn in its rest pose.
void main() {
  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    final Locale l = combo.locale;

    for (final HairlineFigureKind kind in HairlineFigureKind.values) {
      testWidgets('${kind.name} at rest ${combo.name}', (WidgetTester tester) async {
        await pumpTranslatedComponent(
          tester,
          Builder(
            builder: (BuildContext context) {
              final AppColors c = context.colors;
              return Center(
                child: Container(
                  width: 440,
                  padding: const EdgeInsets.all(AppSizes.s8),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(AppSizes.rLg),
                    border: Border.all(color: c.border),
                  ),
                  child: HairlineFigure(kind: kind, plate: c.surface),
                ),
              );
            },
          ),
          locale: l,
          dark: combo.dark,
          size: const Size(520, 420),
        );
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('images/hairline_${kind.name}_${combo.name}.png'),
        );
      });
    }

    testWidgets('empty state with a figure ${combo.name}', (WidgetTester tester) async {
      await pumpTranslatedComponent(
        tester,
        Builder(
          builder: (BuildContext context) => ColoredBox(
            color: context.colors.surface,
            child: AppEmptyState(
              icon: AppIcons.chat,
              figure: HairlineFigureKind.phone,
              title: _t(l, 'WhatsApp is not connected yet', 'الواتساب لسه مش متوصّل'),
              body: _t(
                l,
                'Connect it once and every chat lands here.',
                'وصّله مرة واحدة وكل المحادثات هتيجي هنا.',
              ),
              action: AppButton(
                label: _t(l, 'How to connect', 'إزاي أوصّله'),
                variant: AppButtonVariant.secondary,
                onPressed: () {},
              ),
            ),
          ),
        ),
        locale: l,
        dark: combo.dark,
        size: const Size(520, 560),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/hairline_empty_state_${combo.name}.png'),
      );
    });

    testWidgets('page header with a hero ${combo.name}', (WidgetTester tester) async {
      await pumpTranslatedComponent(
        tester,
        AppPageHeader(
          title: _t(l, 'Set up your clinic', 'جهّز عيادتك'),
          subtitle: _t(l, 'Five short steps.', 'خمس خطوات قصيرة.'),
          hero: const HairlineHero(kind: HairlineFigureKind.terrain),
        ),
        locale: l,
        dark: combo.dark,
        size: const Size(760, 260),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/hairline_hero_${combo.name}.png'),
      );
    });

    testWidgets('lock screen with the vault ${combo.name}', (WidgetTester tester) async {
      await pumpTranslatedComponent(
        tester,
        AppLockScreen(
          heading: _t(l, 'Nile Dental', 'نيل لطب الأسنان'),
          title: _t(l, 'Mona Ali', 'منى علي'),
          intro: _t(l, 'Type your PIN.', 'اكتبي الرقم السري.'),
          child: const SizedBox(height: 120),
        ),
        locale: l,
        dark: combo.dark,
        size: const Size(1380, 860),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/hairline_lock_${combo.name}.png'),
      );
    });

    testWidgets('gallery section ${combo.name}', (WidgetTester tester) async {
      await pumpTranslatedComponent(
        tester,
        const SingleChildScrollView(child: HairlineSections()),
        locale: l,
        dark: combo.dark,
        size: const Size(1100, 1300),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/hairline_gallery_${combo.name}.png'),
      );
    });
  }
}
