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
    if (groups.contains(TimelineGroup.visits)) {
      // specs/031: the treatment plan's story: proposed, accepted / declined (with the reason), each step done.
      add(
        "SELECT proposed_at AS at, id || ':p' AS id, 'visits' AS grp, 'plan_proposed' AS type, branch_id, "
        "created_by AS actor_id, json_object('title', title) AS args "
        'FROM ${Tables.treatmentPlans} WHERE deleted_at IS NULL AND contact_id IN ($_ids)',
      );
      add(
        "SELECT decided_at AS at, id || ':d' AS id, 'visits' AS grp, "
        "CASE status WHEN 'declined' THEN 'plan_declined' ELSE 'plan_accepted' END AS type, branch_id, "
        "decided_by AS actor_id, json_object('title', title, 'reason', decline_reason, 'note', decline_note) AS args "
        "FROM ${Tables.treatmentPlans} WHERE deleted_at IS NULL AND decided_at IS NOT NULL "
        "AND status IN ('accepted', 'declined', 'done') AND contact_id IN ($_ids)",
      );
      add(
        "SELECT i.done_at AS at, i.id AS id, 'visits' AS grp, 'plan_step_done' AS type, p.branch_id, "
        "i.updated_by AS actor_id, json_object('label', COALESCE(ci.name, i.label), 'site', i.site) AS args "
        'FROM ${Tables.treatmentPlanItems} i JOIN ${Tables.treatmentPlans} p ON p.id = i.plan_id '
        'LEFT JOIN ${Tables.catalogItems} ci ON ci.id = i.item_id '
        "WHERE i.deleted_at IS NULL AND p.deleted_at IS NULL AND i.status = 'done' AND i.done_at IS NOT NULL "
        'AND p.contact_id IN ($_ids)',
      );
    }
    if (groups.contains(TimelineGroup.visits)) {
      // specs/031 W-12: a file added to the person (X-ray, photo, consent form).
      add(
        "SELECT created_at AS at, id, 'visits' AS grp, 'file_added' AS type, branch_id, "
        "created_by AS actor_id, json_object('title', title, 'kind', kind) AS args "
        'FROM ${Tables.patientFiles} WHERE deleted_at IS NULL AND contact_id IN ($_ids)',
      );
    }
    if (groups.contains(TimelineGroup.money)) {
      add(
        "SELECT occurred_at AS at, id, 'money' AS grp, 'balance_reminded' AS type, branch_id, "
        'actor_member_id AS actor_id, data AS args '
        "FROM ${Tables.events} WHERE event_type_key = 'balance_reminded' AND contact_id IN ($_ids)",
      );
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
    if (groups.contains(TimelineGroup.contact)) {
      // Messages as one line per conversation and day ("3 messages on WhatsApp, 2 replies"), never every bubble.
      // Read from the `message_received` events every PC holds; the replies are counted only where the inbox
      // is on this PC (inbox.view), so a role without the inbox never sees message text.
      add(
        "SELECT MAX(e.occurred_at) AS at, 'm:' || COALESCE(json_extract(e.data, '\$.conversation_id'), '') "
        "|| ':' || substr(e.occurred_at, 1, 10) AS id, 'contact' AS grp, 'messages_day' AS type, "
        'NULL AS branch_id, NULL AS actor_id, '
        "json_object('channel', json_extract(e.data, '\$.channel'), 'in', COUNT(*), "
        "'from_ad', MAX(COALESCE(json_extract(e.data, '\$.from_ad'), 0)), "
        "'conversation_id', json_extract(e.data, '\$.conversation_id'), "
        "'out', (SELECT COUNT(*) FROM ${Tables.messages} m "
        "WHERE m.conversation_id = json_extract(e.data, '\$.conversation_id') AND m.direction = 'out' "
        'AND m.deleted_at IS NULL AND m.run_id IS NULL '
        'AND substr(m.occurred_at, 1, 10) = substr(e.occurred_at, 1, 10))) AS args '
        "FROM ${Tables.events} e WHERE e.event_type_key = 'message_received' AND e.contact_id IN ($_ids) "
        "GROUP BY json_extract(e.data, '\$.conversation_id'), substr(e.occurred_at, 1, 10)",
      );
      // What the person did or what staff wrote down: website forms, comments, calls, the first contact,
      // notes, the stage set by hand and a number that changed hands.
      add(
        "SELECT occurred_at AS at, id, 'contact' AS grp, CASE event_type_key "
        "WHEN 'form_filled' THEN 'form' WHEN 'comment_received' THEN 'comment' "
        "WHEN 'note_added' THEN 'note' WHEN 'person_touched' THEN 'touch' ELSE event_type_key END AS type, "
        'branch_id, actor_member_id AS actor_id, data AS args '
        "FROM ${Tables.events} WHERE event_type_key IN ('form_filled', 'comment_received', 'call_logged', "
        "'lead_created', 'note_added', 'person_touched', 'stage_set', 'phone_released', 'whatsapp_reply_sent') "
        'AND contact_id IN ($_ids)',
      );
      // Calls made by reception before a booking (reminders and confirmations) and their outcome.
      add(
        "SELECT called_at AS at, id, 'contact' AS grp, 'reminder_call' AS type, branch_id, "
        "called_by AS actor_id, json_object('outcome', outcome, 'note', note) AS args "
        'FROM ${Tables.reminderCalls} WHERE deleted_at IS NULL AND contact_id IN ($_ids)',
      );
      // Where they came from: each ad / post / page touch (on PCs that hold the inbox or the ads report).
      add(
        "SELECT touched_at AS at, id, 'contact' AS grp, 'source' AS type, NULL AS branch_id, "
        "NULL AS actor_id, json_object('channel', channel, 'headline', headline, 'url', source_url, "
        "'kind', source_type, 'ad', ad_id) AS args "
        'FROM ${Tables.adTouches} WHERE contact_id IN ($_ids)',
      );
      // Tasks about the person (calls to make, website requests): made and done.
      add(
        "SELECT created_at AS at, id, 'contact' AS grp, 'task' AS type, NULL AS branch_id, "
        "created_by AS actor_id, json_object('kind', kind, 'title_ar', title_ar, 'title_en', title_en, "
        "'note', note, 'status', status) AS args "
        'FROM ${Tables.flowTasks} WHERE contact_id IN ($_ids)',
      );
      add(
        "SELECT done_at AS at, id || ':done' AS id, 'contact' AS grp, 'task_done' AS type, NULL AS branch_id, "
        "done_by AS actor_id, json_object('kind', kind, 'title_ar', title_ar, 'title_en', title_en, "
        "'outcome', outcome, 'note', outcome_note) AS args "
        "FROM ${Tables.flowTasks} WHERE status = 'done' AND done_at IS NOT NULL "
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
