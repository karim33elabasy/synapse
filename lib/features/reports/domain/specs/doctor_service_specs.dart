import 'package:equatable/equatable.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/rules/income_parts.dart';
import 'package:synapse/features/reports/domain/specs/spec_kit.dart';

class DoctorsData extends Equatable {
  const DoctorsData({required this.ledger, this.names = const ReportNames()});

  final PayLedger ledger;
  final ReportNames names;

  @override
  List<Object?> get props => <Object?>[ledger, names];
}

/// Doctors (FR-023): per doctor what they earned, what was paid and the balance, each figure taken
/// from that doctor's statement for the period, so the report equals the statements.
class DoctorsSpec extends ReportSpec<DoctorsData> {
  const DoctorsSpec();

  @override
  String get id => 'doctors';

  @override
  String get titleKey => ReportStrings.doctorsTitle;

  @override
  String get hintKey => ReportStrings.doctorsHint;

  @override
  ReportSection get section => ReportSection.money;

  @override
  Set<ReportFilterKind> get filters => const <ReportFilterKind>{
    ReportFilterKind.branch,
    ReportFilterKind.doctor,
  };

  @override
  Future<DoctorsData> query(ReportSource source, ReportFilter f) async =>
      DoctorsData(ledger: await source.payLedger(f.toDay), names: await source.names());

  @override
  ReportTable toRows(DoctorsData d, ReportFilter f) {
    final List<Statement> all = DoctorShares.statements(
      DoctorShares.ofBranch(d.ledger, f.branchId),
      f.fromDay,
      f.toDay,
      doctorId: f.doctorId,
    );
    List<Object?> cells(Object label, List<int> v) => <Object?>[label, ...v];
    List<int> figures(Statement s) => <int>[
      s.openingMinor,
      DoctorShares.earned(s),
      s.adjustmentsMinor,
      s.payoutsMinor,
      s.advancesMinor,
      s.closingMinor,
      s.advanceLeftMinor,
    ];
    final List<int> totals = List<int>.filled(7, 0);
    final List<ReportRow> rows = <ReportRow>[];
    for (final Statement s in all) {
      final List<int> v = figures(s);
      for (int i = 0; i < v.length; i++) {
        totals[i] += v[i];
      }
      rows.add(ReportRow(cells(nameOf(d.names.doctors, s.doctorId, ReportStrings.noDoctor), v)));
    }
    rows.sort((ReportRow a, ReportRow b) => (b.cells[2]! as int).compareTo(a.cells[2]! as int));
    return ReportTable(
      columns: const <ReportColumn>[
        ReportColumn('doctor', ReportStrings.colDoctor, ReportColumnKind.text),
        ReportColumn('opening', ReportStrings.colOpening, ReportColumnKind.money),
        ReportColumn('earned', ReportStrings.colEarned, ReportColumnKind.money),
        ReportColumn('adjustments', ReportStrings.colAdjustments, ReportColumnKind.money),
        ReportColumn('paid', ReportStrings.colPaid, ReportColumnKind.money),
        ReportColumn('advances', ReportStrings.colAdvances, ReportColumnKind.money),
        ReportColumn('balance', ReportStrings.colBalance, ReportColumnKind.money),
        ReportColumn('advance_left', ReportStrings.colAdvanceLeft, ReportColumnKind.money),
      ],
      rows: rows,
      totals: ReportRow(cells(totalLabel, totals)),
      chartLabel: 0,
      chartValue: 2,
    );
  }
}

class ServicesData extends Equatable {
  const ServicesData({required this.lines, this.names = const ReportNames()});

  final List<ServiceLineFact> lines;
  final ReportNames names;

  @override
  List<Object?> get props => <Object?>[lines, names];
}

/// Services (FR-023): how many of each service were invoiced, for how much, and the average price,
/// on invoices issued in the period and not voided.
class ServicesSpec extends ReportSpec<ServicesData> {
  const ServicesSpec();

  @override
  String get id => 'services';

  @override
  String get titleKey => ReportStrings.servicesTitle;

  @override
  String get hintKey => ReportStrings.servicesHint;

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
    ReportGroupBy.service,
    ReportGroupBy.category,
    ReportGroupBy.doctor,
  ];

  @override
  Future<ServicesData> query(ReportSource source, ReportFilter f) async => ServicesData(
    lines: await source.serviceLines(
      f.fromDay,
      f.toDay,
      branchId: f.branchId,
      doctorId: f.doctorId,
    ),
    names: await source.names(),
  );

  @override
  ReportTable toRows(ServicesData d, ReportFilter f) {
    final ReportGroupBy? g = groupOf(f);
    final GroupSums sums = GroupSums(2);
    for (final ServiceLineFact l in d.lines) {
      final ReportGroup group = switch (g) {
        ReportGroupBy.category => ReportGroup(
          l.categoryId ?? '~',
          nameOf(d.names.categories, l.categoryId, ReportStrings.noCategory),
        ),
        ReportGroupBy.doctor => ReportGroup(
          l.doctorId ?? '~',
          nameOf(d.names.doctors, l.doctorId, ReportStrings.noDoctor),
        ),
        _ => ReportGroup(l.itemId ?? '~', nameOf(d.names.items, l.itemId, ReportStrings.noService)),
      };
      sums.add(group, 0, l.qty);
      sums.add(group, 1, l.totalMinor);
    }
    List<Object?> cells(Object label, List<int> v) => <Object?>[
      label,
      v[0],
      v[1],
      v[0] == 0 ? 0 : _avg(v[1], v[0]),
    ];
    return ReportTable(
      columns: <ReportColumn>[
        groupColumn(g),
        const ReportColumn('count', ReportStrings.colCount, ReportColumnKind.count),
        const ReportColumn('invoiced', ReportStrings.colInvoiced, ReportColumnKind.money),
        const ReportColumn('average', ReportStrings.colAverage, ReportColumnKind.money),
      ],
      rows: <ReportRow>[
        for (final ReportGroup r in sums.ordered(time: false, byIndex: 1))
          ReportRow(cells(r.label, sums.of(r.id))),
      ],
      totals: ReportRow(cells(totalLabel, sums.totals())),
      chartLabel: 0,
      chartValue: 2,
    );
  }

  /// [total] ÷ [count], half up.
  static int _avg(int total, int count) =>
      total >= 0 ? (2 * total + count) ~/ (2 * count) : -_avg(-total, count);
}
