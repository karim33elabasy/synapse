import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/events_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/cols/members_cols.dart';
import 'package:synapse/core/db/cols/roles_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// The SQL of Automation › Flows, the flow editor, the flow screen and the profile's flows, built from [Tables] and
/// the column constants, with bound parameters.
abstract final class FlowsSql {
  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;
  static const String _live = "('active', 'waiting')";
  static const String _skippedEntry = "('care_first', 'lower_priority')";

  /// A run that really entered (not a test, not an entry skipped for care first or a lower priority).
  static const String _real =
      'r.${FlowRunsCols.isTest} = 0 AND COALESCE(r.${FlowRunsCols.endReason}, \'\') NOT IN $_skippedEntry';

  /// Every flow (archived ones too) with its versions and the list's numbers of the last 30 days (`?` = the day 30
  /// days ago, `YYYY-MM-DD`, then the same as a timestamp).
  static const String flows =
      'SELECT f.*, '
      '(SELECT v.${FlowVersionsCols.versionNo} FROM ${Tables.flowVersions} v '
      'WHERE v.$_id = f.${FlowsCols.currentVersionId}) AS current_no, '
      '(SELECT v.${FlowVersionsCols.versionNo} FROM ${Tables.flowVersions} v '
      'WHERE v.$_id = f.${FlowsCols.draftVersionId}) AS draft_no, '
      '(SELECT COUNT(*) FROM ${Tables.flowRuns} r WHERE r.${FlowRunsCols.flowId} = f.$_id '
      'AND r.${FlowRunsCols.status} IN $_live AND r.${FlowRunsCols.isTest} = 0) AS inside_now, '
      '(SELECT COUNT(*) FROM ${Tables.flowRuns} r WHERE r.${FlowRunsCols.flowId} = f.$_id AND $_real '
      'AND r.${FlowRunsCols.enteredAt} >= ?) AS entered_30, '
      '(SELECT COALESCE(SUM(st.${FlowStepStatsCols.booked}), 0) FROM ${Tables.flowStepStats} st '
      'WHERE st.${FlowStepStatsCols.flowId} = f.$_id AND st.${FlowStepStatsCols.day} >= ?) AS booked_30, '
      '(SELECT COALESCE(SUM(st.${FlowStepStatsCols.costUsdMicro}), 0) FROM ${Tables.flowStepStats} st '
      'WHERE st.${FlowStepStatsCols.flowId} = f.$_id AND st.${FlowStepStatsCols.day} >= ?) AS cost_30, '
      '(SELECT COUNT(*) FROM ${Tables.flowSteps} s JOIN ${Tables.messageTemplates} t '
      'ON t.$_id IN (s.${FlowStepsCols.templateId}, s.${FlowStepsCols.sessionTemplateId}) '
      'WHERE s.${FlowStepsCols.versionId} = f.${FlowsCols.currentVersionId} AND s.$_del IS NULL '
      "AND t.${MessageTemplatesCols.status} IN ('rejected', 'paused', 'disabled')) AS template_problems "
      'FROM ${Tables.flows} f WHERE f.$_del IS NULL';

  static const String flowById = 'SELECT * FROM ${Tables.flows} WHERE $_id = ? AND $_del IS NULL';

  /// Flows that need attention (the rail's badge): an activation refused, or a message of an active flow refused.
  static const String problemCount =
      'SELECT COUNT(*) AS n FROM ${Tables.flows} f WHERE f.$_del IS NULL '
      "AND f.${FlowsCols.state} <> 'archived' AND (f.${FlowsCols.activationProblem} IS NOT NULL OR "
      "(f.${FlowsCols.state} = 'active' AND EXISTS (SELECT 1 FROM ${Tables.flowSteps} s "
      'JOIN ${Tables.messageTemplates} t ON t.$_id IN (s.${FlowStepsCols.templateId}, '
      's.${FlowStepsCols.sessionTemplateId}) WHERE s.${FlowStepsCols.versionId} = f.${FlowsCols.currentVersionId} '
      "AND s.$_del IS NULL AND t.${MessageTemplatesCols.status} IN ('rejected', 'paused', 'disabled'))))";

  /// A flow's versions with the people inside each and whether any run (a test too) used it.
  static const String versions =
      'SELECT v.$_id, v.${FlowVersionsCols.versionNo} AS no, v.${FlowVersionsCols.publishedAt} AS published_at, '
      '(SELECT COUNT(*) FROM ${Tables.flowRuns} r WHERE r.${FlowRunsCols.versionId} = v.$_id '
      'AND r.${FlowRunsCols.status} IN $_live AND r.${FlowRunsCols.isTest} = 0) AS inside, '
      '(SELECT COUNT(*) FROM ${Tables.flowRuns} r WHERE r.${FlowRunsCols.versionId} = v.$_id) AS runs '
      'FROM ${Tables.flowVersions} v WHERE v.${FlowVersionsCols.flowId} = ? AND v.$_del IS NULL '
      'ORDER BY v.${FlowVersionsCols.versionNo} DESC';

  static const String version =
      'SELECT * FROM ${Tables.flowVersions} WHERE $_id = ? AND $_del IS NULL';

  static const String maxVersion =
      'SELECT MAX(${FlowVersionsCols.versionNo}) AS n FROM ${Tables.flowVersions} '
      'WHERE ${FlowVersionsCols.flowId} = ?';

  static const String steps =
      'SELECT * FROM ${Tables.flowSteps} WHERE ${FlowStepsCols.versionId} = ? AND $_del IS NULL '
      'ORDER BY ${FlowStepsCols.sort}';

  /// Runs of a version (any): a version a run used can no longer change.
  static const String versionUsed =
      'SELECT 1 FROM ${Tables.flowRuns} WHERE ${FlowRunsCols.versionId} = ? LIMIT 1';

  /// Live people of a flow (for the emergency stop's question and archiving).
  static const String insideNow =
      'SELECT COUNT(*) AS n FROM ${Tables.flowRuns} r WHERE r.${FlowRunsCols.flowId} = ? '
      'AND r.${FlowRunsCols.status} IN $_live AND r.${FlowRunsCols.isTest} = 0';

  /// The messages and conversation messages a step can send (not deleted or archived).
  static const String templates =
      'SELECT * FROM ${Tables.messageTemplates} WHERE $_del IS NULL '
      "AND ${MessageTemplatesCols.status} <> 'archived' "
      'ORDER BY ${MessageTemplatesCols.key}, ${MessageTemplatesCols.version} DESC';

  static const String tags =
      'SELECT $_id AS id, ${TagsCols.nameEn} AS name_en, ${TagsCols.nameAr} AS name_ar FROM ${Tables.tags} '
      'WHERE $_del IS NULL AND ${TagsCols.archivedAt} IS NULL ORDER BY ${TagsCols.nameEn}';

  static const String roles =
      'SELECT $_id AS id, ${RolesCols.name} AS name FROM ${Tables.roles} WHERE ${RolesCols.deletedAt} IS NULL '
      'ORDER BY ${RolesCols.name}';

  /// Other flows (for "Go to flow").
  static const String otherFlows =
      'SELECT f.$_id AS id, f.${FlowsCols.key} AS key, f.${FlowsCols.nameEn} AS name_en, '
      'f.${FlowsCols.nameAr} AS name_ar, f.${FlowsCols.state} AS state '
      'FROM ${Tables.flows} f WHERE f.$_del IS NULL AND f.$_id <> ? '
      "AND f.${FlowsCols.state} <> 'archived' ORDER BY f.${FlowsCols.nameEn}";

  /// The events of the rules (any state) with an "enter this flow" action, as the server's `check_flow` reads them.
  static const String startEvents =
      'SELECT DISTINCT r.${RulesCols.eventKey} AS e FROM ${Tables.rules} r, '
      "json_each(CASE WHEN json_valid(r.${RulesCols.actions}) THEN r.${RulesCols.actions} ELSE '[]' END) a "
      "WHERE r.$_del IS NULL AND json_extract(a.value, '\$.type') = 'enter_flow' "
      "AND json_extract(a.value, '\$.flow_id') = ?";

  /// For every other flow (archived ones too, as `check_flow`), the flows its current version goes to.
  static const String gotoTargets =
      'SELECT f.$_id AS id, (SELECT GROUP_CONCAT(s.${FlowStepsCols.targetFlowId}) FROM ${Tables.flowSteps} s '
      'WHERE s.${FlowStepsCols.versionId} = f.${FlowsCols.currentVersionId} AND s.$_del IS NULL '
      "AND s.${FlowStepsCols.kind} = 'goto_flow') AS targets FROM ${Tables.flows} f WHERE f.$_id <> ?";

  /// Archived templates (the coach still reads them: a step may name one).
  static const String archivedTemplates =
      'SELECT * FROM ${Tables.messageTemplates} WHERE $_del IS NULL '
      "AND ${MessageTemplatesCols.status} = 'archived'";

  /// Meta's prices of a country (the coach's estimate).
  static const String countryPrices =
      'SELECT ${PriceTableCols.country} AS country, ${PriceTableCols.category} AS category, '
      '${PriceTableCols.usdMicro} AS usd_micro, ${PriceTableCols.validFrom} AS valid_from '
      'FROM ${Tables.priceTable} WHERE ${PriceTableCols.country} = ?';

  /// The clinic's limits and test numbers, and the connection's free window.
  static const String settings =
      'SELECT ${MessagingSettingsCols.weeklyCap} AS weekly_cap, ${MessagingSettingsCols.testNumbers} AS test_numbers '
      'FROM ${Tables.messagingSettings} WHERE $_del IS NULL LIMIT 1';

  /// The clinic's connections as `check_flow` reads them: some WhatsApp connection connected, the longest free
  /// window of any connection (72 hours when none says), and the month's free conversation messages used.
  static const String connection =
      "SELECT MAX(CASE WHEN ${ChannelConnectionsCols.channel} = 'whatsapp' "
      "AND ${ChannelConnectionsCols.status} = 'connected' THEN 1 ELSE 0 END) AS connected, "
      'MAX(${ChannelConnectionsCols.freeWindowHours}) AS free_hours, '
      'MAX(${ChannelConnectionsCols.freeServiceUsed}) AS free_used '
      'FROM ${Tables.channelConnections} WHERE $_del IS NULL';

  /// Runs with their flow's names, the person and the step they are on.
  static const String _runs =
      'SELECT r.*, f.${FlowsCols.nameEn} AS flow_name_en, f.${FlowsCols.nameAr} AS flow_name_ar, '
      'f.${FlowsCols.key} AS flow_key, c.${ContactsCols.fullName} AS contact_name, '
      's.${FlowStepsCols.kind} AS step_kind FROM ${Tables.flowRuns} r '
      'JOIN ${Tables.flows} f ON f.$_id = r.${FlowRunsCols.flowId} '
      'LEFT JOIN ${Tables.contacts} c ON c.$_id = r.${FlowRunsCols.contactId} '
      'LEFT JOIN ${Tables.flowSteps} s ON s.$_id = r.${FlowRunsCols.currentStepId} ';

  /// A person's runs (not tests), live first, newest first.
  static const String personRuns =
      '$_runs WHERE r.${FlowRunsCols.contactId} = ? AND r.${FlowRunsCols.isTest} = 0 '
      'ORDER BY (r.${FlowRunsCols.status} IN $_live) DESC, r.${FlowRunsCols.enteredAt} DESC LIMIT 60';

  static const String liveFlowsCount =
      'SELECT ${ContactsCols.liveFlows} AS n FROM ${Tables.contacts} WHERE $_id = ?';

  static const String run = '$_runs WHERE r.$_id = ?';

  /// The people inside a flow now, oldest entry first (`?` flow, limit, offset).
  static const String inside =
      '$_runs WHERE r.${FlowRunsCols.flowId} = ? AND r.${FlowRunsCols.status} IN $_live '
      'AND r.${FlowRunsCols.isTest} = 0 ORDER BY r.${FlowRunsCols.enteredAt} LIMIT ? OFFSET ?';

  /// The messages a run sent, in order.
  static const String runMessages =
      'SELECT m.${MessagesCols.body} AS body, m.${MessagesCols.state} AS state, m.${MessagesCols.occurredAt} AS at '
      'FROM ${Tables.messages} m WHERE m.${MessagesCols.runId} = ? AND m.$_del IS NULL '
      'ORDER BY m.${MessagesCols.occurredAt}';

  /// The flow screen's figures over a period (`?` flow, start timestamp; flow, start day ×3).
  static const String figures =
      'SELECT '
      '(SELECT COUNT(*) FROM ${Tables.flowRuns} r WHERE r.${FlowRunsCols.flowId} = ?1 AND $_real '
      'AND r.${FlowRunsCols.enteredAt} >= ?2) AS entered, '
      '(SELECT COUNT(*) FROM ${Tables.flowRuns} r WHERE r.${FlowRunsCols.flowId} = ?1 AND $_real '
      "AND r.${FlowRunsCols.enteredAt} >= ?2 AND r.${FlowRunsCols.status} = 'goal') AS goal, "
      'COALESCE(SUM(st.${FlowStepStatsCols.booked}), 0) AS booked, '
      'COALESCE(SUM(st.${FlowStepStatsCols.paidMinor}), 0) AS paid, '
      'COALESCE(SUM(st.${FlowStepStatsCols.costUsdMicro}), 0) AS cost, '
      'COALESCE(SUM(st.${FlowStepStatsCols.freeCount}), 0) AS free '
      'FROM ${Tables.flowStepStats} st WHERE st.${FlowStepStatsCols.flowId} = ?1 '
      'AND st.${FlowStepStatsCols.day} >= ?3';

  /// Per step key over a period (`?` flow, start day).
  static const String stepStats =
      'SELECT s.${FlowStepsCols.stepKey} AS step_key, MAX(s.${FlowStepsCols.kind}) AS kind, '
      'SUM(st.${FlowStepStatsCols.entered}) AS entered, SUM(st.${FlowStepStatsCols.sent}) AS sent, '
      'SUM(st.${FlowStepStatsCols.delivered}) AS delivered, SUM(st.${FlowStepStatsCols.read}) AS read, '
      'SUM(st.${FlowStepStatsCols.replied}) AS replied, SUM(st.${FlowStepStatsCols.failed}) AS failed, '
      'SUM(st.${FlowStepStatsCols.expired}) AS expired, '
      "GROUP_CONCAT(st.${FlowStepStatsCols.skipped}, '|') AS skipped "
      'FROM ${Tables.flowStepStats} st JOIN ${Tables.flowSteps} s ON s.$_id = st.${FlowStepStatsCols.stepId} '
      'WHERE st.${FlowStepStatsCols.flowId} = ? AND st.${FlowStepStatsCols.day} >= ? '
      'GROUP BY s.${FlowStepsCols.stepKey}';

  /// A/B sides over a period (`?` flow, start day).
  static const String sides =
      'SELECT st.${FlowStepStatsCols.splitSide} AS side, SUM(st.${FlowStepStatsCols.entered}) AS entered, '
      'SUM(st.${FlowStepStatsCols.replied}) AS replied, SUM(st.${FlowStepStatsCols.booked}) AS booked '
      'FROM ${Tables.flowStepStats} st WHERE st.${FlowStepStatsCols.flowId} = ? AND st.${FlowStepStatsCols.day} >= ? '
      "AND st.${FlowStepStatsCols.splitSide} IN ('a', 'b') GROUP BY st.${FlowStepStatsCols.splitSide} "
      'ORDER BY st.${FlowStepStatsCols.splitSide}';

  /// The clinic's currency and country, and the utility price of that country (latest valid first).
  static const String organization =
      'SELECT currency, settings FROM ${Tables.organizations} LIMIT 1';

  static const String utilityPrice =
      'SELECT ${PriceTableCols.usdMicro} AS usd_micro FROM ${Tables.priceTable} '
      "WHERE ${PriceTableCols.country} = ? AND ${PriceTableCols.category} = 'utility' "
      'AND ${PriceTableCols.validFrom} <= ? ORDER BY ${PriceTableCols.validFrom} DESC LIMIT 1';

  /// People by name or phone, for "Test on my number" (whose details the test uses).
  static const String people =
      'SELECT $_id AS id, ${ContactsCols.fullName} AS name, ${ContactsCols.phoneE164} AS phone '
      'FROM ${Tables.contacts} WHERE $_del IS NULL '
      "AND ${ContactsCols.lifecycle} NOT IN ('merged', 'archived') "
      "AND (${ContactsCols.fullName} LIKE '%' || ?1 || '%' OR ${ContactsCols.phoneE164} LIKE '%' || ?1 || '%') "
      'ORDER BY ${ContactsCols.fullName} LIMIT 8';

  /// Active flows a person can be entered into by hand.
  static const String activeFlows =
      'SELECT $_id AS id, ${FlowsCols.key} AS key, ${FlowsCols.nameEn} AS name_en, ${FlowsCols.nameAr} AS name_ar '
      "FROM ${Tables.flows} WHERE $_del IS NULL AND ${FlowsCols.state} = 'active' ORDER BY ${FlowsCols.nameEn}";

  /// The bell notes of rules and flow steps (`events` "engine_notify") for a member or their role since a moment
  /// (`?1` member, `?2` timestamp), newest first.
  static const String notes =
      'SELECT e.$_id AS id, e.${EventsCols.contactId} AS contact_id, e.${EventsCols.occurredAt} AS at, '
      'e.${EventsCols.data} AS data FROM ${Tables.events} e '
      "WHERE e.${EventsCols.eventTypeKey} = 'engine_notify' AND e.${EventsCols.occurredAt} >= ?2 "
      "AND (json_extract(e.${EventsCols.data}, '\$.member_id') = ?1 "
      "OR json_extract(e.${EventsCols.data}, '\$.role_id') = "
      '(SELECT m.${MembersCols.roleId} FROM ${Tables.members} m WHERE m.$_id = ?1)) '
      'ORDER BY e.${EventsCols.occurredAt} DESC LIMIT 20';
}
