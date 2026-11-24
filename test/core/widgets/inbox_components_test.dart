import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_message_bubble.dart';
import 'package:synapse/core/widgets/app_tag_picker.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/core/widgets/app_three_pane.dart';

import '../../helpers/pump_app.dart';

const List<AppTagOption> _options = <AppTagOption>[
  AppTagOption(id: 'a', label: 'Implants', otherLabel: 'زراعة', colorIndex: 1),
  AppTagOption(id: 'b', label: 'Instalment offer', colorIndex: 3, temporaryDays: 30),
  AppTagOption(id: 's', label: 'Asked about the price', group: AppTagGroup.system, automatic: true),
];

void main() {
  test('the panes fold at 1600 and 900', () {
    expect(AppThreePane.layoutFor(1700), AppPaneLayout.three);
    expect(AppThreePane.layoutFor(1600), AppPaneLayout.three);
    expect(AppThreePane.layoutFor(1599), AppPaneLayout.two);
    expect(AppThreePane.layoutFor(1366), AppPaneLayout.two);
    expect(AppThreePane.layoutFor(900), AppPaneLayout.two);
    expect(AppThreePane.layoutFor(899), AppPaneLayout.one);
  });

  testWidgets('the temperature is a word, also for screen readers', (WidgetTester tester) async {
    await pumpTranslatedComponent(tester, const AppTemperatureChip(AppTemperature.hot));
    expect(find.text('Ready'), findsOneWidget);
    expect(find.bySemanticsLabel('Temperature: Ready'), findsOneWidget);
  });

  testWidgets('a read message says "Read"; a failed one says why and can be sent again', (
    WidgetTester tester,
  ) async {
    int again = 0;
    await pumpTranslatedComponent(
      tester,
      Column(
        children: <Widget>[
          const AppMessageBubble(
            text: 'See you',
            time: '12:24',
            ours: true,
            status: AppMessageStatus.read,
          ),
          AppMessageBubble(
            text: 'Prices',
            time: '12:42',
            ours: true,
            status: AppMessageStatus.failed,
            failedReason: 'no internet',
            onSendAgain: () => again++,
          ),
        ],
      ),
    );
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Not sent: no internet'), findsOneWidget);
    await tester.tap(find.text('Send again'));
    expect(again, 1);
  });

  testWidgets('each message keeps its own direction', (WidgetTester tester) async {
    expect(appTextDirectionOf('السعر كام؟', TextDirection.ltr), TextDirection.rtl);
    expect(appTextDirectionOf('12 Hello', TextDirection.rtl), TextDirection.ltr);
    expect(appTextDirectionOf('12:30', TextDirection.rtl), TextDirection.rtl);
  });

  testWidgets('the picker searches both languages, Enter adds, automatic tags cannot be picked', (
    WidgetTester tester,
  ) async {
    final List<String> picked = <String>[];
    String? created;
    await pumpTranslatedComponent(
      tester,
      AppTagPicker(
        options: _options,
        onPick: (AppTagOption o) => picked.add(o.id),
        onCreate: (String q) => created = q,
      ),
    );
    await tester.tap(find.text('Asked about the price'));
    expect(picked, isEmpty);

    await tester.enterText(find.byType(TextField), 'زرا');
    await tester.pump();
    expect(find.text('Implants'), findsOneWidget);
    expect(find.text('Instalment offer'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(picked, <String>['a']);

    await tester.enterText(find.byType(TextField), 'Whitening');
    await tester.pump();
    expect(find.text('Create "Whitening"'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(created, 'Whitening');
  });
}
