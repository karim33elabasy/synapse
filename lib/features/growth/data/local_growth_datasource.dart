import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/growth_report_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';

/// The Growth rows on this PC (specs/019). The figures' queries are added with their stories (T016, T021, T026,
/// T029); this skeleton reads the clinic's settings.
class LocalGrowthDatasource {
  const LocalGrowthDatasource({required this.db});

  final AppDatabase db;

  static const String _settings =
      'SELECT * FROM ${Tables.growthSettings} ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1';

  static DateTime? _day(Object? v) {
    final DateTime? d = DateTime.tryParse((v as String?) ?? '');
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }

  static Map<String, num> _thresholds(Object? raw) {
    if (raw is! String || raw.isEmpty) {
      return const <String, num>{};
    }
    try {
      final Object? m = jsonDecode(raw);
      if (m is! Map) {
        return const <String, num>{};
      }
      return <String, num>{
        for (final MapEntry<dynamic, dynamic> e in m.entries)
          if (e.key is String && e.value is num) e.key as String: e.value as num,
      };
    } on FormatException {
      return const <String, num>{};
    }
  }

  static GrowthSettings settingsFrom(DbRow? r) {
    if (r == null) {
      return const GrowthSettings();
    }
    final Object? week = r[GrowthSettingsCols.weekStart];
    return GrowthSettings(
      startDate: _day(r[GrowthSettingsCols.startDate]),
      weekStart: week is int && week >= 1 && week <= 7 ? week : 6,
      thresholds: _thresholds(r[GrowthSettingsCols.thresholds]),
      monthsPreparedAt: DateTime.tryParse(
        (r[GrowthSettingsCols.monthsPreparedAt] as String?) ?? '',
      )?.toUtc(),
    );
  }

  /// The clinic's settings; the defaults until the row has synced.
  Stream<GrowthSettings> watchSettings() =>
      db.watch(_settings).map((List<DbRow> rows) => settingsFrom(rows.isEmpty ? null : rows.first));
}
