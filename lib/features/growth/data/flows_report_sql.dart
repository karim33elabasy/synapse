import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// The local queries of the flows and messages page (specs/019 T029, research R14, R15, FR-025 to FR-027), the
/// facts `domain/rules/flows_report_rules.dart` counts (the same definitions as the server's `_growth_flows`,
/// `_growth_messages` and `_growth_brought_back_people`). Arguments: `?1`, `?2` the period's instants; `?3`, `?4`
/// its clinic dates; `?5` the flow window in days; `?6` the branch (brought back only).
abstract final class FlowsReportSql {
  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;

  static String _jd(String col) => 'julianday($col)';

  /// The clinic's flows (not deleted).
  static const String flows =
      'SELECT $_id AS id, ${FlowsCols.key} AS key, ${FlowsCols.nameEn} AS name_en, ${FlowsCols.nameAr} AS name_ar, '
      "COALESCE(${FlowsCols.reportGroup}, 'care') AS report_group, ${FlowsCols.state} AS state "
      'FROM ${Tables.flows} WHERE $_del IS NULL';

  /// The message steps with their template's name.
  static const String steps =
      'SELECT s.$_id AS id, s.${FlowStepsCols.stepKey} AS step_key, '
      'COALESCE(t.${MessageTemplatesCols.nameEn}, t.${MessageTemplatesCols.key}) AS template '
      'FROM ${Tables.flowSteps} s LEFT JOIN ${Tables.messageTemplates} t ON t.$_id = s.${FlowStepsCols.templateId}';

  /// Step statistics of the period's days, per step and month.
  static const String stats =
      'SELECT ${FlowStepStatsCols.flowId} AS flow_id, ${FlowStepStatsCols.stepId} AS step_id, '
      'substr(${FlowStepStatsCols.day}, 1, 7) AS month, '
      'SUM(COALESCE(${FlowStepStatsCols.sent}, 0)) AS sent, SUM(COALESCE(${FlowStepStatsCols.delivered}, 0)) AS delivered, '
      'SUM(COALESCE(${FlowStepStatsCols.read}, 0)) AS rd, SUM(COALESCE(${FlowStepStatsCols.replied}, 0)) AS replied, '
      'SUM(COALESCE(${FlowStepStatsCols.booked}, 0)) AS booked, SUM(COALESCE(${FlowStepStatsCols.stopped}, 0)) AS stopped, '
      'SUM(COALESCE(${FlowStepStatsCols.paidMinor}, 0)) AS paid, '
      'SUM(COALESCE(${FlowStepStatsCols.costUsdMicro}, 0)) AS usd FROM ${Tables.flowStepStats} '
      'WHERE substr(${FlowStepStatsCols.day}, 1, 10) >= ?3 AND substr(${FlowStepStatsCols.day}, 1, 10) <= ?4 '
      'GROUP BY 1, 2, 3';

  /// The runs that entered in the period with whether their person booked / came within the window after entering.
  static String get runs =>
      'SELECT fr.${FlowRunsCols.flowId} AS flow_id, c.${ContactsCols.phoneE164} AS phone, '
      'COALESCE(fr.${FlowRunsCols.isTest}, 0) AS is_test, '
      'EXISTS (SELECT 1 FROM ${Tables.appointments} a WHERE a.contact_id = fr.${FlowRunsCols.contactId} '
      'AND a.$_del IS NULL AND ${ApptStates.isBookingA} '
      'AND ${_jd('a.${CommonCols.createdAt}')} >= ${_jd('fr.${FlowRunsCols.enteredAt}')} '
      'AND ${_jd('a.${CommonCols.createdAt}')} < ${_jd('fr.${FlowRunsCols.enteredAt}')} + ?5) AS booked, '
      'EXISTS (SELECT 1 FROM ${Tables.queueTickets} q WHERE q.contact_id = fr.${FlowRunsCols.contactId} '
      'AND q.$_del IS NULL AND ${_jd('q.arrived_at')} >= ${_jd('fr.${FlowRunsCols.enteredAt}')} '
      'AND ${_jd('q.arrived_at')} < ${_jd('fr.${FlowRunsCols.enteredAt}')} + ?5) AS arrived '
      'FROM ${Tables.flowRuns} fr JOIN ${Tables.contacts} c ON c.$_id = fr.${FlowRunsCols.contactId} '
      'WHERE ${_jd('fr.${FlowRunsCols.enteredAt}')} >= ${_jd('?1')} AND ${_jd('fr.${FlowRunsCols.enteredAt}')} < ${_jd('?2')}';

  /// FR-026: existing patients (a visit or an arrived ticket before the entry) who arrived in the period within the
  /// window after entering a reached, real bring-back / next-treatment run; one row per person.
  static String broughtBack({required bool branch}) =>
      'SELECT DISTINCT q.contact_id AS cid, c.${ContactsCols.phoneE164} AS phone FROM ${Tables.queueTickets} q '
      'JOIN ${Tables.contacts} c ON c.$_id = q.contact_id '
      'WHERE q.$_del IS NULL AND ${_jd('q.arrived_at')} >= ${_jd('?1')} AND ${_jd('q.arrived_at')} < ${_jd('?2')} '
      "${branch ? 'AND q.branch_id = ?6 ' : ''}"
      'AND EXISTS (SELECT 1 FROM ${Tables.flowRuns} fr WHERE fr.${FlowRunsCols.contactId} = q.contact_id '
      'AND COALESCE(fr.${FlowRunsCols.isTest}, 0) = 0 AND fr.${FlowRunsCols.reachedAt} IS NOT NULL '
      "AND fr.${FlowRunsCols.reportGroup} IN ('bring_back', 'next_treatment') "
      'AND ${_jd('q.arrived_at')} >= ${_jd('fr.${FlowRunsCols.enteredAt}')} '
      'AND ${_jd('q.arrived_at')} < ${_jd('fr.${FlowRunsCols.enteredAt}')} + ?5 '
      'AND (EXISTS (SELECT 1 FROM ${Tables.visits} v WHERE v.contact_id = fr.${FlowRunsCols.contactId} '
      'AND v.$_del IS NULL AND ${_jd('v.visited_at')} < ${_jd('fr.${FlowRunsCols.enteredAt}')}) '
      'OR EXISTS (SELECT 1 FROM ${Tables.queueTickets} x WHERE x.contact_id = fr.${FlowRunsCols.contactId} '
      'AND x.$_del IS NULL AND ${_jd('x.arrived_at')} < ${_jd('fr.${FlowRunsCols.enteredAt}')})))';

  /// Re-emits whenever a table the page reads changes.
  static const String changes =
      'SELECT (SELECT COUNT(*) FROM ${Tables.flowStepStats}) + (SELECT COUNT(*) FROM ${Tables.flowRuns}) '
      '+ (SELECT COUNT(*) FROM ${Tables.flows}) + (SELECT COUNT(*) FROM ${Tables.queueTickets}) '
      '+ (SELECT COUNT(*) FROM ${Tables.appointments}) + (SELECT COUNT(*) FROM ${Tables.payments}) AS n';
}
