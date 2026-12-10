import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/cols/ad_cols.dart';
import 'package:synapse/core/db/cols/billing_cols.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/cols/growth_report_cols.dart';
import 'package:synapse/core/db/cols/organizations_cols.dart';
import 'package:synapse/core/db/cols/visits_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// The local queries of "Synapse earned you" (specs/019 T016, research R1–R4, R24): the facts the attribution
/// needs, grouped per payment and per person, read from the synced tables so the card works offline. The rules
/// themselves are in `domain/rules/attribution.dart` (the same as the server's `growth_attributed_payments`).
/// `?1` and `?2` are the period's first and after-last instants (UTC, the clinic's midnights); `?3` / `?4` its first
/// and last day (`YYYY-MM-DD`).
abstract final class EarnedSql {
  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;
  static const String _created = CommonCols.createdAt;

  static String _jd(String col) => 'julianday($col)';

  /// The period's payments, deposits and refunds; a refund's base is the payment or deposit it reverses (R4).
  static const String _money =
      'SELECT m.$_id AS id, m.${PaymentsCols.contactId} AS cid, m.${PaymentsCols.paidAt} AS paid_at, '
      'm.${PaymentsCols.kind} AS kind, m.${PaymentsCols.amountMinor} AS amount, m.${PaymentsCols.branchId} AS branch, '
      // A payment or deposit is its own base; a refund's is the payment or deposit it reverses (if that exists).
      "CASE WHEN m.${PaymentsCols.kind} = 'refund' THEN (SELECT b.$_id FROM ${Tables.payments} b "
      'WHERE b.$_id = m.${PaymentsCols.reversesPaymentId} '
      "AND b.${PaymentsCols.kind} IN ('payment', 'deposit')) ELSE m.$_id END AS base_id "
      'FROM ${Tables.payments} m '
      "WHERE m.${PaymentsCols.kind} IN ('payment', 'deposit', 'refund') "
      // The first two lines are a coarse cut on the `payments_paid_at` index (a day of margin each side, so no
      // timestamp format or offset can fall outside it); the julianday lines decide exactly.
      "AND m.${PaymentsCols.paidAt} >= date(?1, '-1 day') AND m.${PaymentsCols.paidAt} < date(?2, '+2 day') "
      'AND julianday(m.${PaymentsCols.paidAt}) >= julianday(?1) AND julianday(m.${PaymentsCols.paidAt}) < julianday(?2)';

  static String get money => '$_money ORDER BY julianday(m.${PaymentsCols.paidAt}), m.$_id';

  /// Each base once: the booking it pays for (R3: the invoice's appointment, its visit's appointment, its visit,
  /// the payer's latest appointment made by then, the payment itself), the payer's phone, the first touch with the
  /// ad's name, and whether the payer was known before the touch (a visit, a queue ticket, a payment or deposit).
  static String get bases =>
      'WITH r AS ($_money), bs AS (SELECT DISTINCT base_id FROM r WHERE base_id IS NOT NULL) '
      'SELECT b.$_id AS id, b.${PaymentsCols.contactId} AS cid, b.${PaymentsCols.paidAt} AS paid_at, COALESCE('
      '(SELECT a.$_created FROM ${Tables.invoices} i JOIN ${Tables.appointments} a ON a.$_id = i.${InvoicesCols.appointmentId} '
      'WHERE i.$_id = b.${PaymentsCols.invoiceId}), '
      '(SELECT a.$_created FROM ${Tables.invoices} i JOIN ${Tables.visits} v ON v.$_id = i.${InvoicesCols.visitId} '
      'JOIN ${Tables.appointments} a ON a.$_id = v.${VisitsCols.appointmentId} WHERE i.$_id = b.${PaymentsCols.invoiceId}), '
      '(SELECT v.${VisitsCols.visitedAt} FROM ${Tables.invoices} i JOIN ${Tables.visits} v ON v.$_id = i.${InvoicesCols.visitId} '
      'WHERE i.$_id = b.${PaymentsCols.invoiceId}), '
      '(SELECT a.$_created FROM ${Tables.appointments} a WHERE a.${AppointmentsCols.contactId} = b.${PaymentsCols.contactId} '
      'AND a.$_del IS NULL AND ${ApptStates.isBookingA} '
      'AND ${_jd('a.$_created')} <= ${_jd('b.${PaymentsCols.paidAt}')} '
      'ORDER BY ${_jd('a.$_created')} DESC LIMIT 1), '
      'b.${PaymentsCols.paidAt}) AS anchor, '
      'c.${ContactsCols.phoneE164} AS phone, t.${AdTouchesCols.adId} AS ad_id, t.${AdTouchesCols.sourceType} AS source_type, '
      't.${AdTouchesCols.touchedAt} AS touched_at, '
      'COALESCE((SELECT o.${AdObjectsCols.name} FROM ${Tables.adObjects} o WHERE o.${AdObjectsCols.level} = \'ad\' '
      'AND o.${AdObjectsCols.metaId} = t.${AdTouchesCols.adId} LIMIT 1), '
      "NULLIF(TRIM(t.${AdTouchesCols.headline}), ''), t.${AdTouchesCols.adId}) AS label, "
      '(t.$_id IS NOT NULL AND ('
      'EXISTS (SELECT 1 FROM ${Tables.visits} v WHERE v.${VisitsCols.contactId} = b.${PaymentsCols.contactId} '
      'AND v.$_del IS NULL AND ${_jd('v.${VisitsCols.visitedAt}')} < ${_jd('t.${AdTouchesCols.touchedAt}')}) '
      'OR EXISTS (SELECT 1 FROM ${Tables.queueTickets} q WHERE q.${QueueTicketsCols.contactId} = b.${PaymentsCols.contactId} '
      'AND q.$_del IS NULL AND ${_jd('q.$_created')} < ${_jd('t.${AdTouchesCols.touchedAt}')}) '
      'OR EXISTS (SELECT 1 FROM ${Tables.payments} x WHERE x.${PaymentsCols.contactId} = b.${PaymentsCols.contactId} '
      "AND x.${PaymentsCols.kind} IN ('payment', 'deposit') "
      'AND ${_jd('x.${PaymentsCols.paidAt}')} < ${_jd('t.${AdTouchesCols.touchedAt}')}))) AS known '
      'FROM bs JOIN ${Tables.payments} b ON b.$_id = bs.base_id '
      'LEFT JOIN ${Tables.contacts} c ON c.$_id = b.${PaymentsCols.contactId} '
      'LEFT JOIN ${Tables.adTouches} t ON t.$_id = c.${ContactsCols.firstTouchId}';

  /// The runs of every payer of the period (in reports or recent), with their flow's names and whether a visit or an
  /// arrived queue ticket came before the entry (R1.2). Only runs the rules can ever count (reached, not a test, in a
  /// counted group) are read; the rules pick the eligible ones among them.
  static String get runs =>
      'WITH r AS ($_money), ps AS (SELECT DISTINCT b.${PaymentsCols.contactId} AS cid FROM r '
      'JOIN ${Tables.payments} b ON b.$_id = r.base_id) '
      'SELECT fr.${FlowRunsCols.contactId} AS cid, fr.$_id AS id, fr.${FlowRunsCols.flowId} AS flow_id, '
      "COALESCE(f.${FlowsCols.nameEn}, '') AS name_en, COALESCE(f.${FlowsCols.nameAr}, '') AS name_ar, "
      "COALESCE(fr.${FlowRunsCols.reportGroup}, 'care') AS report_group, fr.${FlowRunsCols.enteredAt} AS entered_at, "
      'fr.${FlowRunsCols.reachedAt} IS NOT NULL AS reached, COALESCE(fr.${FlowRunsCols.isTest}, 0) AS is_test, '
      '(EXISTS (SELECT 1 FROM ${Tables.visits} v WHERE v.${VisitsCols.contactId} = fr.${FlowRunsCols.contactId} '
      'AND v.$_del IS NULL AND ${_jd('v.${VisitsCols.visitedAt}')} < ${_jd('fr.${FlowRunsCols.enteredAt}')}) '
      'OR EXISTS (SELECT 1 FROM ${Tables.queueTickets} q WHERE q.${QueueTicketsCols.contactId} = fr.${FlowRunsCols.contactId} '
      'AND q.$_del IS NULL AND ${_jd('q.${QueueTicketsCols.arrivedAt}')} < ${_jd('fr.${FlowRunsCols.enteredAt}')})) AS back '
      'FROM ps JOIN ${Tables.flowRuns} fr ON fr.${FlowRunsCols.contactId} = ps.cid '
      'LEFT JOIN ${Tables.flows} f ON f.$_id = fr.${FlowRunsCols.flowId} '
      'WHERE fr.${FlowRunsCols.enteredAt} IS NOT NULL AND fr.${FlowRunsCols.reachedAt} IS NOT NULL '
      'AND COALESCE(fr.${FlowRunsCols.isTest}, 0) = 0 '
      "AND COALESCE(fr.${FlowRunsCols.reportGroup}, 'care') IN ('new_leads', 'bring_back', 'next_treatment')";

  /// Message cost (µUSD) per month of the period's days (R9).
  static const String messageCost =
      'SELECT substr(${FlowStepStatsCols.day}, 1, 7) AS month, SUM(COALESCE(${FlowStepStatsCols.costUsdMicro}, 0)) AS usd '
      'FROM ${Tables.flowStepStats} WHERE substr(${FlowStepStatsCols.day}, 1, 10) >= ?3 '
      'AND substr(${FlowStepStatsCols.day}, 1, 10) <= ?4 GROUP BY 1';

  /// The clinic's monthly rates into its currency (the USD ones convert message cost).
  static const String rates =
      'SELECT ${AdFxRatesCols.month} AS month, ${AdFxRatesCols.fromCurrency} AS from_ccy, '
      '${AdFxRatesCols.toCurrency} AS to_ccy, ${AdFxRatesCols.ratePpm} AS rate FROM ${Tables.adFxRates}';

  /// The clinic's currency and zone, and its test numbers (R10).
  static const String clinic =
      'SELECT (SELECT ${OrganizationsCols.currency} FROM ${Tables.organizations} LIMIT 1) AS currency, '
      '(SELECT ${OrganizationsCols.timezone} FROM ${Tables.organizations} LIMIT 1) AS zone, '
      '(SELECT ${MessagingSettingsCols.testNumbers} FROM ${Tables.messagingSettings} '
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1) AS tests';

  /// The server's prepared months of "Synapse earned you" (reports.money_ads only receives them).
  static const String months =
      'SELECT ${GrowthMonthsCols.month} AS month, ${GrowthMonthsCols.part} AS part, '
      '${GrowthMonthsCols.amountMinor} AS amount, ${GrowthMonthsCols.people} AS people, '
      '${GrowthMonthsCols.details} AS details FROM ${Tables.growthMonths} '
      "WHERE ${GrowthMonthsCols.kind} = 'earned' ORDER BY ${GrowthMonthsCols.month}";

  /// Names and codes of people behind the figures.
  static String people(int n) =>
      'SELECT $_id AS id, ${ContactsCols.code} AS code, ${ContactsCols.fullName} AS name FROM ${Tables.contacts} '
      'WHERE $_id IN (${List<String>.filled(n, '?').join(', ')})';

  /// Re-emits whenever a table the card reads changes.
  static const String changes =
      'SELECT (SELECT COUNT(*) FROM ${Tables.payments}) + (SELECT COUNT(*) FROM ${Tables.flowRuns}) '
      '+ (SELECT COUNT(*) FROM ${Tables.contacts}) + (SELECT COUNT(*) FROM ${Tables.appointments}) '
      '+ (SELECT COUNT(*) FROM ${Tables.visits}) + (SELECT COUNT(*) FROM ${Tables.queueTickets}) '
      '+ (SELECT COUNT(*) FROM ${Tables.invoices}) + (SELECT COUNT(*) FROM ${Tables.flowStepStats}) '
      '+ (SELECT COUNT(*) FROM ${Tables.adFxRates}) + (SELECT COUNT(*) FROM ${Tables.adSpendDays}) '
      '+ (SELECT COUNT(*) FROM ${Tables.growthMonths}) + (SELECT COUNT(*) FROM ${Tables.growthSettings}) '
      '+ (SELECT COUNT(*) FROM ${Tables.adTouches}) AS n';
}
