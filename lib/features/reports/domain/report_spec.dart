import 'package:equatable/equatable.dart';
import 'package:synapse/features/reports/domain/report_filter.dart';
import 'package:synapse/features/reports/domain/report_source.dart';

export 'package:synapse/features/reports/domain/report_filter.dart';

/// Where a report sits in the list on the Reports tab.
enum ReportSection { money, patients, control }

/// The filters a report shows besides its dates.
enum ReportFilterKind { branch, doctor, groupBy, member, action }

/// What a column holds, which decides how a cell is shown, printed and exported.
enum ReportColumnKind {
  /// A [ReportLabel] (a name, or words the screen translates).
  text,

  /// A clinic day, `yyyy-MM-dd`.
  date,

  /// A date and time (ISO 8601).
  dateTime,

  /// An amount in minor units (`int`).
  money,

  /// A count (`int`).
  count,

  /// Basis points (`int`, 10000 = 100%).
  percent,
}

class ReportColumn extends Equatable {
  const ReportColumn(this.key, this.titleKey, this.kind);

  /// Stable id (`amount`, `doctor`…), used by tests and the chart.
  final String key;

  /// The column heading (a translation key).
  final String titleKey;
  final ReportColumnKind kind;

  bool get isNumber =>
      kind == ReportColumnKind.money ||
      kind == ReportColumnKind.count ||
      kind == ReportColumnKind.percent;

  @override
  List<Object?> get props => <Object?>[key, titleKey, kind];
}

/// Words in a cell. The domain does not translate: a label is a name as stored ([text]), a name in
/// two languages ([ar]/[en], with [key] as the words when both are empty), or a translation key
/// with arguments.
class ReportLabel extends Equatable {
  const ReportLabel.text(String this.text)
    : key = null,
      args = const <String>[],
      ar = null,
      en = null;

  const ReportLabel.key(String this.key, {this.args = const <String>[]})
    : text = null,
      ar = null,
      en = null;

  const ReportLabel.names({required String this.ar, required String this.en, this.key})
    : text = null,
      args = const <String>[];

  final String? text;
  final String? key;
  final List<String> args;
  final String? ar;
  final String? en;

  @override
  List<Object?> get props => <Object?>[text, key, args, ar, en];
}

/// A number in a column of another kind (the daily summary mixes amounts and counts in one column).
class ReportNumber extends Equatable {
  const ReportNumber(this.value, this.kind);

  final int value;
  final ReportColumnKind kind;

  @override
  List<Object?> get props => <Object?>[value, kind];
}

/// One row. [cells] follow the table's columns: a [ReportLabel] for text, `String` for dates,
/// `int` (minor units, counts, basis points) or a [ReportNumber] for numbers, `null` for empty.
class ReportRow extends Equatable {
  const ReportRow(this.cells, {this.strong = false, this.openId});

  final List<Object?> cells;

  /// What tapping the row opens (QA2 F44: an open cash day offers to close it); null: the row is not tappable.
  final String? openId;

  /// A subtotal or headline line, shown in bold.
  final bool strong;

  @override
  List<Object?> get props => <Object?>[cells, strong, openId];
}

/// What a report shows: the same object feeds the screen, the PDF and the Excel file, so their
/// numbers are identical (FR-024).
class ReportTable extends Equatable {
  const ReportTable({
    required this.columns,
    required this.rows,
    this.totals,
    this.chartLabel,
    this.chartValue,
    this.truncated = false,
  });

  final List<ReportColumn> columns;
  final List<ReportRow> rows;

  /// The totals row (null when totals make no sense, e.g. the activity log).
  final ReportRow? totals;

  /// The bar chart: the column of the bar names and of their values (both null: no chart).
  final int? chartLabel;
  final int? chartValue;

  /// More rows matched than are shown (the activity log keeps the newest).
  final bool truncated;

  int indexOf(String key) => columns.indexWhere((ReportColumn c) => c.key == key);

  /// The int in column [key] of [row] (0 when empty).
  int intAt(ReportRow row, String key) {
    final Object? v = row.cells[indexOf(key)];
    return v is int ? v : (v is ReportNumber ? v.value : 0);
  }

  /// Column [key] summed over the rows.
  int sum(String key) => rows.fold(0, (int a, ReportRow r) => a + intAt(r, key));

  @override
  List<Object?> get props => <Object?>[columns, rows, totals, chartLabel, chartValue, truncated];
}

/// One report (research R8): what it is, the filters it offers, how it reads the local data
/// ([query]) and how it turns that into rows ([toRows], pure). The one report page renders any
/// spec; the PDF and the Excel file are made from the same [ReportTable].
abstract class ReportSpec<D> {
  const ReportSpec();

  String get id;

  /// The report's name and its one-line hint (translation keys).
  String get titleKey;
  String get hintKey;
  ReportSection get section;

  /// The filters it shows besides the dates.
  Set<ReportFilterKind> get filters => const <ReportFilterKind>{ReportFilterKind.branch};

  /// The groupings offered (the first is the default); empty when there is no choice.
  List<ReportGroupBy> get groupBys => const <ReportGroupBy>[];

  ReportGroupBy? groupOf(ReportFilter f) =>
      groupBys.isEmpty ? null : (groupBys.contains(f.groupBy) ? f.groupBy : groupBys.first);

  Future<D> query(ReportSource source, ReportFilter filter);

  ReportTable toRows(D data, ReportFilter filter);

  Future<ReportTable> run(ReportSource source, ReportFilter filter) async =>
      toRows(await query(source, filter), filter);
}
