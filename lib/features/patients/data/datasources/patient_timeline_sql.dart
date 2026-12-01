import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';
import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';

/// The patient timeline as a read model: one UNION ALL over the sources, newest first.
/// Row shape: `(at, id, grp, type, branch_id, actor_id, args)`. No table; nothing to sync.
abstract class PatientTimelineSql {
  static const int pageSize = 40;

  static const String _ids = ContactRoot.ids;

  /// Builds the page query. [rootId] is bound once per source. [cursor] is the keyset of
  /// the last row of the previous page. [groups] limits sources; [withAudit] adds the
  /// `audit_log` branch (only for readers with `admin.view_audit_log`).
  static ({String sql, List<Object?> params}) page({
    required String rootId,
    required Set<TimelineGroup> groups,
    required bool withAudit,
    TimelineCursor? cursor,
  }) {
    final List<String> parts = <String>[];
    final List<Object?> params = <Object?>[];

    void add(String sql) {
      parts.add(sql);
      params.add(rootId);
    }

    if (groups.contains(TimelineGroup.visits)) {
      add(
        "SELECT visited_at AS at, id, 'visits' AS grp, 'visit' AS type, branch_id, "
        'created_by AS actor_id, json_object(\'doctor_id\', doctor_id) AS args '
        'FROM ${Tables.visits} WHERE deleted_at IS NULL AND contact_id IN ($_ids)',
      );
    }
    if (groups.contains(TimelineGroup.money)) {
      add(
        "SELECT issued_at AS at, id, 'money' AS grp, 'invoice' AS type, branch_id, "
        'issued_by AS actor_id, json_object(\'number\', number, \'total_minor\', total_minor, '
        '\'currency\', currency) AS args '
        'FROM ${Tables.invoices} WHERE contact_id IN ($_ids)',
      );
      add(
        "SELECT paid_at AS at, id, 'money' AS grp, "
        "CASE kind WHEN 'deposit' THEN 'deposit' WHEN 'refund' THEN 'refund' ELSE 'payment' END "
        'AS type, branch_id, received_by AS actor_id, '
        'json_object(\'receipt_no\', receipt_no, \'amount_minor\', amount_minor, '
        '\'currency\', currency) AS args '
        'FROM ${Tables.payments} WHERE contact_id IN ($_ids)',
      );
      add(
        "SELECT v.voided_at AS at, v.id, 'money' AS grp, 'void' AS type, i.branch_id, "
        'v.voided_by AS actor_id, json_object(\'number\', i.number) AS args '
        'FROM ${Tables.invoiceVoids} v JOIN ${Tables.invoices} i ON i.id = v.invoice_id '
        'WHERE i.contact_id IN ($_ids)',
      );
    }
    if (groups.contains(TimelineGroup.appointments)) {
      add(
        // A website request that held a place (specs/024 FR-034a) shows as a request, not as a booking.
        "SELECT created_at AS at, id, 'appointments' AS grp, "
        "CASE WHEN hold_counts IS NOT NULL THEN 'requested' ELSE 'booked' END AS type, branch_id, "
        'created_by AS actor_id, json_object(\'date\', date, \'starts\', starts) AS args '
        'FROM ${Tables.appointments} WHERE deleted_at IS NULL AND contact_id IN ($_ids)',
      );
      add(
        "SELECT updated_at AS at, id || ':s', 'appointments' AS grp, "
        "CASE WHEN cancel_reason_code IN ('request_declined', 'request_expired') THEN cancel_reason_code "
        "ELSE status END AS type, branch_id, "
        'updated_by AS actor_id, json_object(\'date\', date) AS args '
        "FROM ${Tables.appointments} WHERE deleted_at IS NULL AND status IN ('cancelled', 'no_show') "
        'AND contact_id IN ($_ids)',
      );
      add(
        "SELECT arrived_at AS at, id, 'appointments' AS grp, 'arrived' AS type, branch_id, "
        'created_by AS actor_id, json_object(\'ticket_no\', ticket_no) AS args '
        'FROM ${Tables.queueTickets} WHERE deleted_at IS NULL AND arrived_at IS NOT NULL '
        'AND contact_id IN ($_ids)',
      );
    }
    if (groups.contains(TimelineGroup.changes)) {
      if (withAudit) {
        add(
          "SELECT at, id, 'changes' AS grp, 'edited' AS type, NULL AS branch_id, "
          'actor_member_id AS actor_id, json_object(\'action\', action, \'reason\', reason) AS args '
          "FROM ${Tables.auditLog} WHERE entity = '${Tables.contacts}' AND entity_id IN ($_ids)",
        );
      }
      add(
        "SELECT occurred_at AS at, id, 'changes' AS grp, 'family' AS type, branch_id, "
        'actor_member_id AS actor_id, \'{}\' AS args '
        "FROM ${Tables.events} WHERE event_type_key = 'family_left' AND contact_id IN ($_ids)",
      );
      // specs/016 US5: what came of a call after messages (the Desk's outcomes dialog).
      add(
        "SELECT occurred_at AS at, id, 'changes' AS grp, 'message_outcome' AS type, branch_id, "
        'actor_member_id AS actor_id, data AS args '
        "FROM ${Tables.events} WHERE event_type_key = 'message_task_outcome' "
        'AND contact_id IN ($_ids)',
      );
      // specs/017 T026: messages sent by flows, and a run's skipped, expired and failed sends with their reason
      // (runs are on this PC only for automation.view), and the person's entries into and exits from flows.
      add(
        "SELECT m.occurred_at AS at, m.id, 'changes' AS grp, 'flow_message' AS type, NULL AS branch_id, "
        "NULL AS actor_id, json_object('flow', f.name_en, 'flow_ar', f.name_ar, 'state', m.state) AS args "
        'FROM ${Tables.messages} m JOIN ${Tables.conversations} cv ON cv.id = m.conversation_id '
        'LEFT JOIN ${Tables.flowRuns} r ON r.id = m.run_id LEFT JOIN ${Tables.flows} f ON f.id = r.flow_id '
        'WHERE m.run_id IS NOT NULL AND m.deleted_at IS NULL AND cv.contact_id IN ($_ids)',
      );
      add(
        "SELECT json_extract(j.value, '\$.at') AS at, r.id || ':' || j.key AS id, 'changes' AS grp, "
        "'flow_skipped' AS type, NULL AS branch_id, NULL AS actor_id, json_object('flow', f.name_en, "
        "'flow_ar', f.name_ar, 'result', json_extract(j.value, '\$.result'), "
        "'reason', json_extract(j.value, '\$.reason')) AS args "
        'FROM ${Tables.flowRuns} r JOIN ${Tables.flows} f ON f.id = r.flow_id, json_each(r.send_log) j '
        'WHERE r.is_test = 0 AND r.contact_id IN ($_ids)',
      );
      add(
        "SELECT r.entered_at AS at, r.id || ':in' AS id, 'changes' AS grp, 'flow_entered' AS type, "
        "NULL AS branch_id, NULL AS actor_id, json_object('flow', f.name_en, 'flow_ar', f.name_ar) AS args "
        'FROM ${Tables.flowRuns} r JOIN ${Tables.flows} f ON f.id = r.flow_id '
        "WHERE r.is_test = 0 AND COALESCE(r.end_reason, '') NOT IN ('care_first', 'lower_priority') "
        'AND r.contact_id IN ($_ids)',
      );
      add(
        "SELECT r.ended_at AS at, r.id || ':out' AS id, 'changes' AS grp, 'flow_ended' AS type, "
        "NULL AS branch_id, NULL AS actor_id, json_object('flow', f.name_en, 'flow_ar', f.name_ar, "
        "'reason', COALESCE(r.end_reason, r.status)) AS args "
        'FROM ${Tables.flowRuns} r JOIN ${Tables.flows} f ON f.id = r.flow_id '
        'WHERE r.is_test = 0 AND r.ended_at IS NOT NULL AND r.contact_id IN ($_ids)',
      );
      add(
        "SELECT created_at AS at, id, 'changes' AS grp, 'consent' AS type, NULL AS branch_id, "
        'created_by AS actor_id, json_object(\'from\', from_status, \'to\', to_status) AS args '
        'FROM ${Tables.consentChanges} WHERE deleted_at IS NULL AND contact_id IN ($_ids)',
      );
      add(
        "SELECT merged_at AS at, id, 'changes' AS grp, 'merged' AS type, NULL AS branch_id, "
        'created_by AS actor_id, json_object(\'merged_id\', merged_id, \'from_code\', '
        '(SELECT c.code FROM ${Tables.contacts} c WHERE c.id = ${Tables.contactMerges}.merged_id)) AS args '
        'FROM ${Tables.contactMerges} WHERE deleted_at IS NULL AND survivor_id IN ($_ids)',
      );
    }
    if (parts.isEmpty) {
      return (sql: 'SELECT 1 WHERE 0', params: const <Object?>[]);
    }
    final StringBuffer sql = StringBuffer('SELECT * FROM (${parts.join(' UNION ALL ')}) t ');
    if (cursor != null) {
      sql.write('WHERE (at < ? OR (at = ? AND id < ?)) ');
      final String at = cursor.at.toUtc().toIso8601String();
      params.addAll(<Object?>[at, at, cursor.id]);
    }
    sql.write('ORDER BY at DESC, id DESC LIMIT ${pageSize + 1}');
    return (sql: sql.toString(), params: params);
  }
}
