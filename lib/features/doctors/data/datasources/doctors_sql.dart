import 'package:synapse/features/catalog/data/datasources/catalog_sql.dart';

/// SQL of the doctors screens (specs/003 data-model). Soft-deleted rows are never read.
abstract class DoctorsSql {
  static const String _select = '''
SELECT d.id, d.name, d.title, d.department_id, d.phone_e164, d.notes, d.branch_ids,
  d.offers_all_of_specialty, d.is_active, d.search_text, d.follow_up, d.gender, d.spoken_name,
  d.shown_online,
  dep.name AS department_name, dep.color_index AS department_color
FROM doctors d
LEFT JOIN departments dep ON dep.id = d.department_id
WHERE d.deleted_at IS NULL
''';

  static ({String sql, List<Object?> args}) list({
    required String query,
    required bool includeInactive,
  }) {
    final StringBuffer sql = StringBuffer(_select);
    final List<Object?> args = <Object?>[];
    if (!includeInactive) {
      sql.write(' AND d.is_active = 1');
    }
    if (query.isNotEmpty) {
      sql.write(" AND d.search_text LIKE '%' || ? || '%' ESCAPE '\\'");
      args.add(CatalogSql.escapeLike(query));
    }
    sql.write(' ORDER BY d.name');
    return (sql: sql.toString(), args: args);
  }

  static ({String sql, List<Object?> args}) one(String id) =>
      (sql: '$_select AND d.id = ?', args: <Object?>[id]);

  static const String serviceRules =
      'SELECT doctor_id, item_id, rule FROM doctor_services WHERE doctor_id = ? AND deleted_at IS NULL';
}
