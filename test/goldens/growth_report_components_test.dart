import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_funnel.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/growth_report_samples.dart';

import '../helpers/pump_app.dart';

/// Goldens for the Growth report components (specs/019 T009) in light/dark x Arabic/English, with the samples the
/// gallery shows (the growth sample, October 2026 against September).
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
        matchesGoldenFile('images/growth_report_${file}_${combo.name}.png'),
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

    testWidgets('change chips ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((_) => GrowthReportSamples.deltas(), width: 640),
        'delta_chip',
        const Size(680, 140),
      );
    });

    testWidgets('funnel ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((_) => GrowthReportSamples.funnel(), width: 760),
        'funnel',
        const Size(800, 400),
      );
    });

    testWidgets('suggestion cards ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((_) => GrowthReportSamples.suggestions(), width: 560),
        'suggestion_card',
        const Size(600, 540),
      );
    });

    testWidgets('suggestion cards loading ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((_) => GrowthReportSamples.suggestions(loading: true), width: 560),
        'suggestion_card_loading',
        const Size(600, 360),
      );
    });
  }

  testWidgets('a funnel step takes keyboard focus and opens its people with Enter', (
    WidgetTester tester,
  ) async {
    int? opened;
    await pumpTranslatedComponent(
      tester,
      SizedBox(
        width: 700,
        child: AppFunnel(
          steps: const <AppFunnelBar>[
            AppFunnelBar(label: 'Leads', count: 37),
            AppFunnelBar(label: 'Talked', count: 20, skipped: 11),
          ],
          onOpen: (int i) => opened = i,
        ),
      ),
      locale: const Locale('en'),
      dark: false,
      size: const Size(740, 200),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(opened, 1);
    expect(find.bySemanticsLabel(RegExp('Talked: 20')), findsOneWidget);
  });
}
