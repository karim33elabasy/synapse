import 'package:equatable/equatable.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/rules/income_parts.dart';
import 'package:synapse/features/reports/domain/specs/spec_kit.dart';

/// One amount with its words (income of one method).
class SummaryAmount extends Equatable {
  const SummaryAmount(this.label, this.amountMinor);

  final ReportLabel label;
  final int amountMinor;

  @override
  List<Object?> get props => <Object?>[label, amountMinor];
}

/// One drawer of the day: closed with its difference, or still open.
class SummaryDrawer extends Equatable {
  const SummaryDrawer({
    required this.drawer,
    required this.branch,
    this.differenceMinor,
    this.closed = false,
  });

  final ReportLabel drawer;
  final ReportLabel branch;
  final bool closed;
  final int? differenceMinor;

  @override
  List<Object?> get props => <Object?>[drawer, branch, closed, differenceMinor];
}

/// The day's summary (FR-022): income by method, expenses, doctors' shares, net, patients seen and
/// new, no-shows and each drawer's difference. The same figures as the closings and the doctors'
/// statements, worked out from the same rows.
class DailySummary extends Equatable {
  const DailySummary({
    required this.fromDay,
    required this.toDay,
    this.byMethod = const <SummaryAmount>[],
    this.incomeMinor = 0,
    this.expensesMinor = 0,
    this.doctorsMinor = 0,
    this.patientsSeen = 0,
    this.newPatients = 0,
    this.noShows = 0,
    this.drawers = const <SummaryDrawer>[],
  });

  /// Works the summary out from the period's rows.
  factory DailySummary.build({
    required String fromDay,
    required String toDay,
    required IncomeData income,
    required List<ExpenseFact> expenses,
    required int doctorsMinor,
    required List<VisitFact> visits,
    required List<ApptFact> appts,
    required List<CashDayFact> cashDays,
  }) {
    final Map<String, int> byMethod = <String, int>{};
    for (final PaymentFact p in income.payments) {
      byMethod[p.methodId ?? ''] = (byMethod[p.methodId ?? ''] ?? 0) + p.amountMinor;
    }
    final List<String> methods = byMethod.keys.toList()
      ..sort((String a, String b) => byMethod[b]!.compareTo(byMethod[a]!));
    return DailySummary(
      fromDay: fromDay,
      toDay: toDay,
      byMethod: <SummaryAmount>[
        for (final String m in methods)
          if (byMethod[m] != 0)
            SummaryAmount(
              nameOf(income.names.methods, m.isEmpty ? null : m, ReportStrings.noMethod),
              byMethod[m]!,
            ),
      ],
      incomeMinor: IncomeParts.total(income.payments),
      expensesMinor: expenses.fold(0, (int a, ExpenseFact e) => a + e.amountMinor),
      doctorsMinor: doctorsMinor,
      patientsSeen: <String>{for (final VisitFact v in visits) v.contactId}.length,
      newPatients: <String>{
        for (final VisitFact v in visits)
          if (v.isNew) v.contactId,
      }.length,
      noShows: appts.where((ApptFact a) => a.status == 'no_show').length,
      drawers: <SummaryDrawer>[
        for (final CashDayFact c in cashDays)
          SummaryDrawer(
            drawer: c.drawer,
            branch: nameOf(income.names.branches, c.branchId, ReportStrings.noBranch),
            closed: c.closed,
            differenceMinor: c.differenceMinor,
          ),
      ],
    );
  }

  final String fromDay;
  final String toDay;
  final List<SummaryAmount> byMethod;
  final int incomeMinor;
  final int expensesMinor;
  final int doctorsMinor;
  final int patientsSeen;
  final int newPatients;
  final int noShows;
  final List<SummaryDrawer> drawers;

  int get netMinor => incomeMinor - expensesMinor - doctorsMinor;

  /// Every drawer of the period is closed (and there is at least one).
  bool get allClosed => drawers.isNotEmpty && drawers.every((SummaryDrawer d) => d.closed);

  @override
  List<Object?> get props => <Object?>[
    fromDay,
    toDay,
    byMethod,
    incomeMinor,
    expensesMinor,
    doctorsMinor,
    patientsSeen,
    newPatients,
    noShows,
    drawers,
  ];
}

/// The summary of the period and, for a single day, of the same weekday a week before.
class DailySummaryData extends Equatable {
  const DailySummaryData({required this.current, this.lastWeek});

  final DailySummary current;
  final DailySummary? lastWeek;

  @override
  List<Object?> get props => <Object?>[current, lastWeek];
}

/// The daily summary as a report (T047): the first thing on the Reports tab, and a page that prints
/// and exports like any other report.
class DailySummarySpec extends ReportSpec<DailySummaryData> {
  const DailySummarySpec();

  @override
  String get id => 'daily_summary';

  @override
  String get titleKey => ReportStrings.summaryTitle;

  @override
  String get hintKey => ReportStrings.summaryHint;

  @override
  ReportSection get section => ReportSection.money;

  @override
  Future<DailySummaryData> query(ReportSource source, ReportFilter f) async {
    final PayLedger ledger = DoctorShares.ofBranch(
      await source.payLedger(f.toDay, fromDay: earnedFrom(ReportPeriod.shift(f.fromDay, -7))),
      f.branchId,
    );
    Future<DailySummary> one(String from, String to) async => DailySummary.build(
      fromDay: from,
      toDay: to,
      income: await source.income(from, to, branchId: f.branchId),
      expenses: await source.expenses(from, to, branchId: f.branchId),
      doctorsMinor: DoctorShares.statements(
        ledger,
        from,
        to,
      ).fold(0, (int a, Statement s) => a + DoctorShares.earned(s)),
      visits: await source.visits(from, to, branchId: f.branchId),
      appts: await source.appointments(from, to, branchId: f.branchId),
      cashDays: await source.cashDays(from, to, branchId: f.branchId),
    );
    return DailySummaryData(
      current: await one(f.fromDay, f.toDay),
      lastWeek: f.period.isOneDay
          ? await one(ReportPeriod.shift(f.fromDay, -7), ReportPeriod.shift(f.toDay, -7))
          : null,
    );
  }

  @override
  ReportTable toRows(DailySummaryData d, ReportFilter f) {
    final DailySummary a = d.current;
    final DailySummary? b = d.lastWeek;
    ReportNumber money(int v) => ReportNumber(v, ReportColumnKind.money);
    ReportNumber count(int v) => ReportNumber(v, ReportColumnKind.count);
    int methodBefore(ReportLabel l) {
      for (final SummaryAmount m in b?.byMethod ?? const <SummaryAmount>[]) {
        if (m.label == l) {
          return m.amountMinor;
        }
      }
      return 0;
    }

    ReportRow row(String key, Object? now, Object? before, {bool strong = false}) =>
        ReportRow(<Object?>[ReportLabel.key(key), now, if (b != null) before], strong: strong);
    return ReportTable(
      columns: <ReportColumn>[
        const ReportColumn('item', ReportStrings.colItem, ReportColumnKind.text),
        const ReportColumn('value', ReportStrings.colThisPeriod, ReportColumnKind.money),
        if (b != null)
          const ReportColumn('last_week', ReportStrings.colLastWeek, ReportColumnKind.money),
      ],
      rows: <ReportRow>[
        if (a.byMethod.isNotEmpty) row(ReportStrings.summaryByMethod, null, null),
        for (final SummaryAmount m in a.byMethod)
          ReportRow(<Object?>[
            m.label,
            money(m.amountMinor),
            if (b != null) money(methodBefore(m.label)),
          ]),
        row(
          ReportStrings.summaryIncome,
          money(a.incomeMinor),
          money(b?.incomeMinor ?? 0),
          strong: true,
        ),
        row(ReportStrings.summaryExpenses, money(a.expensesMinor), money(b?.expensesMinor ?? 0)),
        row(ReportStrings.summaryDoctors, money(a.doctorsMinor), money(b?.doctorsMinor ?? 0)),
        row(ReportStrings.summaryNet, money(a.netMinor), money(b?.netMinor ?? 0), strong: true),
        row(ReportStrings.summarySeen, count(a.patientsSeen), count(b?.patientsSeen ?? 0)),
        row(ReportStrings.summaryNew, count(a.newPatients), count(b?.newPatients ?? 0)),
        row(ReportStrings.summaryNoShows, count(a.noShows), count(b?.noShows ?? 0)),
        if (a.drawers.isNotEmpty) row(ReportStrings.summaryDrawers, null, null),
        for (final SummaryDrawer dr in a.drawers)
          ReportRow(<Object?>[
            dr.drawer,
            dr.closed
                ? money(dr.differenceMinor ?? 0)
                : const ReportLabel.key(ReportStrings.dayOpen),
            if (b != null) null,
          ]),
      ],
    );
  }
}
