import 'dart:convert';

import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';

/// Roles and how many active members hold each, read from this PC's database.
class LocalRolesDatasource {
  const LocalRolesDatasource({required this.db});

  final AppDatabase db;

  static final String _sql =
      'SELECT r.id, r.key, r.name, r.is_system, r.permissions, r.limits, r.copied_from, '
      '(SELECT c.name FROM ${Tables.roles} c WHERE c.id = r.copied_from) AS copied_from_name, '
      '(SELECT COUNT(*) FROM ${Tables.members} m WHERE m.role_id = r.id AND m.is_active = 1 '
      'AND ${SystemMember.staffOnlySql('m')}) AS member_count, '
      '(SELECT COUNT(*) FROM ${Tables.members} m WHERE m.role_id = r.id AND m.is_active = 1 '
      "AND COALESCE(m.permission_overrides, '{}') NOT IN ('', '{}') "
      'AND ${SystemMember.staffOnlySql('m')}) AS exception_count '
      'FROM ${Tables.roles} r WHERE r.deleted_at IS NULL AND ${SystemMember.rolesSql('r')} '
      'ORDER BY r.is_system DESC, r.name COLLATE NOCASE';

  Stream<List<Role>> watchRoles() =>
      db.watch(_sql).map((List<DbRow> rows) => rows.map(_role).toList());

  /// The clinic's active branches, for the role's branch list.
  Future<List<BranchEntity>> branches() async {
    final List<DbRow> rows = await db.getAll(
      'SELECT id, name, code FROM ${Tables.branches} WHERE is_active = 1 ORDER BY name COLLATE NOCASE',
    );
    return rows
        .map(
          (DbRow r) => BranchEntity(
            id: r['id']! as String,
            name: (r['name'] ?? '') as String,
            code: (r['code'] ?? '') as String,
          ),
        )
        .toList();
  }

  static Role _role(DbRow r) => Role(
    id: r['id']! as String,
    key: r['key'] as String?,
    name: (r['name'] ?? '') as String,
    isSystem: ((r['is_system'] as num?) ?? 0) != 0,
    permissions: _permissions(r['permissions']),
    limits: RoleLimits.fromJson(_object(r['limits'])),
    copiedFrom: r['copied_from'] as String?,
    copiedFromName: r['copied_from_name'] as String?,
    memberCount: ((r['member_count'] as num?) ?? 0).toInt(),
    exceptionCount: ((r['exception_count'] as num?) ?? 0).toInt(),
  );

  static Object? _decode(Object? raw) {
    if (raw is String && raw.isNotEmpty) {
      try {
        return jsonDecode(raw);
      } on FormatException {
        return null;
      }
    }
    return raw;
  }

  static Map<String, dynamic>? _object(Object? raw) {
    final Object? v = _decode(raw);
    return v is Map ? Map<String, dynamic>.from(v) : null;
  }

  /// `roles.permissions` is an object `{key: true}`; an older array form is read too.
  static Set<String> _permissions(Object? raw) {
    final Object? v = _decode(raw);
    if (v is Map) {
      return <String>{
        for (final MapEntry<dynamic, dynamic> e in v.entries)
          if (e.value == true) e.key as String,
      };
    }
    if (v is List) {
      return v.whereType<String>().toSet();
    }
    return <String>{};
  }
}
