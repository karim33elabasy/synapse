import 'package:synapse/core/db/cols/branches_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/cols/organizations_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// The SQL of the Messages tab, built from [Tables] and the column constants, with bound parameters.
abstract final class TemplatesSql {
  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;

  /// Every message that is not deleted, with how many flows (not archived) send it in their live or draft version.
  static const String all =
      'SELECT t.*, ('
      'SELECT COUNT(DISTINCT f.$_id) FROM ${Tables.flows} f '
      'JOIN ${Tables.flowSteps} s ON s.${FlowStepsCols.versionId} IN '
      '(f.${FlowsCols.currentVersionId}, f.${FlowsCols.draftVersionId}) '
      "WHERE f.$_del IS NULL AND s.$_del IS NULL AND f.${FlowsCols.state} <> 'archived' "
      'AND (s.${FlowStepsCols.templateId} = t.$_id OR s.${FlowStepsCols.sessionTemplateId} = t.$_id)'
      ') AS used_by '
      'FROM ${Tables.messageTemplates} t WHERE t.$_del IS NULL '
      'ORDER BY t.${MessageTemplatesCols.key}, t.${MessageTemplatesCols.version} DESC';

  static const String byId =
      'SELECT * FROM ${Tables.messageTemplates} WHERE $_id = ? AND $_del IS NULL';

  /// The highest version of a key (any state, deleted ones too: a number is never used twice).
  static const String maxVersion =
      'SELECT MAX(${MessageTemplatesCols.version}) AS v FROM ${Tables.messageTemplates} '
      'WHERE ${MessageTemplatesCols.key} = ?';

  /// A newer version of the same key not yet decided by Meta (edited, or waiting for review).
  static const String pendingVersion =
      'SELECT $_id FROM ${Tables.messageTemplates} '
      'WHERE ${MessageTemplatesCols.key} = ? AND ${MessageTemplatesCols.version} > ? AND $_del IS NULL '
      "AND ${MessageTemplatesCols.status} IN ('draft', 'submitted', 'rejected') LIMIT 1";

  /// The clinic's settings (its country) and name.
  static const String organization =
      'SELECT ${OrganizationsCols.name} AS name, ${OrganizationsCols.settings} AS settings '
      'FROM ${Tables.organizations} LIMIT 1';

  /// Meta's prices of a country, latest first.
  static const String prices =
      'SELECT ${PriceTableCols.category} AS category, ${PriceTableCols.usdMicro} AS usd_micro, '
      '${PriceTableCols.validFrom} AS valid_from FROM ${Tables.priceTable} '
      'WHERE ${PriceTableCols.country} = ? ORDER BY ${PriceTableCols.validFrom} DESC';

  /// The clinic's WhatsApp connection state.
  static const String connection =
      'SELECT ${ChannelConnectionsCols.status} AS status FROM ${Tables.channelConnections} '
      "WHERE ${ChannelConnectionsCols.channel} = 'whatsapp' AND $_del IS NULL LIMIT 1";

  /// A person's name and branch.
  static const String contact =
      'SELECT ${ContactsCols.fullName} AS full_name, ${ContactsCols.firstBranchId} AS branch_id, '
      '${ContactsCols.gender} AS gender '
      'FROM ${Tables.contacts} WHERE $_id = ?';

  /// A branch (the person's first, else any active one) with its name and phone.
  static const String branch =
      'SELECT ${BranchesCols.name} AS name, ${BranchesCols.phone} AS phone FROM ${Tables.branches} '
      'WHERE $_del IS NULL ORDER BY ($_id = ?) DESC, (${BranchesCols.phone} IS NULL), ${BranchesCols.name} LIMIT 1';
}
