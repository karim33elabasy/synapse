import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/tables.dart';

/// The local queries of the Growth dashboard (specs/019 T021, research R11, R24): per-person facts read from the
/// synced tables, counted by `domain/rules/dashboard_rules.dart` (the same definitions as the server's
/// `_growth_period_figures`). `?1` and `?2` are the period's first and after-last instants (UTC ISO, the clinic's
/// midnights); `?3` is now. A branch adds `AND <col> = ?4` where the definition says so (leads and recall by the
/// person's first branch, bookings by the appointment's, arrivals by the ticket's).
abstract final class DashboardSql {
  static String _br(bool branch, String col) => branch ? ' AND $col = ?4' : '';

  /// A coarse, index-friendly cut of a timestamp column to the period (`?1`–`?2`) with a day of margin each side, so
  /// no timestamp format or offset can fall outside it; the julianday tests beside it decide exactly. The queries
  /// below compare through `julianday(col)`, which no index can serve: this line lets the column's own index
  /// (declared in `core/db/schema.dart`) pick the period's rows instead of reading the whole table.
  static String _cut(String col) => "$col >= date(?1, '-1 day') AND $col < date(?2, '+2 day')";

  /// The message channels a touchless lead may come from (R11 "unknown").
  static const String messageSources = "('whatsapp', 'messenger', 'instagram', 'facebook')";

  /// Live people: not deleted, not merged. (The `+` keeps SQLite from walking the whole `contacts_merged_into` index
  /// for "IS NULL", which nearly every person matches, instead of the selective index of the query.)
  static const String _live =
      "c.deleted_at IS NULL AND +c.merged_into_id IS NULL AND COALESCE(c.lifecycle, '') <> 'merged'";

  /// The period's leads: each person's first touch in the period, nobody known before it (a visit, a ticket, a
  /// payment or deposit), with the first touch's ad and its campaign (ad → ad set → campaign); then message-channel
  /// leads with no touch at all, made in the period (`kind` = 'unknown').
  static String leads({required bool branch}) =>
      // `ft`: each person's first touch, when it falls in the period (found from the period's touches, by the
      // touch date index, and kept when the person has no earlier touch; the same instant twice keeps the lower id),
      // in person order as before.
      'WITH ft AS MATERIALIZED (SELECT t.contact_id AS cid, t.ad_id AS ad_id, t.source_type AS source_type, '
      't.touched_at AS touched_at, julianday(t.touched_at) AS jt FROM ${Tables.adTouches} t '
      'WHERE t.contact_id IS NOT NULL AND ${_cut('t.touched_at')} '
      'AND julianday(t.touched_at) >= julianday(?1) AND julianday(t.touched_at) < julianday(?2) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.adTouches} e WHERE e.contact_id = t.contact_id '
      'AND (julianday(e.touched_at) < julianday(t.touched_at) '
      'OR (julianday(e.touched_at) = julianday(t.touched_at) AND e.id < t.id))) '
      'ORDER BY t.contact_id) '
      "SELECT c.id AS cid, c.phone_e164 AS phone, 'touch' AS kind, ft.ad_id AS ad_id, ft.source_type AS source_type, "
      'ft.touched_at AS at, (SELECT s.parent_meta_id FROM ${Tables.adObjects} a JOIN ${Tables.adObjects} s '
      "ON s.level = 'adset' AND s.meta_id = a.parent_meta_id WHERE a.level = 'ad' AND a.meta_id = ft.ad_id LIMIT 1) "
      'AS campaign FROM ft JOIN ${Tables.contacts} c ON c.id = ft.cid '
      'WHERE $_live${_br(branch, 'c.first_branch_id')} '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.visits} v WHERE v.contact_id = c.id AND v.deleted_at IS NULL '
      'AND julianday(v.visited_at) < ft.jt) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.queueTickets} q WHERE q.contact_id = c.id AND q.deleted_at IS NULL '
      'AND julianday(q.created_at) < ft.jt) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.payments} x WHERE x.contact_id = c.id '
      "AND x.kind IN ('payment', 'deposit') AND julianday(x.paid_at) < ft.jt) "
      "UNION ALL SELECT c.id, c.phone_e164, 'unknown', NULL, NULL, c.created_at, NULL FROM ${Tables.contacts} c "
      "WHERE ${_cut('c.created_at')} AND c.lifecycle = 'lead' AND c.source IN $messageSources AND $_live${_br(branch, 'c.first_branch_id')} "
      'AND julianday(c.created_at) >= julianday(?1) AND julianday(c.created_at) < julianday(?2) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.adTouches} t WHERE t.contact_id = c.id)';

  /// Appointments made in the period, with whether their person had a visit or an arrived ticket before.
  static String bookings({required bool branch}) =>
      'SELECT a.contact_id AS cid, a.status AS status, c.phone_e164 AS phone, '
      '(EXISTS (SELECT 1 FROM ${Tables.visits} v WHERE v.contact_id = a.contact_id AND v.deleted_at IS NULL '
      'AND julianday(v.visited_at) < julianday(a.created_at)) '
      'OR EXISTS (SELECT 1 FROM ${Tables.queueTickets} q WHERE q.contact_id = a.contact_id AND q.deleted_at IS NULL '
      'AND julianday(q.arrived_at) < julianday(a.created_at))) AS existing '
      'FROM ${Tables.appointments} a LEFT JOIN ${Tables.contacts} c ON c.id = a.contact_id '
      'WHERE ${_cut('a.created_at')} AND a.deleted_at IS NULL AND ${ApptStates.isBookingA} AND julianday(a.created_at) >= julianday(?1) '
      'AND julianday(a.created_at) < julianday(?2)${_br(branch, 'a.branch_id')}';

  /// Each person's first arrival of the period, with whether anything (a visit, an arrived ticket) came before.
  static String arrivals({required bool branch}) =>
      'WITH q1 AS (SELECT q.contact_id AS cid, MIN(julianday(q.arrived_at)) AS jf FROM ${Tables.queueTickets} q '
      'WHERE ${_cut('q.arrived_at')} AND q.deleted_at IS NULL AND q.contact_id IS NOT NULL '
      'AND julianday(q.arrived_at) >= julianday(?1) '
      'AND julianday(q.arrived_at) < julianday(?2)${_br(branch, 'q.branch_id')} GROUP BY q.contact_id) '
      'SELECT q1.cid AS cid, c.phone_e164 AS phone, '
      '(EXISTS (SELECT 1 FROM ${Tables.visits} v WHERE v.contact_id = q1.cid AND v.deleted_at IS NULL '
      'AND julianday(v.visited_at) < q1.jf) '
      'OR EXISTS (SELECT 1 FROM ${Tables.queueTickets} x WHERE x.contact_id = q1.cid AND x.deleted_at IS NULL '
      'AND julianday(x.arrived_at) < q1.jf)) AS existing '
      'FROM q1 LEFT JOIN ${Tables.contacts} c ON c.id = q1.cid';

  /// Reached, real bring-back and next-treatment runs entered before the period's end and not ended before it
  /// began, with their person's first booking at or after the entry (the rules decide which count). `?1`/`?2` may
  /// span several periods side by side (the rules cut each one); `?5` is the earliest instant any of them counts
  /// bookings up to: a run whose person booked between its entry and `?5` is never counted, so it is not read.
  static String recallRuns({required bool branch}) =>
      'SELECT r.contact_id AS cid, r.entered_at AS entered_at, r.ended_at AS ended_at, r.status AS status, '
      "COALESCE(r.report_group, 'care') AS report_group, r.reached_at IS NOT NULL AS reached, "
      'COALESCE(r.is_test, 0) AS is_test, c.phone_e164 AS phone, '
      '(SELECT a.created_at FROM ${Tables.appointments} a WHERE a.contact_id = r.contact_id AND a.deleted_at IS NULL '
      'AND ${ApptStates.isBookingA} AND julianday(a.created_at) >= julianday(r.entered_at) ORDER BY julianday(a.created_at) LIMIT 1) AS booked_at '
      'FROM ${Tables.flowRuns} r JOIN ${Tables.contacts} c ON c.id = r.contact_id '
      "WHERE r.report_group IN ('bring_back', 'next_treatment') AND julianday(r.entered_at) < julianday(?2) "
      'AND r.reached_at IS NOT NULL AND COALESCE(r.is_test, 0) = 0 '
      "AND COALESCE(r.status, '') <> 'merged' "
      'AND (r.ended_at IS NULL OR julianday(r.ended_at) >= julianday(?1)) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.appointments} b WHERE b.contact_id = r.contact_id AND b.deleted_at IS NULL '
      'AND ${ApptStates.isBooking('b.')} AND julianday(b.created_at) >= julianday(r.entered_at) '
      'AND julianday(b.created_at) < julianday(?5)) '
      'AND $_live${_br(branch, 'c.first_branch_id')}';

  /// Per conversation, its first inbound message of the period, the first reply after it and the reply limit.
  static String replies({required bool branch}) =>
      'WITH fi AS (SELECT m.conversation_id AS conv, MIN(julianday(m.occurred_at)) AS ja FROM ${Tables.messages} m '
      "WHERE m.direction = 'in' AND m.deleted_at IS NULL AND julianday(m.occurred_at) >= julianday(?1) "
      'AND julianday(m.occurred_at) < julianday(?2) GROUP BY m.conversation_id) '
      'SELECT fi.ja AS asked, (SELECT MIN(julianday(o.occurred_at)) FROM ${Tables.messages} o '
      "WHERE o.conversation_id = fi.conv AND o.direction = 'out' AND o.deleted_at IS NULL "
      'AND julianday(o.occurred_at) > fi.ja) AS replied, COALESCE(cc.reply_limit_minutes, 30) AS lim '
      'FROM fi JOIN ${Tables.conversations} cv ON cv.id = fi.conv '
      'LEFT JOIN ${Tables.channelConnections} cc ON cc.id = cv.connection_id '
      'LEFT JOIN ${Tables.contacts} c ON c.id = cv.contact_id WHERE 1 = 1${_br(branch, 'c.first_branch_id')}';

  /// Conversations waiting now, and those waiting past their connection's reply limit at `?3`.
  static String waiting({required bool branch}) =>
      'SELECT COUNT(*) AS waiting, COALESCE(SUM(CASE WHEN julianday(cv.waiting_since) < julianday(?3) '
      '- COALESCE(cc.reply_limit_minutes, 30) / 1440.0 THEN 1 ELSE 0 END), 0) AS late '
      'FROM ${Tables.conversations} cv LEFT JOIN ${Tables.channelConnections} cc ON cc.id = cv.connection_id '
      'LEFT JOIN ${Tables.contacts} c ON c.id = cv.contact_id '
      'WHERE cv.deleted_at IS NULL AND cv.waiting_since IS NOT NULL${_br(branch, 'c.first_branch_id')}';

  /// Journeys at stage `plan`: valued at the item's list price (the branch's price with a branch), and the count of
  /// those without an item. `?1` is the branch or null.
  static const String planned =
      "SELECT COALESCE(SUM(CASE WHEN o.subject_kind = 'item' AND ci.id IS NOT NULL THEN COALESCE("
      '(SELECT ip.price_minor FROM ${Tables.itemPrices} ip WHERE ?1 IS NOT NULL AND ip.item_id = o.subject_id '
      'AND ip.branch_id = ?1 AND ip.doctor_id IS NULL AND ip.payer_id IS NULL AND ip.deleted_at IS NULL '
      'ORDER BY ip.updated_at DESC LIMIT 1), ci.default_price_minor, 0) ELSE 0 END), 0) AS planned, '
      "COALESCE(SUM(CASE WHEN o.subject_kind <> 'item' OR ci.id IS NULL THEN 1 ELSE 0 END), 0) AS without_item "
      'FROM ${Tables.opportunities} o JOIN ${Tables.contacts} c ON c.id = o.contact_id '
      "LEFT JOIN ${Tables.catalogItems} ci ON o.subject_kind = 'item' AND ci.id = o.subject_id "
      "WHERE o.deleted_at IS NULL AND o.stage = 'plan' AND c.deleted_at IS NULL "
      'AND (?1 IS NULL OR c.first_branch_id = ?1)';

  /// The clinic's WhatsApp connection (the connected one first).
  static const String whatsApp =
      'SELECT status, quality, messaging_limit, checked_at FROM ${Tables.channelConnections} '
      "WHERE channel = 'whatsapp' AND deleted_at IS NULL "
      "ORDER BY CASE WHEN status = 'connected' THEN 0 ELSE 1 END, created_at LIMIT 1";

  /// Re-emits whenever a table the dashboard or the funnel reads changes.
  static const String changes =
      'SELECT (SELECT COUNT(*) FROM ${Tables.contacts}) + (SELECT COUNT(*) FROM ${Tables.adTouches}) '
      '+ (SELECT COUNT(*) FROM ${Tables.appointments}) + (SELECT COUNT(*) FROM ${Tables.queueTickets}) '
      '+ (SELECT COUNT(*) FROM ${Tables.payments}) + (SELECT COUNT(*) FROM ${Tables.flowRuns}) '
      '+ (SELECT COUNT(*) FROM ${Tables.opportunities}) + (SELECT COUNT(*) FROM ${Tables.conversations}) '
      '+ (SELECT COUNT(*) FROM ${Tables.channelConnections}) + (SELECT COUNT(*) FROM ${Tables.visits}) '
      'AS n';
}
