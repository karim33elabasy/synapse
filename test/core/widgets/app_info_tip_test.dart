import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

import '../../helpers/pump_app.dart';

const ValueKey<String> _card = ValueKey<String>('app_info_card');

void main() {
  testWidgets('a tap opens the card with the title and the explanation; a second tap closes it', (
    WidgetTester tester,
  ) async {
    await pumpComponent(
      tester,
      const Align(
        alignment: Alignment.topLeft,
        child: AppInfoTip(title: 'Auto-lock', body: 'The app locks after this many minutes.'),
      ),
    );
    expect(find.byKey(_card), findsNothing);
    expect(find.text('The app locks after this many minutes.'), findsNothing);

    await tester.tap(find.byType(AppInfoTip));
    await tester.pump();
    expect(find.byKey(_card), findsOneWidget);
    expect(find.text('Auto-lock'), findsOneWidget);
    expect(find.text('The app locks after this many minutes.'), findsOneWidget);

    await tester.tap(find.byType(AppInfoTip));
    await tester.pump();
    expect(find.byKey(_card), findsNothing);
  });

  testWidgets('a tap outside and Escape both close the card', (WidgetTester tester) async {
    await pumpComponent(
      tester,
      const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppInfoTip(title: 'Clock', body: 'How times are shown.'),
          SizedBox(height: 300),
          Text('elsewhere'),
        ],
      ),
    );
    await tester.tap(find.byType(AppInfoTip));
    await tester.pump();
    expect(find.byKey(_card), findsOneWidget);
    await tester.tap(find.text('elsewhere'));
    await tester.pump();
    expect(find.byKey(_card), findsNothing);

    await tester.tap(find.byType(AppInfoTip));
    await tester.pump();
    expect(find.byKey(_card), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byKey(_card), findsNothing);
  });

  testWidgets('the keyboard reaches the icon: Tab focuses and shows it, Enter pins it', (
    WidgetTester tester,
  ) async {
    await pumpComponent(tester, const AppInfoTip(title: 'Currency', body: 'The money of prices.'));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(find.byKey(_card), findsOneWidget, reason: 'keyboard focus shows the explanation');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byKey(_card), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.byKey(_card), findsOneWidget);
  });

  testWidgets('the card stays inside a narrow window, at the far edge, in Arabic and dark mode', (
    WidgetTester tester,
  ) async {
    const Size window = Size(600, 640);
    await pumpComponent(
      tester,
      Align(
        alignment: Alignment.bottomLeft,
        child: AppInfoTip(
          title: 'العملة',
          body: List<String>.filled(12, 'شرح طويل للإعداد').join(' '),
        ),
      ),
      locale: const Locale('ar'),
      dark: true,
      size: window,
    );
    await tester.tap(find.byType(AppInfoTip));
    await tester.pump();
    final Rect card = tester.getRect(find.byKey(_card));
    expect(card.left, greaterThanOrEqualTo(0));
    expect(card.top, greaterThanOrEqualTo(0));
    expect(card.right, lessThanOrEqualTo(window.width));
    expect(card.bottom, lessThanOrEqualTo(window.height));
    expect(card.width, lessThanOrEqualTo(AppInfoTip.cardWidth));
    expect(tester.takeException(), isNull);
    expect(Directionality.of(tester.element(find.text('العملة'))), TextDirection.rtl);
  });

  testWidgets('on touch the icon is a 48 dp target; with a mouse it stays compact', (
    WidgetTester tester,
  ) async {
    await pumpComponent(
      tester,
      const Align(
        alignment: Alignment.topLeft,
        child: AppInfoTip(body: 'x'),
      ),
      touch: true,
    );
    expect(tester.getSize(find.byType(AppInfoTip)), const Size(48, 48));
    await pumpComponent(
      tester,
      const Align(
        alignment: Alignment.topLeft,
        child: AppInfoTip(body: 'x'),
      ),
    );
    expect(tester.getSize(find.byType(AppInfoTip)), const Size(24, 24));
  });

  testWidgets('the icon has a label for screen readers that names the setting', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pumpComponent(tester, const AppInfoTip(title: 'Country', body: 'Where the clinic is.'));
    // Without loaded translations the key itself is the label; the app shows "About: Country".
    expect(find.bySemanticsLabel(RegExp('common.info.about|Country')), findsWidgets);
    handle.dispose();
  });

  testWidgets('every labelled building block shows its info icon after the label', (
    WidgetTester tester,
  ) async {
    bool ticked = false;
    await pumpComponent(
      tester,
      StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) => SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: <Widget>[
              const AppTextField(label: 'Minutes', help: 'help text field'),
              AppSegmented<int>(
                label: 'Copies',
                help: 'help segmented',
                segments: const <AppSegment<int>>[
                  AppSegment<int>(value: 1, label: '1'),
                  AppSegment<int>(value: 2, label: '2'),
                ],
                value: 1,
                onChanged: (_) {},
              ),
              AppCheckbox(
                value: ticked,
                label: 'Print the slip',
                help: 'help checkbox',
                onChanged: (bool v) => setState(() => ticked = v),
              ),
              AppSelect<String>(
                items: const <String>['EG', 'SA'],
                labelOf: (String s) => s,
                value: 'EG',
                onChanged: (_) {},
                placeholder: 'Country',
                label: 'Country',
                help: 'help select',
              ),
              const AppSection(title: 'Receipts', help: 'help section', child: SizedBox()),
            ],
          ),
        ),
      ),
      size: const Size(800, 900),
    );
    expect(find.byType(AppInfoTip), findsNWidgets(5));
    // The select shows its label once it has an explanation to hang beside it.
    expect(find.text('Country'), findsOneWidget);

    // Opening the checkbox's explanation never ticks the box.
    await tester.tap(
      find.descendant(of: find.byType(AppCheckbox), matching: find.byType(AppInfoTip)),
    );
    await tester.pump();
    expect(find.text('help checkbox'), findsOneWidget);
    expect(ticked, isFalse);
    // The open card repeats the label as its title; the checkbox's own label comes first.
    await tester.tap(find.text('Print the slip').first);
    await tester.pump();
    expect(ticked, isTrue);
  });
}
