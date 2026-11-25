import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/engine_samples.dart';

import '../helpers/pump_app.dart';

/// Goldens for the Automation components (specs/017 T011) in light/dark x Arabic/English, with the samples the
/// gallery shows (the approved mock-up's "Crown after root canal" flow).
void main() {
  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    Future<void> shot(WidgetTester tester, Widget child, String file, Size size) async {
      await pumpTranslatedComponent(
        tester,
        child,
        locale: combo.locale,
        dark: combo.dark,
        size: size,
      );
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/engine_${file}_${combo.name}.png'),
      );
    }

    Widget pad(Widget Function(BuildContext context) build, {double? width}) => Builder(
      builder: (BuildContext context) => Container(
        color: context.colors.canvas,
        padding: const EdgeInsets.all(AppSizes.s16),
        alignment: AlignmentDirectional.topStart,
        child: SizedBox(width: width, child: build(context)),
      ),
    );

    testWidgets('template status chips ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((_) => EngineSamples.templateStatuses(), width: 560),
        'template_status',
        const Size(600, 140),
      );
    });

    testWidgets('step cards ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((BuildContext c) => EngineSamples.steps(c, onPressed: () {}), width: 680),
        'step_card',
        const Size(720, 760),
      );
    });

    testWidgets('condition builder ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((BuildContext c) => EngineSamples.conditions(c), width: 600),
        'condition_builder',
        const Size(640, 340),
      );
    });

    testWidgets('coach panel ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad(
          (BuildContext c) => DecoratedBox(
            decoration: BoxDecoration(
              color: c.colors.surface,
              border: Border.all(color: c.colors.border),
              borderRadius: BorderRadius.circular(AppSizes.rLg),
            ),
            child: EngineSamples.coach(c),
          ),
          width: AppSizes.coachPanel,
        ),
        'coach_panel',
        const Size(400, 1120),
      );
    });

    testWidgets('step funnel ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((BuildContext c) => EngineSamples.funnel(c), width: 560),
        'step_funnel',
        const Size(600, 520),
      );
    });

    testWidgets('rating card ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((BuildContext c) => EngineSamples.ratings(c), width: AppSizes.inboxPane),
        'rating_card',
        const Size(380, 560),
      );
    });
  }
}
