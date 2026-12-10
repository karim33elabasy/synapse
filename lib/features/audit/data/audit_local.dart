import 'dart:convert';

import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/audit/domain/audit_entry.dart';

/// Reads the synced `audit_log` on this PC.
class AuditLocal {
  const AuditLocal({required this.db});

  final AppDatabase db;

  Stream<List<AuditEntry>> watch(AuditFilter f) {
    final List<Object?> args = <Object?>[];
    final StringBuffer where = StringBuffer('1 = 1');
    final List<String>? actions = AuditActions.of(f.group);
    if (actions != null) {
      where.write(' AND a.action IN (${List<String>.filled(actions.length, '?').join(',')})');
      args.addAll(actions);
    }
    if (f.memberId != null) {
      where.write(' AND a.actor_member_id = ?');
      args.add(f.memberId);
    }
    // The same day-text comparison Reports -> Activity log uses (`ReportsSql.audit`), so both
    // screens list the same rows for the same days.
    if (f.from != null) {
      where.write(' AND a.at >= ?');
      args.add(dayText(f.from!));
    }
    if (f.to != null) {
      where.write(' AND a.at < ?');
      args.add(dayText(f.to!));
    }
    args.add(f.limit);
    final String sql =
        'SELECT a.id, a.action, a.at, a.entity, a.entity_id, a.reason, a.diff, '
        '${SystemMember.nameSql('m')} AS member_name '
        'FROM ${Tables.auditLog} a LEFT JOIN ${Tables.members} m ON m.id = a.actor_member_id '
        'WHERE $where ORDER BY a.at DESC LIMIT ?';
    return db.watch(sql, parameters: args).map((List<DbRow> rows) => rows.map(parse).toList());
  }

  /// Members that can be picked in the "Who" filter.
  Future<List<({String id, String name})>> members() async {
    final List<DbRow> rows = await db.getAll(
      'SELECT id, display_name FROM ${Tables.members} m WHERE ${SystemMember.staffOnlySql('m')} '
      'ORDER BY display_name COLLATE NOCASE',
    );
    return rows
        .map((DbRow r) => (id: r['id']! as String, name: (r['display_name'] ?? '') as String))
        .toList();
  }

  /// `yyyy-MM-dd` of [d], as the audit rows' `at` text starts.
  static String dayText(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Reads one row. Total: a row of any shape gives an entry (an odd `diff` is kept as raw JSON),
  /// never an exception, so one strange row cannot take the whole page down.
  static AuditEntry parse(DbRow r) {
    final String id = _text(r['id']) ?? '';
    final String action = _text(r['action']) ?? '';
    final DateTime at =
        DateTime.tryParse(_text(r['at']) ?? '')?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0);
    try {
      final Map<String, Object?> diff = _object(r['diff']);
      return AuditEntry(
        id: id,
        action: action,
        at: at,
        memberName: _text(r['member_name']),
        entity: _text(r['entity']),
        entityId: _text(r['entity_id']),
        reason: _text(r['reason']),
        added: _strings(diff['added']),
        removed: _strings(diff['removed']),
        limitsBefore: _object(diff['limits_before']),
        limitsAfter: _object(diff['limits_after']),
        name: _name(diff),
        decision: _text(diff['decision']) ?? _text(diff['status']),
        rawDiff: _raw(r['diff'], diff),
      );
    } on Object {
      return AuditEntry(
        id: id,
        action: action,
        at: at,
        memberName: _text(r['member_name']),
        reason: _text(r['reason']),
        rawDiff: '${r['diff']}',
      );
    }
  }

  /// [v] when it is a string; a number or flag as text; anything else (object, list, null) is not text.
  static String? _text(Object? v) {
    if (v is String) {
      return v;
    }
    if (v is num || v is bool) {
      return '$v';
    }
    return null;
  }

  /// The diff as indented JSON; null when the row has no diff.
  static String? _raw(Object? original, Map<String, Object?> diff) {
    if (diff.isNotEmpty) {
      try {
        return const JsonEncoder.withIndent('  ').convert(diff);
      } on Object {
        return '$diff';
      }
    }
    if (original is String && original.isNotEmpty && original != '{}' && original != 'null') {
      return original; // Text that is not a JSON object: show it as it is.
    }
    if (original is List && original.isNotEmpty) {
      return '$original';
    }
    return null;
  }

  static List<String> _strings(Object? v) =>
      v is List ? v.map((Object? e) => '$e').toList() : const <String>[];

  static Map<String, Object?> _object(Object? v) {
    if (v is Map) {
      return v.map((Object? k, Object? e) => MapEntry<String, Object?>('$k', e));
    }
    if (v is String && v.isNotEmpty) {
      try {
        final Object? d = jsonDecode(v);
        if (d is Map) {
          return d.map((Object? k, Object? e) => MapEntry<String, Object?>('$k', e));
        }
      } on FormatException {
        return const <String, Object?>{};
      }
    }
    return const <String, Object?>{};
  }

  /// The subject's name: a plain `name`, the new name of a rename (`{old, new}`), or a payment
  /// method's code.
  static String? _name(Map<String, Object?> diff) {
    final Object? n = diff['name'];
    if (n is String) {
      return n;
    }
    if (n is Map) {
      return _text(n['new']);
    }
    return _text(diff['code']);
  }
}
