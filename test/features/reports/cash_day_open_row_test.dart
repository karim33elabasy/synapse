import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/features/reports/domain/report_facts.dart';
import 'package:synapse/features/reports/domain/report_filter.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/specs/cash_debt_specs.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';
import 'package:synapse/features/reports/presentation/widgets/report_table_view.dart';

import '../../helpers/pump_app.dart';

/// QA2 F44: in Reports > Cash days a day that is still open can be tapped (to close it); a closed one cannot.
final ReportFilter _filter = ReportFilter(
  period: const ReportPeriod(
    preset: ReportPeriodPreset.custom,
    fromDay: '2026-12-09',
    toDay: '2026-12-10',
  ),
);

void main() {
  const CashDayFact open = CashDayFact(
    id: 'open1',
    day: '2026-12-10',
    branchId: 'b',
    drawer: ReportLabel.text('PC-1'),
    openingMinor: 0,
    expectedMinor: 100,
  );
  const CashDayFact closed = CashDayFact(
    id: 'closed1',
    day: '2026-12-09',
    branchId: 'b',
    drawer: ReportLabel.text('PC-1'),
    openingMinor: 0,
    expectedMinor: 100,
    countedMinor: 100,
    differenceMinor: 0,
    closedAt: '2026-12-09T20:00:00Z',
  );

  test('only open days carry something to open', () {
    final ReportTable t = const CashDaysSpec().toRows(
      const CashDaysData(days: <CashDayFact>[closed, open]),
      _filter,
    );
    expect(t.rows.map((ReportRow r) => r.openId), <String?>[null, 'open1']);
  });

  testWidgets('tapping an open day row reports its id', (WidgetTester tester) async {
    final ReportTable t = const CashDaysSpec().toRows(
      const CashDaysData(days: <CashDayFact>[closed, open]),
      _filter,
    );
    final List<String> opened = <String>[];
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: ReportTableView(
              table: t,
              text: ReportText(languageCode: 'en', currency: 'EGP'),
              onOpenRow: opened.add,
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router);
    await tester.tap(find.text('PC-1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('PC-1').first);
    await tester.pumpAndSettle();
    expect(opened, <String>['open1']);
  });
}
