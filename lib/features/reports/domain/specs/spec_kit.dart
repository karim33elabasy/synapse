import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';

/// Shared pieces of the report specs: the group a row falls in, and sums per group.

/// One group of rows: [id] keys it, [label] is its first cell (a [ReportLabel], or a day as a
/// `yyyy-MM-dd` / month as a `yyyy-MM` string), [sort] orders time groups.
class ReportGroup {
  const ReportGroup(this.id, this.label, {String? sort}) : sort = sort ?? id;

  final String id;
  final Object label;
  final String sort;
}

/// The name of [id] in [names]; [noneKey]'s words when there is no id or no such name.
ReportLabel nameOf(Map<String, ReportLabel> names, String? id, String noneKey) =>
    id == null ? ReportLabel.key(noneKey) : (names[id] ?? ReportLabel.key(noneKey));

/// The group of a day (or its month).
ReportGroup dayGroup(String day, {bool month = false}) {
  final String id = month ? day.substring(0, 7) : day;
  return ReportGroup(id, id);
}

/// The group of an ISO weekday of [day] (sorted from the clinic's week start, Saturday first).
ReportGroup weekdayGroup(String day) {
  final int wd = DateTime.parse(day).weekday;
  return ReportGroup('wd$wd', ReportLabel.key(TimeStrings.weekday(wd)), sort: '${(wd + 1) % 7}');
}

/// The group of an appointment time `HH:MM` (by its hour); no time is its own group, last.
ReportGroup hourGroup(String? starts) {
  if (starts == null || starts.length < 2) {
    return const ReportGroup('h--', ReportLabel.key(ReportStrings.noTime), sort: '99');
  }
  final String h = starts.substring(0, 2);
  return ReportGroup('h$h', ReportLabel.text('$h:00'), sort: h);
}

/// The first column of a grouped report: a date column for days and months, text otherwise.
ReportColumn groupColumn(ReportGroupBy? g) => switch (g) {
  ReportGroupBy.day => const ReportColumn('group', ReportStrings.colDay, ReportColumnKind.date),
  ReportGroupBy.month => const ReportColumn('group', ReportStrings.colMonth, ReportColumnKind.date),
  ReportGroupBy.method => const ReportColumn(
    'group',
    ReportStrings.colMethod,
    ReportColumnKind.text,
  ),
  ReportGroupBy.doctor => const ReportColumn(
    'group',
    ReportStrings.colDoctor,
    ReportColumnKind.text,
  ),
  ReportGroupBy.service => const ReportColumn(
    'group',
    ReportStrings.colService,
    ReportColumnKind.text,
  ),
  ReportGroupBy.category => const ReportColumn(
    'group',
    ReportStrings.colCategory,
    ReportColumnKind.text,
  ),
  ReportGroupBy.branch => const ReportColumn(
    'group',
    ReportStrings.colBranch,
    ReportColumnKind.text,
  ),
  ReportGroupBy.source => const ReportColumn(
    'group',
    ReportStrings.colSource,
    ReportColumnKind.text,
  ),
  ReportGroupBy.hour => const ReportColumn('group', ReportStrings.colHour, ReportColumnKind.text),
  ReportGroupBy.weekday => const ReportColumn(
    'group',
    ReportStrings.colWeekday,
    ReportColumnKind.text,
  ),
  null => const ReportColumn('group', ReportStrings.colItem, ReportColumnKind.text),
};

/// True for the groupings whose rows read in time order (the others read largest first).
bool timeOrdered(ReportGroupBy? g) =>
    g == ReportGroupBy.day ||
    g == ReportGroupBy.month ||
    g == ReportGroupBy.hour ||
    g == ReportGroupBy.weekday;

/// Sums of several numbers per group, kept in the order groups first appear.
class GroupSums {
  GroupSums(this.width);

  final int width;
  final Map<String, ReportGroup> _groups = <String, ReportGroup>{};
  final Map<String, List<int>> _sums = <String, List<int>>{};

  void add(ReportGroup g, int index, int amount) {
    _groups.putIfAbsent(g.id, () => g);
    (_sums[g.id] ??= List<int>.filled(width, 0))[index] += amount;
  }

  /// Makes sure [g] has a row even with nothing in it.
  void touch(ReportGroup g) {
    _groups.putIfAbsent(g.id, () => g);
    _sums.putIfAbsent(g.id, () => List<int>.filled(width, 0));
  }

  List<int> of(String id) => _sums[id] ?? List<int>.filled(width, 0);

  /// The groups, in time order or by [byIndex] (largest first).
  List<ReportGroup> ordered({required bool time, int byIndex = 0}) {
    final List<ReportGroup> out = _groups.values.toList();
    if (time) {
      out.sort((ReportGroup a, ReportGroup b) => a.sort.compareTo(b.sort));
    } else {
      out.sort((ReportGroup a, ReportGroup b) {
        final int c = of(b.id)[byIndex].compareTo(of(a.id)[byIndex]);
        return c != 0 ? c : a.sort.compareTo(b.sort);
      });
    }
    return out;
  }

  List<int> totals() {
    final List<int> t = List<int>.filled(width, 0);
    for (final List<int> s in _sums.values) {
      for (int i = 0; i < width; i++) {
        t[i] += s[i];
      }
    }
    return t;
  }
}

/// The totals row's first cell.
const ReportLabel totalLabel = ReportLabel.key(ReportStrings.total);

/// [part] of [whole] in basis points, rounded half up (0 when [whole] is 0).
int basisPoints(int part, int whole) => whole == 0 ? 0 : ((part * 20000 + whole) ~/ (2 * whole));

/// Where the pay rows must start for what doctors earned from [fromDay] on: the first of its month
/// (a monthly guarantee compares the whole month).
String earnedFrom(String fromDay) => '${fromDay.substring(0, 7)}-01';
