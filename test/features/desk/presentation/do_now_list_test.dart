import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/presentation/widgets/do_now_list.dart';

import '../../../helpers/pump_app.dart';

final DateTime _now = DateTime.utc(2026, 11, 17, 10);

List<DoNowItem> _items(int n) => <DoNowItem>[
  for (int i = 0; i < n; i++)
    DoNowItem(
      kind: DoNowKind.toPay,
      subjectId: 's$i',
      action: DoNowAction.collect,
      since: _now,
      label: 'P$i',
    ),
];

void main() {
  testWidgets('shows at most 7, then Show all reveals the rest', (WidgetTester tester) async {
    await pumpComponent(
      tester,
      DoNowList(items: _items(9), now: _now, onAct: (_) {}),
      size: const Size(800, 1200),
    );
    expect(find.byKey(ValueKey<String>('do_now_${DoNowKind.toPay.value}:s6')), findsOneWidget);
    expect(find.byKey(ValueKey<String>('do_now_${DoNowKind.toPay.value}:s7')), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('do_now_show_all')));
    await tester.pump();
    expect(find.byKey(ValueKey<String>('do_now_${DoNowKind.toPay.value}:s8')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('do_now_show_all')), findsNothing);
  });

  testWidgets('no Show all when there are 7 or fewer', (WidgetTester tester) async {
    await pumpComponent(
      tester,
      DoNowList(items: _items(7), now: _now, onAct: (_) {}),
      size: const Size(800, 1200),
    );
    expect(find.byKey(const ValueKey<String>('do_now_show_all')), findsNothing);
  });

  testWidgets('the action button reports its item', (WidgetTester tester) async {
    DoNowItem? got;
    await pumpComponent(
      tester,
      DoNowList(items: _items(1), now: _now, onAct: (DoNowItem i) => got = i),
    );
    await tester.tap(find.byKey(ValueKey<String>('do_now_act_${DoNowKind.toPay.value}:s0')));
    expect(got?.subjectId, 's0');
  });

  testWidgets('RTL: the action sits on the left, the text on the right', (
    WidgetTester tester,
  ) async {
    await pumpComponent(
      tester,
      DoNowList(items: _items(1), now: _now, onAct: (_) {}),
      locale: const Locale('ar'),
    );
    final double actX = tester
        .getCenter(find.byKey(ValueKey<String>('do_now_act_${DoNowKind.toPay.value}:s0')))
        .dx;
    final double rowX = tester
        .getCenter(find.byKey(ValueKey<String>('do_now_${DoNowKind.toPay.value}:s0')))
        .dx;
    expect(actX, lessThan(rowX));
  });
}
