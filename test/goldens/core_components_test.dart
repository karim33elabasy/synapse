import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

import '../helpers/pump_app.dart';

String _t(Locale l, String en, String ar) => l.languageCode == 'ar' ? ar : en;

/// Goldens for the shared components in light/dark x Arabic/English.
void main() {
  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    final Locale l = combo.locale;

    testWidgets('buttons and chips ${combo.name}', (WidgetTester tester) async {
      await pumpComponent(
        tester,
        Wrap(
          spacing: AppSizes.s12,
          runSpacing: AppSizes.s12,
          children: <Widget>[
            for (final AppButtonVariant v
                in AppButtonVariant.values) ...<Widget>[
              AppButton(
                label: _t(l, 'Save', 'حفظ'),
                variant: v,
                onPressed: () {},
              ),
              AppButton(
                label: _t(l, 'Save', 'حفظ'),
                variant: v,
                onPressed: null,
              ),
              AppButton(
                label: _t(l, 'Save', 'حفظ'),
                variant: v,
                onPressed: () {},
                isLoading: true,
              ),
            ],
            AppButton(
              label: _t(l, 'New patient', 'مريض جديد'),
              icon: AppIcons.add,
              shortcutHint: 'F2',
              size: AppButtonSize.lg,
              onPressed: () {},
            ),
            AppIconButton(icon: AppIcons.bell, tooltip: 'x', onPressed: () {}),
            AppIconButton(
              icon: AppIcons.edit,
              tooltip: 'x',
              onPressed: () {},
              isActive: true,
            ),
            AppChip(
              label: _t(l, 'All', 'الكل'),
              selected: true,
              onPressed: () {},
            ),
            AppChip(
              label: _t(l, 'Family', 'عائلة'),
              icon: AppIcons.family,
              onPressed: () {},
            ),
            for (final AppTone tone in AppTone.values)
              AppStatusChip(
                label: _t(l, 'Status', 'الحالة'),
                tone: tone,
                icon: AppIcons.info,
              ),
          ],
        ),
        locale: l,
        dark: combo.dark,
        size: const Size(760, 420),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/components_buttons_${combo.name}.png'),
      );
    });

    testWidgets('empty state ${combo.name}', (WidgetTester tester) async {
      await pumpComponent(
        tester,
        AppEmptyState(
          icon: AppIcons.emptyPatients,
          title: _t(l, 'No patients yet', 'لسه مفيش مرضى'),
          body: _t(
            l,
            'They appear here once registered.',
            'هيظهروا هنا أول ما يتسجلوا.',
          ),
          action: AppButton(
            label: _t(l, 'New patient', 'مريض جديد'),
            onPressed: () {},
          ),
        ),
        locale: l,
        dark: combo.dark,
        size: const Size(520, 420),
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/components_empty_${combo.name}.png'),
      );
    });
  }
}
