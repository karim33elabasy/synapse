import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_page_entry.dart';

import '../../helpers/pump_app.dart';

double _opacity(WidgetTester tester) => tester
    .widget<Opacity>(find.descendant(of: find.byType(AppPageEntry), matching: find.byType(Opacity)))
    .opacity;

Widget _page(Object key) => AppPageEntry(entryKey: key, child: Text('page $key'));

void main() {
  testWidgets('the first page is shown at once, a new route fades in', (WidgetTester tester) async {
    await pumpComponent(tester, _page('a'));
    expect(_opacity(tester), 1);

    await pumpComponent(tester, _page('b'));
    await tester.pump();
    expect(_opacity(tester), lessThan(0.5));
    await tester.pump(const Duration(milliseconds: 120));
    expect(_opacity(tester), allOf(greaterThan(0.5), lessThan(1)));
    await tester.pumpAndSettle();
    expect(_opacity(tester), 1);
    expect(find.text('page b'), findsOneWidget);
  });

  testWidgets('under reduce motion the page only fades, it does not rise or blur', (
    WidgetTester tester,
  ) async {
    await pumpComponent(tester, _page('a'), reduceMotion: true);
    await pumpComponent(tester, _page('b'), reduceMotion: true);
    await tester.pump(const Duration(milliseconds: 60));
    final Transform t = tester.widget<Transform>(
      find.descendant(of: find.byType(AppPageEntry), matching: find.byType(Transform)).first,
    );
    expect(t.transform.getTranslation().y, 0);
    expect(_opacity(tester), lessThan(1));
    await tester.pumpAndSettle();
  });
}
