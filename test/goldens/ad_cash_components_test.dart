import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/ad_cash_samples.dart';

import '../helpers/pump_app.dart';

/// Goldens for the ad-to-cash components (specs/018 T009) in light/dark x Arabic/English, with the samples the
/// gallery shows (the recorded sample account, October 2026).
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
        matchesGoldenFile('images/ad_cash_${file}_${combo.name}.png'),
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

    testWidgets('value marks ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((_) => AdCashSamples.marks(), width: 620),
        'value_mark',
        const Size(660, 130),
      );
    });

    testWidgets('key figures ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((BuildContext c) => AdCashSamples.kpis(c), width: 640),
        'kpi_tile',
        const Size(680, 330),
      );
    });

    testWidgets('key figures loading ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad((BuildContext c) => AdCashSamples.kpis(c, loading: true), width: 640),
        'kpi_tile_loading',
        const Size(680, 260),
      );
    });

    testWidgets('tree table ${combo.name}', (WidgetTester tester) async {
      await shot(
        tester,
        pad(
          (BuildContext c) => DecoratedBox(
            decoration: BoxDecoration(
              color: c.colors.surface,
              border: Border.all(color: c.colors.border),
            ),
            child: AdCashSamples.tree(),
          ),
          width: 1300,
        ),
        'tree_table',
        const Size(1340, 680),
      );
    });
  }

  testWidgets('the tree opens and closes with the keyboard and keeps its levels when sorted', (
    WidgetTester tester,
  ) async {
    await pumpTranslatedComponent(
      tester,
      SizedBox(width: 1000, child: Builder(builder: (_) => AdCashSamples.tree())),
      locale: const Locale('en'),
      dark: false,
      size: const Size(1040, 720),
    );
    // Let the translation files finish loading (the goldens wait for this inside matchesGoldenFile).
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    expect(find.text('First visit offer'), findsOneWidget);
    expect(find.text('Parents'), findsOneWidget);
    // Close "New patients — Oct" from the keyboard: its ad sets and ads leave.
    Focus.of(tester.element(find.text('New patients — Oct'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(find.text('First visit offer'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('Cairo 25–55'), findsOneWidget);
    // Sort by spend: campaigns reorder among themselves, the totals stay last, children stay under their parent.
    await tester.tap(find.text('Spend').first);
    await tester.pump();
    final double treatment = tester.getTopLeft(find.text('Treatment plans — Oct')).dy;
    final double newPatients = tester.getTopLeft(find.text('New patients — Oct')).dy;
    final double adults = tester.getTopLeft(find.text('Adults')).dy;
    expect(newPatients, lessThan(treatment));
    expect(adults, greaterThan(treatment));
  });
}
