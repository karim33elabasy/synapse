import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/widgets/app_ambient_canvas.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_gradient_badge.dart';

import '../../helpers/pump_app.dart';

Widget _three() => Column(
  children: <Widget>[
    for (int i = 0; i < 3; i++)
      const AppGlass(kind: GlassKind.overlay, child: SizedBox(height: 20)),
  ],
);

void main() {
  tearDown(GlassGuard.debugReset);

  testWidgets('an overlay blurs at Full only', (WidgetTester tester) async {
    for (final EffectsLevel level in EffectsLevel.values) {
      await pumpComponent(
        tester,
        const AppGlass(kind: GlassKind.overlay, child: SizedBox(height: 20)),
        effects: level,
      );
      expect(
        find.byType(BackdropFilter),
        level == EffectsLevel.full ? findsOneWidget : findsNothing,
        reason: '$level',
      );
    }
  });

  testWidgets('reduce motion turns the blur off', (WidgetTester tester) async {
    await pumpComponent(
      tester,
      const AppGlass(kind: GlassKind.overlay, child: SizedBox(height: 20)),
      reduceMotion: true,
    );
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('a card, a bar and a pane never blur', (WidgetTester tester) async {
    await pumpComponent(
      tester,
      const Column(
        children: <Widget>[
          AppGlass(child: SizedBox(height: 20)),
          AppGlass(kind: GlassKind.bar, child: SizedBox(height: 20)),
          AppGlass(kind: GlassKind.pane, thread: true, child: SizedBox(height: 20)),
        ],
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('a third blurred region draws without blur', (WidgetTester tester) async {
    await pumpComponent(tester, _three());
    expect(find.byType(BackdropFilter), findsNWidgets(GlassGuard.maxBlurred));
    expect(GlassGuard.blurredCount, GlassGuard.maxBlurred);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(GlassGuard.blurredCount, 0);
  });

  testWidgets('the ambient canvas is flat at Off and the badge shows its text', (
    WidgetTester tester,
  ) async {
    await pumpComponent(
      tester,
      const Column(
        children: <Widget>[
          SizedBox(height: 50, child: AppAmbientCanvas()),
          AppGradientBadge(text: 'A-12'),
        ],
      ),
    );
    expect(
      find.descendant(of: find.byType(AppAmbientCanvas), matching: find.byType(CustomPaint)),
      findsWidgets,
    );
    expect(find.text('A-12'), findsOneWidget);
    await pumpComponent(
      tester,
      const SizedBox(height: 50, child: AppAmbientCanvas()),
      effects: EffectsLevel.off,
    );
    expect(
      find.descendant(of: find.byType(AppAmbientCanvas), matching: find.byType(RepaintBoundary)),
      findsNothing,
    );
  });

  testWidgets('one hero card is fine, a second on the same route is reported', (
    WidgetTester tester,
  ) async {
    await pumpComponent(tester, const AppCard(hero: true, child: SizedBox(height: 20)));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await pumpComponent(
      tester,
      const Column(
        children: <Widget>[
          AppCard(hero: true, child: SizedBox(height: 20)),
          AppCard(hero: true, child: SizedBox(height: 20)),
        ],
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNotNull);
  });
}
