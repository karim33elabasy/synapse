import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/patients/data/datasources/main_timeline_datasource.dart';
import 'package:synapse/features/patients/data/datasources/patient_timeline_sql.dart';
import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';

/// The timeline read model: one UNION query over the tables, no table of its own.
class LocalTimelineDatasource implements MainTimelineDatasource {
  const LocalTimelineDatasource({required this.db});

  final AppDatabase db;

  @override
  Future<TimelinePage> page({
    required String patientId,
    required Set<TimelineGroup> groups,
    required bool withAudit,
    TimelineCursor? cursor,
  }) async {
    final ({String sql, List<Object?> params}) q = PatientTimelineSql.page(
      rootId: patientId,
      groups: groups,
      withAudit: withAudit,
      cursor: cursor,
    );
    final List<DbRow> rows = await db.getAll(q.sql, q.params);
    final bool more = rows.length > PatientTimelineSql.pageSize;
    final List<TimelineEntry> entries = rows
        .take(PatientTimelineSql.pageSize)
        .map(_entry)
        .toList(growable: false);
    return TimelinePage(
      entries: entries,
      nextCursor: more && entries.isNotEmpty
          ? TimelineCursor(at: entries.last.at, id: entries.last.id)
          : null,
    );
  }

  static TimelineEntry _entry(DbRow r) {
    return TimelineEntry(
      at: DateTime.tryParse(r['at'] as String? ?? '')?.toUtc() ?? DateTime.utc(1970),
      id: r['id'] as String? ?? '',
      group: TimelineGroup.fromValue(r['grp'] as String?),
      type: r['type'] as String? ?? '',
      branchId: _text(r['branch_id']),
      actorId: _text(r['actor_id']),
      args: _args(r['args']),
    );
  }

  static String? _text(Object? v) {
    final String? s = v as String?;
    return s == null || s.isEmpty ? null : s;
  }

  static Map<String, Object?> _args(Object? v) {
    if (v is! String || v.isEmpty) {
      return const <String, Object?>{};
    }
    try {
      final Object? d = jsonDecode(v);
      if (d is Map) {
        return d.map((Object? k, Object? e) => MapEntry<String, Object?>('$k', e));
      }
    } on FormatException {
      // fall through to empty args
    }
    return const <String, Object?>{};
  }
}
