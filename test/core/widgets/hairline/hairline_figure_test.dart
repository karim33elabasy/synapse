// Hairline © Lucas Marques, MIT. Tests of the widget around the ported figures.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/widgets/hairline/hairline_clock.dart';
import 'package:synapse/core/widgets/hairline/hairline_figure.dart';
import 'package:synapse/core/widgets/hairline/hairline_painter.dart';

import '../../../helpers/pump_app.dart';

String _caption(WidgetTester tester) {
  final CustomPaint paint = tester.widget<CustomPaint>(
    find.descendant(of: find.byType(HairlineFigure), matching: find.byType(CustomPaint)),
  );
  return (paint.painter! as HairlinePainter).scene.caption;
}

void main() {
  setUp(() => HairlineClockScope.debugFreeze = false);
  tearDown(() => HairlineClockScope.debugFreeze = true);

  testWidgets('it describes itself to a screen reader in the app language', (
    WidgetTester tester,
  ) async {
    await pumpTranslatedComponent(
      tester,
      const HairlineFigure(kind: HairlineFigureKind.hub),
      locale: const Locale('ar'),
    );
    expect(find.bySemanticsLabel(RegExp('مركز بتمان بلاطات')), findsOneWidget);
  });

  testWidgets('a hover answers at once and the clock sleeps again when the figure is at rest', (
    WidgetTester tester,
  ) async {
    double t = 0;
    await pumpComponent(
      tester,
      HairlineClockScope(
        timeSource: () => t,
        child: const Center(child: HairlineFigure(kind: HairlineFigureKind.plot)),
      ),
    );
    expect(_caption(tester), 'rest');
    final TestGesture mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(HairlineFigure)));
    await tester.pump();
    expect(_caption(tester), startsWith('bar '));
    expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));
    for (int i = 0; i < 90; i++) {
      t += 1000 / 60;
      await tester.pump(const Duration(milliseconds: 16));
    }
    await mouse.moveTo(const Offset(1, 1));
    await tester.pump();
    expect(_caption(tester), 'rest');
    for (int i = 0; i < 150; i++) {
      t += 1000 / 60;
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(
      SchedulerBinding.instance.transientCallbackCount,
      0,
      reason: 'no figure moves: no frames',
    );
  });

  testWidgets('a figure that plays walks by itself, and stops when motion is reduced', (
    WidgetTester tester,
  ) async {
    double t = 0;
    Future<void> run(int frames) async {
      for (int i = 0; i < frames; i++) {
        t += 1000 / 60;
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await pumpComponent(
      tester,
      HairlineClockScope(
        timeSource: () => t,
        child: const Center(child: HairlineFigure(kind: HairlineFigureKind.terrain, play: true)),
      ),
    );
    await run(180);
    expect(_caption(tester), startsWith('cell'), reason: 'the tour has brought the pointer in');
    expect(SchedulerBinding.instance.transientCallbackCount, greaterThan(0));

    t = 0;
    await pumpComponent(
      tester,
      HairlineClockScope(
        timeSource: () => t,
        child: const Center(child: HairlineFigure(kind: HairlineFigureKind.terrain, play: true)),
      ),
      reduceMotion: true,
    );
    await run(240);
    expect(_caption(tester), 'rest');
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
  });

  testWidgets('the Off effects level keeps the rest pose and never plays', (
    WidgetTester tester,
  ) async {
    double t = 0;
    await pumpComponent(
      tester,
      HairlineClockScope(
        timeSource: () => t,
        child: const Center(child: HairlineFigure(kind: HairlineFigureKind.vault, play: true)),
      ),
      effects: EffectsLevel.off,
    );
    for (int i = 0; i < 240; i++) {
      t += 1000 / 60;
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_caption(tester), 'rest');
    expect(SchedulerBinding.instance.transientCallbackCount, 0);
  });

  testWidgets('a figure under a route that is not on top does not run', (
    WidgetTester tester,
  ) async {
    double t = 0;
    await pumpComponent(
      tester,
      HairlineClockScope(
        timeSource: () => t,
        child: const TickerMode(
          enabled: false,
          child: Center(child: HairlineFigure(kind: HairlineFigureKind.terrain, play: true)),
        ),
      ),
    );
    for (int i = 0; i < 240; i++) {
      t += 1000 / 60;
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_caption(tester), 'rest');
  });

  testWidgets('it stands on its own without a clock scope', (WidgetTester tester) async {
    await pumpComponent(
      tester,
      const Center(child: HairlineFigure(kind: HairlineFigureKind.phone)),
    );
    expect(find.byType(HairlineFigure), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
