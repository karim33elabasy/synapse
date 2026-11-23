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
    if (f.from != null) {
      where.write(' AND a.at >= ?');
      args.add(f.from!.toUtc().toIso8601String());
    }
    if (f.to != null) {
      where.write(' AND a.at < ?');
      args.add(f.to!.toUtc().toIso8601String());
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

  static AuditEntry parse(DbRow r) {
    final Map<String, Object?> diff = _object(r['diff']);
    return AuditEntry(
      id: r['id']! as String,
      action: (r['action'] ?? '') as String,
      at:
          DateTime.tryParse((r['at'] ?? '') as String)?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      memberName: r['member_name'] as String?,
      entity: r['entity'] as String?,
      entityId: r['entity_id'] as String?,
      reason: r['reason'] as String?,
      added: _strings(diff['added']),
      removed: _strings(diff['removed']),
      limitsBefore: _object(diff['limits_before']),
      limitsAfter: _object(diff['limits_after']),
      name: _name(diff),
      decision: (diff['decision'] ?? diff['status']) as String?,
    );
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
      return n['new'] as String?;
    }
    return diff['code'] as String?;
  }
}
