import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/tables.dart';

/// The local queries of the ten suggestions (specs/019 T036, research R20): the facts each rule of
/// `domain/rules/suggestion_rules.dart` reads, over the synced rows, with the same filters as the server's
/// `_growth_suggestions` (M8). `?1` is now (UTC ISO) unless a query says otherwise; windows in days or hours are
/// passed as numbers and compared with julianday.
abstract final class SuggestionsSql {
  static const String _live = 'c.deleted_at IS NULL AND c.merged_into_id IS NULL';

  /// Rule 1: per conversation, its first question from `?1` to `?2` and the first reply after it (before `?2`), with
  /// its person's phone; a deleted or merged person's conversation is left out (one with no person yet counts).
  static const String replies =
      'WITH fi AS (SELECT m.conversation_id AS conv, MIN(julianday(m.occurred_at)) AS ja FROM ${Tables.messages} m '
      "WHERE m.direction = 'in' AND m.deleted_at IS NULL AND julianday(m.occurred_at) >= julianday(?1) "
      'AND julianday(m.occurred_at) < julianday(?2) GROUP BY m.conversation_id) '
      'SELECT fi.ja AS asked, (SELECT MIN(julianday(o.occurred_at)) FROM ${Tables.messages} o '
      "WHERE o.conversation_id = fi.conv AND o.direction = 'out' AND o.deleted_at IS NULL "
      'AND julianday(o.occurred_at) > fi.ja AND julianday(o.occurred_at) < julianday(?2)) AS replied, '
      'COALESCE(cc.reply_limit_minutes, 30) AS lim, c.phone_e164 AS phone FROM fi '
      'JOIN ${Tables.conversations} cv ON cv.id = fi.conv '
      'LEFT JOIN ${Tables.channelConnections} cc ON cc.id = cv.connection_id '
      'LEFT JOIN ${Tables.contacts} c ON c.id = cv.contact_id '
      'WHERE cv.deleted_at IS NULL AND (cv.contact_id IS NULL OR (c.id IS NOT NULL AND $_live))';

  /// The flows and the event keys and actions of the rules (rule 2, 3: which flow a rule enters).
  static const String flows =
      'SELECT id, COALESCE(name_en, key) AS name, state, report_group, updated_at FROM ${Tables.flows} '
      'WHERE deleted_at IS NULL';
  static const String rules =
      'SELECT event_key, actions FROM ${Tables.rules} WHERE deleted_at IS NULL';

  /// Rule 3: appointments due from `?1` to `?2` (clinic dates; cancellations left out) and their no-shows.
  static const String due =
      "SELECT COUNT(*) AS due, COALESCE(SUM(CASE WHEN status = 'no_show' THEN 1 ELSE 0 END), 0) AS ns "
      "FROM ${Tables.appointments} WHERE deleted_at IS NULL AND status NOT IN ('cancelled', '${ApptStates.requested}') "
      'AND date >= ?1 AND date <= ?2';

  /// Rule 4: hot people Ready at least `?2` hours ago with no appointment made since, no outbound message and no
  /// call done in those hours, and no open call task of this suggestion.
  static const String ready =
      'SELECT c.id AS cid, c.phone_e164 AS phone FROM ${Tables.contacts} c '
      "WHERE $_live AND c.temperature = 'hot' AND c.ready_at IS NOT NULL "
      'AND julianday(c.ready_at) <= julianday(?1) - ?2 / 24.0 '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.appointments} a WHERE a.contact_id = c.id AND a.deleted_at IS NULL '
      'AND ${ApptStates.isBookingA} AND julianday(a.created_at) >= julianday(c.ready_at) AND julianday(a.created_at) < julianday(?1)) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.conversations} cv JOIN ${Tables.messages} m ON m.conversation_id = cv.id '
      "WHERE cv.contact_id = c.id AND m.direction = 'out' AND m.deleted_at IS NULL "
      'AND julianday(m.occurred_at) >= julianday(?1) - ?2 / 24.0 AND julianday(m.occurred_at) < julianday(?1)) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.flowTasks} k WHERE k.contact_id = c.id AND k.deleted_at IS NULL '
      "AND ((k.status = 'done' AND julianday(k.done_at) >= julianday(?1) - ?2 / 24.0 "
      "AND julianday(k.done_at) < julianday(?1)) OR (k.status = 'open' AND k.suggestion_key = 'call_ready'))) "
      'ORDER BY julianday(c.ready_at), c.id';

  /// Rule 5: people of a real reached bring-back / next-treatment run entered within `?3` days and reached at least
  /// `?2` days ago, not ended with its goal, with no appointment made since its entry and no open call task of
  /// this suggestion.
  static const String recall =
      'SELECT fr.contact_id AS cid, c.phone_e164 AS phone, MIN(julianday(fr.reached_at)) AS reached '
      'FROM ${Tables.flowRuns} fr JOIN ${Tables.contacts} c ON c.id = fr.contact_id '
      "WHERE COALESCE(fr.is_test, 0) = 0 AND fr.reached_at IS NOT NULL AND fr.report_group IN ('bring_back', 'next_treatment') "
      "AND fr.status NOT IN ('goal', 'merged') AND julianday(fr.reached_at) <= julianday(?1) - ?2 "
      'AND julianday(fr.entered_at) >= julianday(?1) - ?3 AND $_live '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.appointments} a WHERE a.contact_id = fr.contact_id AND a.deleted_at IS NULL '
      'AND ${ApptStates.isBookingA} AND julianday(a.created_at) >= julianday(fr.entered_at) AND julianday(a.created_at) < julianday(?1)) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.flowTasks} k WHERE k.contact_id = fr.contact_id AND k.deleted_at IS NULL '
      "AND k.status = 'open' AND k.suggestion_key = 'recall_not_booked') "
      'GROUP BY fr.contact_id ORDER BY reached, fr.contact_id';

  /// Rule 6: journeys at stage `plan` for at least `?2` days with no appointment made since and no open call task
  /// of this suggestion; the item's list price when the journey names a catalogue item.
  static const String plans =
      "SELECT o.contact_id AS cid, c.phone_e164 AS phone, CASE WHEN o.subject_kind = 'item' "
      'THEN ci.default_price_minor END AS price FROM ${Tables.opportunities} o '
      'JOIN ${Tables.contacts} c ON c.id = o.contact_id '
      "LEFT JOIN ${Tables.catalogItems} ci ON o.subject_kind = 'item' AND ci.id = o.subject_id "
      "WHERE o.deleted_at IS NULL AND o.stage = 'plan' AND julianday(o.stage_at) <= julianday(?1) - ?2 AND $_live "
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.appointments} a WHERE a.contact_id = o.contact_id AND a.deleted_at IS NULL '
      'AND ${ApptStates.isBookingA} AND julianday(a.created_at) >= julianday(o.stage_at) AND julianday(a.created_at) < julianday(?1)) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.flowTasks} k WHERE k.contact_id = o.contact_id AND k.deleted_at IS NULL '
      "AND k.status = 'open' AND k.suggestion_key = 'plan_not_done')";

  /// Rule 7: per service or diagnosis recorded in the last `?2` days with no switched-on rule on it, and per live
  /// patient: the phone, the times recorded, the latest visit with it, the latest day of a booking of theirs (not
  /// cancelled, not a no-show), whether one was made after that visit and whether a run of theirs is live. The
  /// datasource leaves out test numbers and works out "no next step" (017's report: no booking after their latest
  /// visit with it, on a later clinic day or made later, and no live run) with the clinic's day of the visit.
  static const String services =
      'WITH rec AS (SELECT vi.item_id AS item_id, vi.kind AS kind, v.contact_id AS cid, c.phone_e164 AS phone, '
      'COUNT(*) AS n, MAX(julianday(v.visited_at)) AS last_jd FROM ${Tables.visitItems} vi '
      'JOIN ${Tables.visits} v ON v.id = vi.visit_id JOIN ${Tables.contacts} c ON c.id = v.contact_id '
      "WHERE vi.deleted_at IS NULL AND v.deleted_at IS NULL AND vi.kind IN ('service', 'diagnosis') AND $_live "
      'AND julianday(v.visited_at) >= julianday(?1) - ?2 AND julianday(v.visited_at) < julianday(?1) '
      'GROUP BY vi.item_id, vi.kind, v.contact_id) '
      'SELECT r.item_id AS item_id, r.cid AS cid, r.phone AS phone, r.n AS n, r.last_jd AS last_jd, '
      '(SELECT MAX(a.date) FROM ${Tables.appointments} a WHERE a.contact_id = r.cid AND a.deleted_at IS NULL '
      'AND a.status NOT IN (${ApptStates.notLive})) AS last_booked_day, '
      'EXISTS (SELECT 1 FROM ${Tables.appointments} a WHERE a.contact_id = r.cid AND a.deleted_at IS NULL '
      'AND a.status NOT IN (${ApptStates.notLive}) AND julianday(a.created_at) > r.last_jd) AS booked_after, '
      'EXISTS (SELECT 1 FROM ${Tables.flowRuns} fr WHERE fr.contact_id = r.cid '
      "AND fr.status IN ('active', 'waiting') AND COALESCE(fr.is_test, 0) = 0) AS live_run, "
      '(SELECT ci.name FROM ${Tables.catalogItems} ci WHERE ci.id = r.item_id) AS name FROM rec r '
      'WHERE NOT EXISTS (SELECT 1 FROM ${Tables.rules} ru WHERE ru.deleted_at IS NULL AND ru.state = \'active\' '
      "AND ru.event_item_id = r.item_id AND ru.event_key = CASE r.kind WHEN 'diagnosis' THEN 'diagnosis_recorded' "
      "ELSE 'service_recorded' END)";

  /// Rule 8: the window's ad spend per ad (`?1`–`?2` clinic dates) of connected accounts in the clinic's currency
  /// `?3`.
  static const String adSpend =
      'SELECT d.ad_meta_id AS ad, SUM(d.spend_minor) AS spend FROM ${Tables.adSpendDays} d '
      'JOIN ${Tables.adAccounts} a ON a.id = d.account_id '
      "WHERE a.state = 'connected' AND a.currency = ?3 AND d.day >= ?1 AND d.day <= ?2 GROUP BY d.ad_meta_id";

  /// Rule 8: appointments made from `?2` to `?1` per the ad of their person's first touch.
  static const String adBookings =
      'WITH ft AS (SELECT t.contact_id AS cid, t.ad_id AS ad, MIN(julianday(t.touched_at)) AS jt '
      'FROM ${Tables.adTouches} t WHERE t.contact_id IS NOT NULL AND julianday(t.touched_at) < julianday(?1) '
      'GROUP BY t.contact_id) '
      'SELECT ft.ad AS ad, COUNT(*) AS n FROM ${Tables.appointments} ap JOIN ft ON ft.cid = ap.contact_id '
      'WHERE ft.ad IS NOT NULL AND ap.deleted_at IS NULL AND ${ApptStates.isBookingAp} '
      'AND julianday(ap.created_at) < julianday(?1) '
      'AND julianday(ap.created_at) >= julianday(?2) GROUP BY ft.ad';

  static const String adNames =
      "SELECT meta_id AS ad, name FROM ${Tables.adObjects} WHERE level = 'ad' AND name IS NOT NULL";

  /// Rule 9: per message step, its statistics from `?1` to `?2` (clinic dates).
  static const String steps =
      'SELECT s.flow_id AS flow_id, s.step_id AS step_id, SUM(s.sent) AS sent, SUM(s.read) AS read, '
      'SUM(s.replied) AS replied, SUM(s.stopped) AS stopped, MAX(fs.step_key) AS step_key, '
      'MAX(COALESCE(f.name_en, f.key)) AS label FROM ${Tables.flowStepStats} s '
      'LEFT JOIN ${Tables.flowSteps} fs ON fs.id = s.step_id LEFT JOIN ${Tables.flows} f ON f.id = s.flow_id '
      'WHERE s.day >= ?1 AND s.day <= ?2 GROUP BY s.flow_id, s.step_id';

  /// Rule 10: the unpaid balance of each invoice issued at least `?2` days ago (the Debts report's rule), with the
  /// person's phone (the datasource leaves out test numbers).
  static const String balances =
      'SELECT i.contact_id AS cid, c.phone_e164 AS phone, i.total_minor - COALESCE((SELECT SUM(p.amount_minor) FROM ${Tables.payments} p '
      'WHERE p.invoice_id = i.id), 0) AS owed FROM ${Tables.invoices} i JOIN ${Tables.contacts} c ON c.id = i.contact_id '
      'WHERE julianday(i.issued_at) <= julianday(?1) - ?2 AND $_live '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} x WHERE x.invoice_id = i.id)';

  /// The estimate's base: people with an arrival in the 90 days before `?1` and what they paid in those days.
  static const String arrivals =
      'WITH ar AS (SELECT DISTINCT contact_id AS cid FROM ${Tables.queueTickets} WHERE deleted_at IS NULL '
      'AND contact_id IS NOT NULL AND julianday(arrived_at) >= julianday(?1) - 90 '
      'AND julianday(arrived_at) < julianday(?1)) '
      'SELECT (SELECT COUNT(*) FROM ar) AS n, (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p '
      "WHERE p.kind IN ('payment', 'deposit', 'refund') AND p.contact_id IN (SELECT cid FROM ar) "
      'AND julianday(p.paid_at) >= julianday(?1) - 90 AND julianday(p.paid_at) < julianday(?1)) AS paid';

  static const String marks =
      'SELECT rule_key, subject_key, until, created_at FROM ${Tables.growthSuggestionMarks}';

  /// Is there an open call task of this suggestion for `?1` (person) and `?2` (rule), or a task with id `?3`?
  static const String taskExists =
      'SELECT 1 AS x FROM ${Tables.flowTasks} WHERE id = ?3 OR (contact_id = ?1 AND suggestion_key = ?2 '
      "AND status = 'open' AND deleted_at IS NULL) LIMIT 1";

  /// Re-emits whenever a table the suggestions read changes.
  static const String changes =
      'SELECT (SELECT COUNT(*) FROM ${Tables.contacts}) + (SELECT MAX(julianday(updated_at)) FROM ${Tables.contacts}) '
      '+ (SELECT COUNT(*) FROM ${Tables.appointments}) + (SELECT COUNT(*) FROM ${Tables.flowTasks}) '
      '+ (SELECT MAX(julianday(updated_at)) FROM ${Tables.flowTasks}) + (SELECT COUNT(*) FROM ${Tables.messages}) '
      '+ (SELECT COUNT(*) FROM ${Tables.flowRuns}) + (SELECT COUNT(*) FROM ${Tables.opportunities}) '
      '+ (SELECT COUNT(*) FROM ${Tables.visitItems}) + (SELECT COUNT(*) FROM ${Tables.adSpendDays}) '
      '+ (SELECT COUNT(*) FROM ${Tables.flowStepStats}) + (SELECT COUNT(*) FROM ${Tables.invoices}) '
      '+ (SELECT COUNT(*) FROM ${Tables.payments}) + (SELECT COUNT(*) FROM ${Tables.growthSuggestionMarks}) '
      '+ (SELECT MAX(julianday(updated_at)) FROM ${Tables.flows}) + (SELECT COUNT(*) FROM ${Tables.rules}) AS n';
}
