import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/growth/data/dashboard_sql.dart';

/// The local query of the funnel (specs/019 T026, research R12): the period's leads (the dashboard's definition)
/// with what each reached, read from the synced tables and counted by `domain/rules/funnel_rules.dart` (the same
/// definitions as the server's `_growth_funnel`). Talked and Ready are the server's milestones on the person; the
/// last inbound message is the identity's `last_inbound_at`; AI concerns come from the conversations this PC holds
/// (30 days). `?1`, `?2`: the period's instants; `?4`: the branch when [branch].
abstract final class FunnelSql {
  static String cohort({required bool branch}) =>
      'WITH ld AS (${DashboardSql.leads(branch: branch)}) '
      'SELECT ld.cid AS cid, ld.phone AS phone, ld.kind AS kind, ld.ad_id AS ad_id, ld.source_type AS source_type, '
      'ld.at AS at, ld.campaign AS campaign, c.talked_at IS NOT NULL AS talked, c.ready_at IS NOT NULL AS ready, '
      '(SELECT a.created_at FROM ${Tables.appointments} a WHERE a.contact_id = ld.cid AND a.deleted_at IS NULL '
      'AND ${ApptStates.isBookingA} AND julianday(a.created_at) >= julianday(ld.at) ORDER BY julianday(a.created_at) LIMIT 1) AS booked_at, '
      'EXISTS (SELECT 1 FROM ${Tables.queueTickets} q WHERE q.contact_id = ld.cid AND q.deleted_at IS NULL '
      'AND julianday(q.arrived_at) >= julianday(ld.at)) AS arrived, '
      '(SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.contact_id = ld.cid '
      "AND p.kind IN ('payment', 'deposit', 'refund') AND julianday(p.paid_at) >= julianday(ld.at)) AS paid, "
      // The person's latest lost journey (by person, never by stage: there may be thousands of lost journeys).
      "(SELECT COALESCE(o.lost_reason_code, 'other_written') || '|' || COALESCE(o.stage_at, '') "
      'FROM ${Tables.opportunities} o WHERE o.contact_id = ld.cid AND o.deleted_at IS NULL '
      "AND o.stage || '' = 'lost' ORDER BY julianday(o.stage_at) DESC, o.id LIMIT 1) AS lost, "
      '(SELECT MAX(julianday(a.created_at)) FROM ${Tables.appointments} a WHERE a.contact_id = ld.cid '
      'AND a.deleted_at IS NULL AND ${ApptStates.isBookingA}) AS last_booked_j, '
      "(c.temperature = 'not_interested' OR EXISTS (SELECT 1 FROM ${Tables.channelIdentities} ci "
      'WHERE ci.contact_id = ld.cid AND ci.deleted_at IS NULL '
      "AND ci.permission_source IN ('stop', 'not_interested'))) AS stopped, "
      "(c.temperature = 'unreachable' OR EXISTS (SELECT 1 FROM ${Tables.channelIdentities} ci "
      "WHERE ci.contact_id = ld.cid AND ci.deleted_at IS NULL AND ci.wa_state = 'none')) AS cant_reach, "
      '(SELECT MAX(x) FROM (SELECT julianday(t.touched_at) AS x FROM ${Tables.adTouches} t WHERE t.contact_id = ld.cid '
      'UNION ALL SELECT julianday(ci.last_inbound_at) FROM ${Tables.channelIdentities} ci '
      'WHERE ci.contact_id = ld.cid AND ci.last_inbound_at IS NOT NULL)) AS last_j, '
      'EXISTS (SELECT 1 FROM ${Tables.conversations} cv WHERE cv.contact_id = ld.cid '
      'AND COALESCE(cv.ai_concerns, 0) <> 0) AS ai '
      'FROM ld JOIN ${Tables.contacts} c ON c.id = ld.cid';
}
