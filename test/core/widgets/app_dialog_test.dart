import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_dialog.dart';

import '../../helpers/pump_app.dart';

void main() {
  testWidgets('a body taller than the window scrolls instead of overflowing (RTL, short window)', (
    WidgetTester tester,
  ) async {
    await pumpComponent(
      tester,
      AppDialog(
        title: 'Open the vault',
        body: Column(
          children: <Widget>[
            for (int i = 0; i < 30; i++) SizedBox(height: 40, child: Text('row $i')),
          ],
        ),
        actions: const <Widget>[Text('ok', key: ValueKey<String>('ok'))],
      ),
      locale: const Locale('ar'),
      size: const Size(800, 500),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    // The actions stay on screen below the scrolling body.
    expect(tester.getBottomLeft(find.byKey(const ValueKey<String>('ok'))).dy, lessThan(500));
  });
}
