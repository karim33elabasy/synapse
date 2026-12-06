import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/widgets/app_conversation_tile.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';

import '../../helpers/pump_app.dart';

/// Made-up people; only the hover behaviour matters here.
Widget _list() => ListView(
  children: <Widget>[
    for (int i = 0; i < 4; i++)
      AppConversationTile(
        key: ValueKey<String>('row_$i'),
        name: 'Person $i',
        time: '12:0$i',
        preview: 'Hello',
        temperature: AppTemperature.warm,
        waitingFor: const Duration(minutes: 5),
        onPressed: () {},
      ),
  ],
);

/// The rows whose hover layer is tinted right now.
List<int> _tinted(WidgetTester tester) {
  final List<int> out = <int>[];
  for (int i = 0; i < 4; i++) {
    final ColoredBox layer = tester.widget<ColoredBox>(
      find.descendant(
        of: find.byKey(ValueKey<String>('row_$i')),
        matching: find.byKey(AppConversationTile.hoverLayerKey),
      ),
    );
    if (layer.color != AppColors.transparent) {
      out.add(i);
    }
  }
  return out;
}

void main() {
  for (final Locale locale in const <Locale>[Locale('en'), Locale('ar')]) {
    for (final bool dark in <bool>[false, true]) {
      testWidgets('only the row under the mouse is hovered (${locale.languageCode}, '
          '${dark ? 'dark' : 'light'})', (WidgetTester tester) async {
        // The mouse is connected before the first frame, as on the Windows PC.
        final TestGesture mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);
        await pumpTranslatedComponent(tester, _list(), locale: locale, dark: dark);

        final Rect second = tester.getRect(find.byKey(const ValueKey<String>('row_2')));
        await mouse.moveTo(Offset(second.center.dx, second.top + 4));
        await tester.pump();
        expect(_tinted(tester), <int>[2]);

        // Straight up into the row above: the row just left clears in the same frame.
        final Rect above = tester.getRect(find.byKey(const ValueKey<String>('row_1')));
        await mouse.moveTo(Offset(above.center.dx, above.bottom - 4));
        await tester.pump();
        expect(_tinted(tester), <int>[1]);

        // The tint fills the row: the same box as the row's own background.
        final Rect tint = tester.getRect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('row_1')),
            matching: find.byKey(AppConversationTile.hoverLayerKey),
          ),
        );
        final Rect box = tester.getRect(
          find
              .descendant(
                of: find.byKey(const ValueKey<String>('row_1')),
                matching: find.byType(AnimatedContainer),
              )
              .first,
        );
        expect(tint.top, box.top);
        expect(tint.left, box.left);
        expect(tint.width, box.width);
        // The bottom hairline stays visible under the tint.
        expect(box.bottom - tint.bottom, closeTo(1, 0.01));

        await mouse.moveTo(Offset.zero);
        await tester.pump();
        expect(_tinted(tester), isEmpty);
      });
    }
  }
}
