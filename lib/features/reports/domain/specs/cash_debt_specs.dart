import 'package:equatable/equatable.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/specs/spec_kit.dart';

class CashDaysData extends Equatable {
  const CashDaysData({required this.days, this.names = const ReportNames()});

  final List<CashDayFact> days;
  final ReportNames names;

  @override
  List<Object?> get props => <Object?>[days, names];
}

/// Cash days (FR-023): each drawer's day with its opening, expected and counted cash, the
/// difference and the money that arrived after it was closed. A closed day shows its closing.
class CashDaysSpec extends ReportSpec<CashDaysData> {
  const CashDaysSpec();

  @override
  String get id => 'cash_days';

  @override
  String get titleKey => ReportStrings.cashDaysTitle;

  @override
  String get hintKey => ReportStrings.cashDaysHint;

  @override
  ReportSection get section => ReportSection.money;

  @override
  Future<CashDaysData> query(ReportSource source, ReportFilter f) async => CashDaysData(
    days: await source.cashDays(f.fromDay, f.toDay, branchId: f.branchId),
    names: await source.names(),
  );

  @override
  ReportTable toRows(CashDaysData d, ReportFilter f) {
    final List<CashDayFact> days = List<CashDayFact>.of(d.days)
      ..sort((CashDayFact a, CashDayFact b) {
        final int c = a.day.compareTo(b.day);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    int diff = 0;
    int late = 0;
    for (final CashDayFact c in days) {
      diff += c.differenceMinor ?? 0;
      late += c.lateCount;
    }
    return ReportTable(
      columns: const <ReportColumn>[
        ReportColumn('day', ReportStrings.colDay, ReportColumnKind.date),
        ReportColumn('drawer', ReportStrings.colDrawer, ReportColumnKind.text),
        ReportColumn('branch', ReportStrings.colBranch, ReportColumnKind.text),
        ReportColumn('state', ReportStrings.colState, ReportColumnKind.text),
        ReportColumn('opening', ReportStrings.colOpeningCash, ReportColumnKind.money),
        ReportColumn('expected', ReportStrings.colExpected, ReportColumnKind.money),
        ReportColumn('counted', ReportStrings.colCounted, ReportColumnKind.money),
        ReportColumn('difference', ReportStrings.colDifference, ReportColumnKind.money),
        ReportColumn('late', ReportStrings.colLate, ReportColumnKind.count),
      ],
      rows: <ReportRow>[
        for (final CashDayFact c in days)
          ReportRow(<Object?>[
            c.day,
            c.drawer,
            nameOf(d.names.branches, c.branchId, ReportStrings.noBranch),
            ReportLabel.key(c.closed ? ReportStrings.dayClosed : ReportStrings.dayOpen),
            c.openingMinor,
            c.expectedMinor,
            c.countedMinor,
            c.differenceMinor,
            c.lateCount,
          ], openId: c.closed ? null : c.id),
      ],
      totals: ReportRow(<Object?>[totalLabel, null, null, null, null, null, null, diff, late]),
    );
  }
}

/// Who owes the clinic, by how old the debt is (FR-023): each patient's unpaid invoices up to the
/// end of the period, in 0–30, 31–60, 61–90 and over 90 days.
class DebtsSpec extends ReportSpec<List<DebtFact>> {
  const DebtsSpec();

  @override
  String get id => 'debts';

  @override
  String get titleKey => ReportStrings.debtsTitle;

  @override
  String get hintKey => ReportStrings.debtsHint;

  @override
  ReportSection get section => ReportSection.money;

  @override
  Set<ReportFilterKind> get filters => const <ReportFilterKind>{
    ReportFilterKind.branch,
    ReportFilterKind.doctor,
  };

  @override
  Future<List<DebtFact>> query(ReportSource source, ReportFilter f) =>
      source.debts(f.toDay, branchId: f.branchId, doctorId: f.doctorId);

  /// The age bucket (0–3) of a debt from [issuedDay], [asOf].
  static int bucket(String issuedDay, String asOf) {
    final int age = ReportPeriod.daysBetween(issuedDay, asOf);
    return age <= 30 ? 0 : (age <= 60 ? 1 : (age <= 90 ? 2 : 3));
  }

  @override
  ReportTable toRows(List<DebtFact> debts, ReportFilter f) {
    final Map<String, List<int>> owed = <String, List<int>>{};
    final Map<String, DebtFact> who = <String, DebtFact>{};
    final List<int> totals = List<int>.filled(5, 0);
    for (final DebtFact d in debts) {
      if (d.owedMinor <= 0) {
        continue;
      }
      final List<int> v = owed[d.contactId] ??= List<int>.filled(5, 0);
      who.putIfAbsent(d.contactId, () => d);
      final int b = bucket(d.issuedDay, f.toDay);
      v[b] += d.owedMinor;
      v[4] += d.owedMinor;
      totals[b] += d.owedMinor;
      totals[4] += d.owedMinor;
    }
    final List<String> ids = owed.keys.toList()
      ..sort((String a, String b) => owed[b]![4].compareTo(owed[a]![4]));
    return ReportTable(
      columns: const <ReportColumn>[
        ReportColumn('patient', ReportStrings.colPatient, ReportColumnKind.text),
        ReportColumn('phone', ReportStrings.colPhone, ReportColumnKind.text),
        ReportColumn('d0', ReportStrings.colAge0, ReportColumnKind.money),
        ReportColumn('d31', ReportStrings.colAge31, ReportColumnKind.money),
        ReportColumn('d61', ReportStrings.colAge61, ReportColumnKind.money),
        ReportColumn('d90', ReportStrings.colAge90, ReportColumnKind.money),
        ReportColumn('owed', ReportStrings.colOwed, ReportColumnKind.money),
      ],
      rows: <ReportRow>[
        for (final String id in ids)
          ReportRow(<Object?>[
            who[id]!.patient,
            who[id]!.phone == null ? null : ReportLabel.text(who[id]!.phone!),
            ...owed[id]!,
          ]),
      ],
      totals: ReportRow(<Object?>[totalLabel, null, ...totals]),
    );
  }
}
