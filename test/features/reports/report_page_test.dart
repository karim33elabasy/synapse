import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';
import 'package:synapse/features/reports/domain/specs/daily_summary.dart';
import 'package:synapse/features/reports/domain/specs/income_specs.dart';
import 'package:synapse/features/reports/presentation/manager/report_cubit.dart';
import 'package:synapse/features/reports/presentation/manager/reports_home_cubit.dart';
import 'package:synapse/features/reports/presentation/report_page.dart';
import 'package:synapse/features/reports/presentation/reports_screen.dart';
import 'package:synapse/features/reports/presentation/widgets/report_export_menu.dart';

import '../../helpers/pump_app.dart';

/// The Reports tab and one report page show in English and Arabic at 1366 × 768 (specs/015 T053,
/// T054): the summary, the list, the filters, the table with its totals, and the chart.
void main() {
  const IncomeData data = IncomeData(
    payments: <PaymentFact>[
      PaymentFact(id: 'p1', day: '2026-11-19', branchId: 'b1', amountMinor: 145000, methodId: 'm1'),
      PaymentFact(id: 'p2', day: '2026-11-20', branchId: 'b1', amountMinor: -5000, methodId: 'm1'),
    ],
  );
  final _Repo repo = _Repo(const IncomeSpec().toRows(data, _filter));

  for (final Locale locale in <Locale>[const Locale('en'), const Locale('ar', 'EG')]) {
    testWidgets('the Reports tab and the income report (${locale.toLanguageTag()})', (
      WidgetTester tester,
    ) async {
      final GoRouter router = GoRouter(
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (BuildContext context, _) => Material(
              child: BlocProvider<ReportsHomeCubit>(
                create: (_) => ReportsHomeCubit(
                  day: '2026-11-20',
                  watchSummary: WatchDailySummaryUsecase(repo: repo),
                  loadOptions: LoadReportOptionsUsecase(repo: repo),
                )..start(),
                child: ReportsScreen(
                  currency: 'EGP',
                  onOpen: (String id, {String? day, String? branchId}) => context.go('/income'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/income',
            builder: (BuildContext context, _) => Material(
              child: BlocProvider<ReportCubit>(
                create: (_) => ReportCubit(
                  spec: const IncomeSpec(),
                  today: () => DateTime(2026, 11, 20),
                  watchReport: WatchReportUsecase(repo: repo),
                  loadOptions: LoadReportOptionsUsecase(repo: repo),
                )..start(),
                child: ReportPage(
                  spec: const IncomeSpec(),
                  currency: 'EGP',
                  exporter: ReportExporter(
                    print: (Uint8List b, String n) async => true,
                    saveFile:
                        (
                          Uint8List b, {
                          required String fileName,
                          required String typeLabel,
                          required String extension,
                          required String mimeType,
                        }) async => true,
                  ),
                  onBack: () => context.go('/'),
                ),
              ),
            ),
          ),
        ],
      );
      await pumpApp(tester, router: router, locale: locale);
      expect(find.byKey(const ValueKey<String>('reports_today')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('summary_net')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('report_income')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('report_income')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('report_table')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('report_totals')), findsOneWidget);
      expect(find.text('1,400.00'), findsWidgets, reason: 'the total, net of the refund');
      await tester.tap(find.byKey(const ValueKey<String>('report_view')).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}

final ReportFilter _filter = ReportFilter(
  period: ReportPeriod.of(ReportPeriodPreset.thisMonth, DateTime(2026, 11, 20)),
);

class _Repo implements ReportsRepo {
  _Repo(this.table);

  final ReportTable table;

  @override
  Stream<Either<Failure, ReportTable>> watchTable(ReportSpec<Object?> spec, ReportFilter filter) =>
      Stream<Either<Failure, ReportTable>>.value(Right<Failure, ReportTable>(table));

  @override
  Stream<Either<Failure, DailySummaryData>> watchSummary(ReportFilter filter) =>
      Stream<Either<Failure, DailySummaryData>>.value(
        const Right<Failure, DailySummaryData>(
          DailySummaryData(
            current: DailySummary(
              fromDay: '2026-11-20',
              toDay: '2026-11-20',
              byMethod: <SummaryAmount>[SummaryAmount(ReportLabel.text('Cash'), 140000)],
              incomeMinor: 140000,
              expensesMinor: 12000,
              doctorsMinor: 50000,
              patientsSeen: 12,
              newPatients: 3,
              noShows: 1,
              drawers: <SummaryDrawer>[
                SummaryDrawer(
                  drawer: ReportLabel.text('PC-1'),
                  branch: ReportLabel.text('Main'),
                  closed: true,
                  differenceMinor: -500,
                ),
              ],
            ),
            lastWeek: DailySummary(fromDay: '2026-11-13', toDay: '2026-11-13', incomeMinor: 90000),
          ),
        ),
      );

  @override
  Future<Either<Failure, ReportOptions>> options() async => const Right<Failure, ReportOptions>(
    ReportOptions(
      clinicName: 'Clinic',
      branches: <ReportChoice>[
        ReportChoice('b1', ReportLabel.text('Main')),
        ReportChoice('b2', ReportLabel.text('East')),
      ],
    ),
  );

  @override
  Stream<Either<Failure, List<DayClosed>>> watchDaysClosed(String sinceDay) =>
      const Stream<Either<Failure, List<DayClosed>>>.empty();

  @override
  Future<Either<Failure, Set<String>>> seenNotices() async =>
      const Right<Failure, Set<String>>(<String>{});

  @override
  Future<Either<Failure, Unit>> markNoticesSeen(Set<String> keys) async =>
      const Right<Failure, Unit>(unit);
}
