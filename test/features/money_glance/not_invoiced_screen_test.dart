import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/money_glance/domain/money_glance.dart';
import 'package:synapse/features/money_glance/domain/money_glance_repo.dart';
import 'package:synapse/features/money_glance/presentation/manager/money_glance_cubit.dart';
import 'package:synapse/features/money_glance/presentation/not_invoiced_screen.dart';
import 'package:synapse/features/reports/domain/report_facts.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';

import '../../helpers/pump_app.dart';

class _Repo extends Fake implements ReportsRepo {
  @override
  Future<Either<Failure, ReportOptions>> options() async =>
      const Right<Failure, ReportOptions>(ReportOptions());
}

/// F71: the list with real rows must draw (the total line is a plural entry, read with `.counted`).
void main() {
  const List<NotInvoicedVisit> rows = <NotInvoicedVisit>[
    NotInvoicedVisit(
      key: 'v1',
      day: '2026-12-08',
      contactId: 'A',
      patientName: 'Amal',
      state: NotInvoicedState.recordedNotBilled,
      visitId: 'v1',
      expectedMinor: 150000,
    ),
    NotInvoicedVisit(
      key: 'ap2',
      day: '2026-12-09',
      contactId: 'B',
      patientName: 'Badr',
      state: NotInvoicedState.notRecorded,
    ),
  ];

  for (final Locale locale in <Locale>[const Locale('en'), const Locale('ar', 'EG')]) {
    for (final List<NotInvoicedVisit> data in <List<NotInvoicedVisit>>[rows, rows.sublist(0, 1)]) {
      testWidgets(
        'lists ${data.length} visit(s) and the cancel action (${locale.toLanguageTag()})',
        (WidgetTester tester) async {
          final NotInvoicedCubit cubit = NotInvoicedCubit(
            period: ReportPeriod.of(ReportPeriodPreset.thisMonth, DateTime(2026, 12, 10)),
            watch: (GlanceRange _) => Stream<Either<Failure, List<NotInvoicedVisit>>>.value(
              Right<Failure, List<NotInvoicedVisit>>(data),
            ),
            loadOptions: LoadReportOptionsUsecase(repo: _Repo()),
            today: () => DateTime(2026, 12, 10),
          );
          addTearDown(cubit.close);
          await cubit.start();
          await pumpTranslatedComponent(
            tester,
            BlocProvider<NotInvoicedCubit>.value(
              value: cubit,
              child: NotInvoicedScreen(
                currency: 'EGP',
                onBill: (_, _) async {},
                onCancelVisit: (_, _) async {},
              ),
            ),
            locale: locale,
            size: const Size(1200, 800),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          final Finder total = find.byKey(const ValueKey<String>('not_invoiced_total'));
          expect(total, findsOneWidget);
          final String text = (tester.widget(total) as Text).data!;
          expect(text, isNot(contains('{}')));
          expect(text, contains('${data.length}'));
          expect(find.text('Amal'), findsOneWidget);
          // The cancel action exists on a recorded row only.
          expect(find.byKey(const ValueKey<String>('not_invoiced_cancel_v1')), findsOneWidget);
          expect(find.byKey(const ValueKey<String>('not_invoiced_cancel_ap2')), findsNothing);
        },
      );
    }
  }
}
