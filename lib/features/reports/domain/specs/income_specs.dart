import 'package:equatable/equatable.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/rules/income_parts.dart';
import 'package:synapse/features/reports/domain/specs/spec_kit.dart';

/// Income (FR-023): what was received, less refunds, grouped by day, method, doctor, service,
/// category or branch. Every grouping is the same parts added up differently, so each one comes to
/// the same total.
class IncomeSpec extends ReportSpec<IncomeData> {
  const IncomeSpec();

  @override
  String get id => 'income';

  @override
  String get titleKey => ReportStrings.incomeTitle;

  @override
  String get hintKey => ReportStrings.incomeHint;

  @override
  ReportSection get section => ReportSection.money;

  @override
  Set<ReportFilterKind> get filters => const <ReportFilterKind>{
    ReportFilterKind.branch,
    ReportFilterKind.doctor,
    ReportFilterKind.groupBy,
  };

  @override
  List<ReportGroupBy> get groupBys => const <ReportGroupBy>[
    ReportGroupBy.day,
    ReportGroupBy.method,
    ReportGroupBy.doctor,
    ReportGroupBy.service,
    ReportGroupBy.category,
    ReportGroupBy.branch,
    ReportGroupBy.month,
  ];

  @override
  Future<IncomeData> query(ReportSource source, ReportFilter f) =>
      source.income(f.fromDay, f.toDay, branchId: f.branchId);

  static const int _received = 0;
  static const int _refunded = 1;
  static const int _income = 2;
  static const int _count = 3;

  @override
  ReportTable toRows(IncomeData data, ReportFilter f) {
    final ReportGroupBy? g = groupOf(f);
    final ReportNames n = data.names;
    final GroupSums sums = GroupSums(4);
    final Map<String, Set<String>> counted = <String, Set<String>>{};
    for (final IncomePart p in IncomeParts.of(data)) {
      if (f.doctorId != null && p.line?.doctorId != f.doctorId) {
        continue;
      }
      final ReportGroup group = _group(g, p, n);
      sums.add(group, p.amountMinor >= 0 ? _received : _refunded, p.amountMinor.abs());
      sums.add(group, _income, p.amountMinor);
      if (p.amountMinor > 0 && (counted[group.id] ??= <String>{}).add(p.payment.id)) {
        sums.add(group, _count, 1);
      }
    }
    final List<int> t = sums.totals();
    // A payment spread over several groups is one payment in the total.
    final int payments = <String>{for (final Set<String> ids in counted.values) ...ids}.length;
    return ReportTable(
      columns: <ReportColumn>[
        groupColumn(g),
        const ReportColumn('payments', ReportStrings.colPayments, ReportColumnKind.count),
        const ReportColumn('received', ReportStrings.colReceived, ReportColumnKind.money),
        const ReportColumn('refunded', ReportStrings.colRefunded, ReportColumnKind.money),
        const ReportColumn('income', ReportStrings.colIncome, ReportColumnKind.money),
        const ReportColumn('share', ReportStrings.colShare, ReportColumnKind.percent),
      ],
      rows: <ReportRow>[
        for (final ReportGroup r in sums.ordered(time: timeOrdered(g), byIndex: _income))
          ReportRow(<Object?>[
            r.label,
            sums.of(r.id)[_count],
            sums.of(r.id)[_received],
            sums.of(r.id)[_refunded],
            sums.of(r.id)[_income],
            basisPoints(sums.of(r.id)[_income], t[_income]),
          ]),
      ],
      totals: ReportRow(<Object?>[
        totalLabel,
        payments,
        t[_received],
        t[_refunded],
        t[_income],
        t[_income] == 0 ? 0 : 10000,
      ]),
      chartLabel: 0,
      chartValue: 4,
    );
  }

  static ReportGroup _group(ReportGroupBy? g, IncomePart p, ReportNames n) {
    final PaymentFact pay = p.payment;
    final LineFact? line = p.line;
    ReportGroup named(String? id, Map<String, ReportLabel> names, String noneKey) {
      if (line == null && g != ReportGroupBy.method && g != ReportGroupBy.branch) {
        return const ReportGroup('-', ReportLabel.key(ReportStrings.notOnVisit), sort: '~');
      }
      return ReportGroup(id ?? '~', nameOf(names, id, noneKey), sort: id ?? '~');
    }

    return switch (g) {
      ReportGroupBy.day || null => dayGroup(pay.day),
      ReportGroupBy.month => dayGroup(pay.day, month: true),
      ReportGroupBy.method => named(pay.methodId, n.methods, ReportStrings.noMethod),
      ReportGroupBy.doctor => named(line?.doctorId, n.doctors, ReportStrings.noDoctor),
      ReportGroupBy.service => named(line?.itemId, n.items, ReportStrings.noService),
      ReportGroupBy.category => named(line?.categoryId, n.categories, ReportStrings.noCategory),
      ReportGroupBy.branch => named(pay.branchId, n.branches, ReportStrings.noBranch),
      _ => dayGroup(pay.day),
    };
  }
}

/// What "Expenses and net" reads: income, expenses and every doctor's pay rows.
class ExpensesNetData extends Equatable {
  const ExpensesNetData({required this.income, required this.expenses, required this.ledger});

  final IncomeData income;
  final List<ExpenseFact> expenses;
  final PayLedger ledger;

  @override
  List<Object?> get props => <Object?>[income, expenses, ledger];
}

/// Expenses and net (FR-023, FR-026): income − expenses − doctors' shares = net, by day or month.
/// The doctors' shares come from the same statement builder as the doctors' statements.
class ExpensesNetSpec extends ReportSpec<ExpensesNetData> {
  const ExpensesNetSpec();

  @override
  String get id => 'expenses_net';

  @override
  String get titleKey => ReportStrings.netTitle;

  @override
  String get hintKey => ReportStrings.netHint;

  @override
  ReportSection get section => ReportSection.money;

  @override
  Set<ReportFilterKind> get filters => const <ReportFilterKind>{
    ReportFilterKind.branch,
    ReportFilterKind.groupBy,
  };

  @override
  List<ReportGroupBy> get groupBys => const <ReportGroupBy>[ReportGroupBy.day, ReportGroupBy.month];

  @override
  Future<ExpensesNetData> query(ReportSource source, ReportFilter f) async => ExpensesNetData(
    income: await source.income(f.fromDay, f.toDay, branchId: f.branchId),
    expenses: await source.expenses(f.fromDay, f.toDay, branchId: f.branchId),
    ledger: await source.payLedger(f.toDay, fromDay: earnedFrom(f.fromDay)),
  );

  @override
  ReportTable toRows(ExpensesNetData d, ReportFilter f) {
    final bool month = groupOf(f) == ReportGroupBy.month;
    final GroupSums sums = GroupSums(3);
    for (final PaymentFact p in d.income.payments) {
      sums.add(dayGroup(p.day, month: month), 0, p.amountMinor);
    }
    for (final ExpenseFact e in d.expenses) {
      sums.add(dayGroup(e.day, month: month), 1, e.amountMinor);
    }
    final Map<String, int> shares = DoctorShares.byDay(
      DoctorShares.statements(DoctorShares.ofBranch(d.ledger, f.branchId), f.fromDay, f.toDay),
    );
    for (final MapEntry<String, int> s in shares.entries) {
      sums.add(dayGroup(s.key, month: month), 2, s.value);
    }
    List<Object?> cells(Object label, List<int> v) => <Object?>[
      label,
      v[0],
      v[1],
      v[2],
      v[0] - v[1] - v[2],
    ];
    return ReportTable(
      columns: <ReportColumn>[
        groupColumn(month ? ReportGroupBy.month : ReportGroupBy.day),
        const ReportColumn('income', ReportStrings.colIncome, ReportColumnKind.money),
        const ReportColumn('expenses', ReportStrings.colExpenses, ReportColumnKind.money),
        const ReportColumn('doctors', ReportStrings.colDoctorShares, ReportColumnKind.money),
        const ReportColumn('net', ReportStrings.colNet, ReportColumnKind.money),
      ],
      rows: <ReportRow>[
        for (final ReportGroup g in sums.ordered(time: true))
          ReportRow(cells(g.label, sums.of(g.id))),
      ],
      totals: ReportRow(cells(totalLabel, sums.totals())),
      chartLabel: 0,
      chartValue: 4,
    );
  }
}
