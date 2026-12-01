import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/catalog_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/visits_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// The local query of the report "Services and diagnoses with no next step" (specs/017 research R19, FR-037): one
/// statement over the synced visits, visit items, appointments, flow runs, rules and catalogue, so it works offline.
abstract final class NextStepsSql {
  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;

  /// Per service or diagnosis recorded since `?1` (a `YYYY-MM-DD` day; `visited_at` sorts as text from that day):
  /// times recorded, patients, patients with no next step (no booking after their latest visit with it: a later
  /// day, or made after that visit, not cancelled or missed; and no live run), and whether a switched-on rule names
  /// it. Highest "no next step" first.
  static const String report =
      'WITH rec AS ('
      'SELECT vi.${VisitItemsCols.itemId} AS item_id, vi.${VisitItemsCols.kind} AS kind, '
      'v.${VisitsCols.contactId} AS contact_id, COUNT(*) AS n, MAX(v.${VisitsCols.visitedAt}) AS last_at '
      'FROM ${Tables.visitItems} vi JOIN ${Tables.visits} v ON v.$_id = vi.${VisitItemsCols.visitId} '
      'WHERE vi.$_del IS NULL AND v.$_del IS NULL AND v.${VisitsCols.visitedAt} >= ?1 '
      "AND vi.${VisitItemsCols.kind} IN ('service', 'diagnosis') "
      'GROUP BY vi.${VisitItemsCols.itemId}, vi.${VisitItemsCols.kind}, v.${VisitsCols.contactId}), '
      'per AS ('
      'SELECT r.item_id AS item_id, r.kind AS kind, SUM(r.n) AS recorded, COUNT(*) AS patients, '
      'SUM(CASE WHEN EXISTS (SELECT 1 FROM ${Tables.appointments} a '
      'WHERE a.${AppointmentsCols.contactId} = r.contact_id AND a.$_del IS NULL '
      'AND a.${AppointmentsCols.status} NOT IN (${ApptStates.notLive}) '
      'AND (a.${AppointmentsCols.date} > substr(r.last_at, 1, 10) '
      'OR julianday(a.${CommonCols.createdAt}) > julianday(r.last_at))) '
      'OR EXISTS (SELECT 1 FROM ${Tables.flowRuns} fr WHERE fr.${FlowRunsCols.contactId} = r.contact_id '
      "AND fr.${FlowRunsCols.status} IN ('active', 'waiting') AND COALESCE(fr.${FlowRunsCols.isTest}, 0) = 0) "
      'THEN 0 ELSE 1 END) AS no_next '
      'FROM rec r GROUP BY r.item_id, r.kind) '
      'SELECT p.item_id AS item_id, p.kind AS kind, p.recorded AS recorded, p.patients AS patients, '
      'p.no_next AS no_next, ci.${CatalogItemsCols.name} AS name, ci.${CatalogItemsCols.nameI18n} AS name_i18n, '
      'd.${DepartmentsCols.name} AS dept, d.${DepartmentsCols.nameI18n} AS dept_i18n, '
      'EXISTS (SELECT 1 FROM ${Tables.rules} ru WHERE ru.$_del IS NULL '
      "AND ru.${RulesCols.state} = 'active' AND ru.${RulesCols.eventItemId} = p.item_id "
      "AND ru.${RulesCols.eventKey} = CASE p.kind WHEN 'diagnosis' THEN 'diagnosis_recorded' "
      "ELSE 'service_recorded' END) AS has_rule "
      'FROM per p LEFT JOIN ${Tables.catalogItems} ci ON ci.$_id = p.item_id '
      'LEFT JOIN ${Tables.departments} d ON d.$_id = ci.${CatalogItemsCols.departmentId} '
      'ORDER BY p.no_next DESC, p.recorded DESC, ci.${CatalogItemsCols.name}';

  /// The activation dialog's count on this PC (the same as the server's `backfill_count`): patients with the item
  /// of kind `?2` recorded after the moment `?3`.
  static const String backfillCount =
      'SELECT COUNT(DISTINCT v.${VisitsCols.contactId}) AS n FROM ${Tables.visitItems} vi '
      'JOIN ${Tables.visits} v ON v.$_id = vi.${VisitItemsCols.visitId} '
      'WHERE vi.${VisitItemsCols.itemId} = ?1 AND vi.${VisitItemsCols.kind} = ?2 AND vi.$_del IS NULL '
      'AND v.$_del IS NULL AND julianday(v.${VisitsCols.visitedAt}) > julianday(?3)';
}
