import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/widgets/app_table.dart';

import '../../helpers/pump_app.dart';

List<AppTableColumn<int>> _columns(int n, double min) => <AppTableColumn<int>>[
  for (int i = 0; i < n; i++)
    AppTableColumn<int>(
      label: 'Column number $i',
      minWidth: min,
      cell: (_, int row) => Text('r$row c$i', maxLines: 1, overflow: TextOverflow.ellipsis),
    ),
];

/// QA round D, F16: a table keeps each column's minimum width and scrolls sideways when it does not fit.
void main() {
  Future<void> pump(WidgetTester tester, {required Size size, required int columns}) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: AppTable<int>(
              columns: _columns(columns, 120),
              items: const <int>[1, 2, 3],
              idOf: (int i) => '$i',
              onOpen: (_) {},
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, size: size);
  }

  testWidgets('wide enough: no sideways scroll', (WidgetTester tester) async {
    await pump(tester, size: const Size(1280, 800), columns: 6);
    expect(find.byType(SingleChildScrollView), findsNothing);
  });

  testWidgets('too narrow: columns keep their width and the table scrolls sideways', (
    WidgetTester tester,
  ) async {
    await pump(tester, size: const Size(1024, 800), columns: 10);
    final Finder side = find.byWidgetPredicate(
      (Widget w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
    );
    expect(side, findsOneWidget);
    final Size inner = tester.getSize(
      find.descendant(of: side, matching: find.byType(SizedBox)).first,
    );
    expect(inner.width, greaterThanOrEqualTo(10 * 120));
    // the last column is reachable by scrolling
    await tester.drag(side, const Offset(-600, 0));
    await tester.pump();
    expect(find.text('r1 c9'), findsOneWidget);
  });
}
