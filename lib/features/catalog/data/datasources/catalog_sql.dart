/// The SQL of the catalog's local reads (specs/003 T055). Every read names its columns.
abstract class CatalogSql {
  /// Every department that is not deleted: the working ones first, then the turned-off ones (they
  /// stay listed so they can be turned back on), each by name.
  static const String departments = '''
SELECT id, name, name_i18n, color_index, preset_key, is_active, follow_up
FROM departments
WHERE deleted_at IS NULL
ORDER BY is_active DESC, name
''';

  /// Services with their department and the clinic currency. Filters are appended by [services].
  static const String servicesBase = '''
SELECT s.id AS id, s.department_id AS department_id, s.service_type AS service_type,
  s.name AS name, s.name_i18n AS name_i18n, s.code AS code, s.duration_min AS duration_min,
  s.slots AS slots,
  s.default_price_minor AS default_price_minor, s.preset_key AS preset_key,
  s.is_active AS is_active, s.cost_kind AS cost_kind, s.cost_value AS cost_value,
  s.shown_online AS shown_online,
  d.name AS department_name, d.color_index AS department_color,
  COALESCE((SELECT currency FROM organizations LIMIT 1), 'EGP') AS currency
FROM catalog_items s
LEFT JOIN departments d ON d.id = s.department_id
WHERE s.kind = 'service' AND s.deleted_at IS NULL
''';

  /// The SQL and parameters for the filtered service list.
  static ({String sql, List<Object?> args}) services({
    String query = '',
    String? departmentId,
    bool onlyNeedingPrice = false,
    bool includeInactive = false,
  }) {
    final StringBuffer sql = StringBuffer(servicesBase);
    final List<Object?> args = <Object?>[];
    if (!includeInactive) {
      sql.write(' AND s.is_active = 1');
    }
    if (departmentId != null) {
      sql.write(' AND s.department_id = ?');
      args.add(departmentId);
    }
    if (onlyNeedingPrice) {
      sql.write(' AND s.default_price_minor IS NULL');
    }
    if (query.isNotEmpty) {
      // Typed % and _ are letters to look for, not wildcards.
      sql.write(" AND s.search_text LIKE '%' || ? || '%' ESCAPE '\\'");
      args.add(escapeLike(query));
    }
    sql.write(' ORDER BY s.name');
    return (sql: sql.toString(), args: args);
  }

  /// Escapes backslash, `%` and `_` for a `LIKE ... ESCAPE` with a backslash.
  static String escapeLike(String text) =>
      text.replaceAllMapped(RegExp(r'[\\%_]'), (Match m) => '\\${m[0]}');

  /// Working services that still need a price (not those of a turned-off specialty).
  static const String needingPriceCount = '''
SELECT COUNT(*) AS n FROM catalog_items s
LEFT JOIN departments d ON d.id = s.department_id
WHERE s.kind = 'service' AND s.deleted_at IS NULL AND s.is_active = 1
  AND s.default_price_minor IS NULL
  AND (d.id IS NULL OR (d.is_active = 1 AND d.deleted_at IS NULL))
''';
}
