import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/growth_report_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/entities/weekly_report.dart';

/// The weekly reports on this PC (specs/019 T039): the server's frozen rows (`growth_weekly_reports`, the last 52
/// weeks, synced to reports.money_ads only). Read only; opens offline. Throws; the repository maps errors.
class LocalWeeklyDatasource {
  const LocalWeeklyDatasource({required this.db});

  final AppDatabase db;

  static const String _list =
      'SELECT * FROM ${Tables.growthWeeklyReports} ORDER BY ${GrowthWeeklyReportsCols.weekStart} DESC LIMIT 52';

  static const String _one =
      'SELECT * FROM ${Tables.growthWeeklyReports} WHERE ${GrowthWeeklyReportsCols.weekStart} = ?1 LIMIT 1';

  static Object? _json(Object? raw) {
    if (raw is! String || raw.isEmpty) {
      return raw;
    }
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  static DateTime? _day(Object? v) {
    final DateTime? d = DateTime.tryParse((v as String?) ?? '');
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }

  static String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// A synced row as a [WeeklyReport].
  static WeeklyReport? fromRow(DbRow r) {
    final DateTime? week = _day(r[GrowthWeeklyReportsCols.weekStart]);
    if (week == null) {
      return null;
    }
    final Object? figures = _json(r[GrowthWeeklyReportsCols.figures]);
    final Object? alerts = _json(r[GrowthWeeklyReportsCols.alerts]);
    final Object? suggestions = _json(r[GrowthWeeklyReportsCols.suggestions]);
    final Object? late = r[GrowthWeeklyReportsCols.lateEntries];
    return WeeklyReport(
      id: r[CommonCols.id]! as String,
      weekStart: week,
      state: WeeklyState.of(r[GrowthWeeklyReportsCols.state]),
      preparedAt:
          DateTime.tryParse((r[GrowthWeeklyReportsCols.preparedAt] as String?) ?? '')?.toUtc() ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      figures: figures is Map ? figures.cast<String, Object?>() : const <String, Object?>{},
      alerts: <WeeklyAlert>[
        if (alerts is List)
          for (final Object? a in alerts)
            if (a is Map && a['kind'] is String)
              WeeklyAlert(
                kind: a['kind'] as String,
                subjectLabel: a['subject_label'] as String?,
                reason: a['reason'] as String?,
                openedDay: _day(a['opened_day']),
                closed: a['closed_at'] != null,
              ),
      ],
      suggestions: <Suggestion>[
        if (suggestions is List)
          for (final Object? s in suggestions) ?Suggestion.fromJson(s),
      ],
      lateEntries: late is num ? late.toInt() : int.tryParse('${late ?? ''}') ?? 0,
    );
  }

  Stream<List<WeeklyReport>> watchList() => db
      .watch(_list)
      .map((List<DbRow> rows) => <WeeklyReport>[for (final DbRow r in rows) ?fromRow(r)]);

  Stream<WeeklyReport?> watchOne(DateTime weekStart) => db
      .watch(_one, parameters: <Object?>[iso(weekStart)])
      .map((List<DbRow> rows) => rows.isEmpty ? null : fromRow(rows.first));
}
