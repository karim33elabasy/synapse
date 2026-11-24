import 'package:synapse/core/db/cols/catalog_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/members_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// The SQL of Automation › Rules and the rule editor, built from [Tables] and the column constants.
abstract final class RulesSql {
  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;

  /// Every table the list and the editor read: any change re-reads them.
  static const String trigger =
      'SELECT (SELECT 1 FROM ${Tables.rules} LIMIT 1), (SELECT 1 FROM ${Tables.flows} LIMIT 1), '
      '(SELECT 1 FROM ${Tables.tags} LIMIT 1), (SELECT 1 FROM ${Tables.roles} LIMIT 1), '
      '(SELECT 1 FROM ${Tables.members} LIMIT 1), (SELECT 1 FROM ${Tables.catalogItems} LIMIT 1), '
      '(SELECT 1 FROM ${Tables.messageTemplates} LIMIT 1)';

  /// The clinic's rules first (they run first), then by event and priority (highest first).
  static const String rules =
      'SELECT * FROM ${Tables.rules} WHERE $_del IS NULL ORDER BY '
      "CASE ${RulesCols.owner} WHEN 'clinic' THEN 0 WHEN 'synapse' THEN 1 ELSE 2 END, "
      '${RulesCols.eventKey}, ${RulesCols.priority} DESC, ${RulesCols.nameEn}';

  static const String ruleById = 'SELECT * FROM ${Tables.rules} WHERE $_id = ? AND $_del IS NULL';

  /// Flows that are not archived, with their state.
  static const String flows =
      'SELECT $_id AS id, ${FlowsCols.key} AS key, ${FlowsCols.nameEn} AS name_en, ${FlowsCols.nameAr} AS name_ar, '
      '${FlowsCols.state} AS state FROM ${Tables.flows} '
      "WHERE $_del IS NULL AND ${FlowsCols.state} <> 'archived' ORDER BY ${FlowsCols.nameEn}";

  /// Active members of the clinic (not the hidden Synapse team member).
  static const String members =
      'SELECT $_id AS id, ${MembersCols.displayName} AS name FROM ${Tables.members} '
      'WHERE ${MembersCols.isActive} = 1 AND COALESCE(${MembersCols.isSystem}, 0) = 0 '
      'ORDER BY ${MembersCols.displayName}';

  /// Services and diagnoses in use.
  static const String items =
      'SELECT $_id AS id, ${CatalogItemsCols.name} AS name, ${CatalogItemsCols.kind} AS kind '
      'FROM ${Tables.catalogItems} WHERE $_del IS NULL AND ${CatalogItemsCols.isActive} = 1 '
      "AND ${CatalogItemsCols.kind} IN ('service', 'diagnosis') ORDER BY ${CatalogItemsCols.name}";

  /// The quick-reply buttons of the clinic's messages (JSON per message).
  static const String buttons =
      'SELECT ${MessageTemplatesCols.nameEn} AS name_en, ${MessageTemplatesCols.key} AS key, '
      '${MessageTemplatesCols.buttons} AS buttons FROM ${Tables.messageTemplates} '
      "WHERE $_del IS NULL AND ${MessageTemplatesCols.status} <> 'archived'";
}
