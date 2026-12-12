import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/cols/ad_cols.dart';
import 'package:synapse/core/db/cols/billing_cols.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/cols/organizations_cols.dart';
import 'package:synapse/core/db/cols/visits_cols.dart';
import 'package:synapse/core/db/tables.dart';

/// The local queries of Reports › From ad to cash (specs/018 research R22–R23): the same rules as the server's
/// `ads_report` over the synced tables, so the report works offline. People are grouped per person first (one row
/// each with their bucket, first-touch moment, booking, arrival and money); the figures are summed in Dart
/// (`AdFiguresRules`) with integer arithmetic. `?1` and `?2` are the period's first and after-last instants (UTC,
/// the clinic's midnights); `?3` / `?4` its first and last day (`YYYY-MM-DD`, the ad account's days).
abstract final class AdReportSql {
  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;
  static const String _at = AdTouchesCols.touchedAt;

  /// The bucket of a touch `t`: an ad of a connected account, a boosted post, another account's ad, or no ad.
  static const String _bucket =
      'CASE WHEN t.${AdTouchesCols.adId} IS NULL THEN \'direct\' '
      'WHEN EXISTS (SELECT 1 FROM ${Tables.adObjects} o WHERE o.${AdObjectsCols.level} = \'ad\' '
      'AND o.${AdObjectsCols.metaId} = t.${AdTouchesCols.adId}) THEN \'ad\' '
      "WHEN t.${AdTouchesCols.sourceType} = 'post' THEN 'post' ELSE 'not_connected' END";

  /// A person's payments, deposits and refunds from their anchor on (credit use and opening balances never count).
  static const String _money =
      "x.${PaymentsCols.kind} IN ('payment', 'deposit', 'refund') "
      'AND julianday(x.${PaymentsCols.paidAt}) >= julianday(p.anchor)';

  /// A coarse cut of a timestamp column to the period (a day of margin each side) that its own index can serve; the
  /// julianday tests beside it decide exactly (no index can serve those).
  static String _cut(String col) => "$col >= date(?1, '-1 day') AND $col < date(?2, '+2 day')";

  static String _inPeriod(String col) =>
      '${_cut(col)} AND julianday($col) >= julianday(?1) AND julianday($col) < julianday(?2)';

  /// One row per person of the period: their first ad touch in it (deleted and merged people never count), people
  /// with no ad whose first message is in it ("direct"), and people with no touch at all recorded in it
  /// ("unknown"); whether they were known before the touch (a visit, a queue ticket, a payment or deposit), booked
  /// or came at or after it, and their payments, deposits and refunds from it on: in 90 days and in total.
  static final String people =
      'WITH live AS (SELECT $_id, ${ContactsCols.code}, ${ContactsCols.fullName}, ${ContactsCols.firstTouchId}, '
      '${CommonCols.createdAt} FROM ${Tables.contacts} WHERE $_del IS NULL AND +${ContactsCols.mergedIntoId} IS NULL '
      "AND COALESCE(${ContactsCols.lifecycle}, '') <> 'merged'), "
      'p0 AS ('
      'SELECT c.$_id AS cid, c.${ContactsCols.code} AS code, c.${ContactsCols.fullName} AS name, t.$_at AS anchor, '
      't.${AdTouchesCols.adId} AS ad_id, $_bucket AS bucket '
      'FROM live c JOIN ${Tables.adTouches} t ON t.$_id = c.${ContactsCols.firstTouchId} '
      'WHERE ${_cut('t.$_at')} AND julianday(t.$_at) >= julianday(?1) AND julianday(t.$_at) < julianday(?2) '
      'UNION ALL '
      'SELECT c.$_id, c.${ContactsCols.code}, c.${ContactsCols.fullName}, d.at, NULL, \'direct\' FROM live c '
      'JOIN (SELECT ${AdTouchesCols.contactId} AS cid, MIN($_at) AS at FROM ${Tables.adTouches} '
      'WHERE ${AdTouchesCols.adId} IS NULL GROUP BY ${AdTouchesCols.contactId}) d ON d.cid = c.$_id '
      'WHERE c.${ContactsCols.firstTouchId} IS NULL AND julianday(d.at) >= julianday(?1) '
      'AND julianday(d.at) < julianday(?2) '
      'UNION ALL '
      "SELECT c.$_id, c.${ContactsCols.code}, c.${ContactsCols.fullName}, c.${CommonCols.createdAt}, NULL, 'unknown' "
      'FROM live c WHERE ${_cut('c.${CommonCols.createdAt}')} AND c.${ContactsCols.firstTouchId} IS NULL '
      'AND julianday(c.${CommonCols.createdAt}) >= julianday(?1) AND julianday(c.${CommonCols.createdAt}) < julianday(?2) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.adTouches} x WHERE x.${AdTouchesCols.contactId} = c.$_id)) '
      'SELECT p.cid AS cid, p.code AS code, p.name AS name, p.anchor AS anchor, p.ad_id AS ad_id, p.bucket AS bucket, '
      "(p.bucket NOT IN ('direct', 'unknown') AND ("
      'EXISTS (SELECT 1 FROM ${Tables.visits} v WHERE v.${VisitsCols.contactId} = p.cid AND v.$_del IS NULL '
      'AND julianday(v.${VisitsCols.visitedAt}) < julianday(p.anchor)) '
      'OR EXISTS (SELECT 1 FROM ${Tables.queueTickets} q WHERE q.${QueueTicketsCols.contactId} = p.cid '
      'AND q.$_del IS NULL AND julianday(q.${CommonCols.createdAt}) < julianday(p.anchor)) '
      'OR EXISTS (SELECT 1 FROM ${Tables.payments} m WHERE m.${PaymentsCols.contactId} = p.cid '
      "AND m.${PaymentsCols.kind} IN ('payment', 'deposit') "
      'AND julianday(m.${PaymentsCols.paidAt}) < julianday(p.anchor)))) AS was_known, '
      'EXISTS (SELECT 1 FROM ${Tables.appointments} a WHERE a.${AppointmentsCols.contactId} = p.cid '
      'AND a.$_del IS NULL AND ${ApptStates.isBookingA} '
      'AND julianday(a.${CommonCols.createdAt}) >= julianday(p.anchor)) AS booked, '
      'EXISTS (SELECT 1 FROM ${Tables.queueTickets} q WHERE q.${QueueTicketsCols.contactId} = p.cid '
      'AND q.$_del IS NULL AND julianday(q.${CommonCols.createdAt}) >= julianday(p.anchor)) AS came, '
      '(SELECT COALESCE(SUM(x.${PaymentsCols.amountMinor}), 0) FROM ${Tables.payments} x '
      'WHERE x.${PaymentsCols.contactId} = p.cid AND $_money '
      'AND julianday(x.${PaymentsCols.paidAt}) < julianday(p.anchor) + 90) AS paid_90, '
      '(SELECT COALESCE(SUM(x.${PaymentsCols.amountMinor}), 0) FROM ${Tables.payments} x '
      'WHERE x.${PaymentsCols.contactId} = p.cid AND $_money) AS paid_total '
      'FROM p0 p';

  /// Touches of the period per bucket and ad (conversations: people already known included).
  static String get touches =>
      'SELECT $_bucket AS bucket, t.${AdTouchesCols.adId} AS ad_id, COUNT(*) AS n FROM ${Tables.adTouches} t '
      'WHERE ${_inPeriod('t.$_at')} GROUP BY 1, 2';

  /// People whose later touch in the period was an ad other than their first ("also touched", never in totals).
  static String get alsoTouched =>
      'SELECT t.${AdTouchesCols.adId} AS ad_id, COUNT(DISTINCT t.${AdTouchesCols.contactId}) AS n '
      'FROM ${Tables.adTouches} t JOIN ${Tables.contacts} c ON c.$_id = t.${AdTouchesCols.contactId} '
      'AND c.$_del IS NULL AND +c.${ContactsCols.mergedIntoId} IS NULL '
      'JOIN ${Tables.adTouches} f ON f.$_id = c.${ContactsCols.firstTouchId} '
      'WHERE t.${AdTouchesCols.adId} IS NOT NULL AND t.$_id <> f.$_id '
      'AND (f.${AdTouchesCols.adId} IS NULL OR f.${AdTouchesCols.adId} <> t.${AdTouchesCols.adId}) '
      'AND ${_inPeriod('t.$_at')} GROUP BY t.${AdTouchesCols.adId}';

  /// Spend per ad and month of the period's days, with Meta's conversations (null when Meta gave none).
  static const String spend =
      'SELECT d.${AdSpendDaysCols.adMetaId} AS ad_id, substr(d.${AdSpendDaysCols.day}, 1, 7) AS month, '
      'a.${AdAccountsCols.currency} AS currency, SUM(d.${AdSpendDaysCols.spendMinor}) AS spend, '
      'SUM(d.${AdSpendDaysCols.metaConversations}) AS meta, MAX(d.${AdSpendDaysCols.day}) AS last_day '
      'FROM ${Tables.adSpendDays} d LEFT JOIN ${Tables.adAccounts} a ON a.$_id = d.${AdSpendDaysCols.accountId} '
      'WHERE substr(d.${AdSpendDaysCols.day}, 1, 10) >= ?3 AND substr(d.${AdSpendDaysCols.day}, 1, 10) <= ?4 '
      'GROUP BY 1, 2, 3';

  static const String objects =
      'SELECT ${AdObjectsCols.level} AS level, ${AdObjectsCols.metaId} AS meta_id, '
      '${AdObjectsCols.parentMetaId} AS parent, ${AdObjectsCols.name} AS name, '
      '${AdObjectsCols.removedAtMeta} AS removed FROM ${Tables.adObjects}';

  static const String rates =
      'SELECT ${AdFxRatesCols.month} AS month, ${AdFxRatesCols.fromCurrency} AS from_ccy, '
      '${AdFxRatesCols.toCurrency} AS to_ccy, ${AdFxRatesCols.ratePpm} AS rate FROM ${Tables.adFxRates}';

  /// The connection, the connected accounts' currencies and zones, and the clinic's currency and zone.
  static const String connection =
      'SELECT (SELECT ${AdSettingsCols.mode} FROM ${Tables.adSettings} WHERE $_del IS NULL '
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1) AS mode, '
      '(SELECT ${AdSettingsCols.state} FROM ${Tables.adSettings} WHERE $_del IS NULL '
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1) AS state, '
      '(SELECT ${AdSettingsCols.spendUpdatedAt} FROM ${Tables.adSettings} WHERE $_del IS NULL '
      'ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1) AS spend_updated_at, '
      "(SELECT group_concat(${AdAccountsCols.currency}, ',') FROM ${Tables.adAccounts} "
      "WHERE ${AdAccountsCols.state} = 'connected') AS currencies, "
      "(SELECT group_concat(${AdAccountsCols.timezoneName}, ',') FROM ${Tables.adAccounts} "
      "WHERE ${AdAccountsCols.state} = 'connected') AS zones, "
      '(SELECT ${OrganizationsCols.currency} FROM ${Tables.organizations} LIMIT 1) AS clinic_currency, '
      '(SELECT ${OrganizationsCols.timezone} FROM ${Tables.organizations} LIMIT 1) AS clinic_zone';

  /// Money collected per service from the people whose ids fill the `IN (…)` list ([marks] is "?, ?, …"): each
  /// invoice's payments, deposits and refunds, capped at its total, split over its lines in proportion to their
  /// totals. Voided invoices never count. Most money first, 12 services.
  static String services(String marks) =>
      "SELECT COALESCE(l.${InvoiceLinesCols.itemId}, '') AS item_id, "
      'MAX(l.${InvoiceLinesCols.description}) AS name, '
      'COUNT(DISTINCT i.${InvoicesCols.contactId}) AS people, '
      'SUM(CASE WHEN i.${InvoicesCols.totalMinor} > 0 THEN '
      '(l.${InvoiceLinesCols.totalMinor} * MAX(MIN(COALESCE(p.paid, 0), i.${InvoicesCols.totalMinor}), 0)) '
      '/ i.${InvoicesCols.totalMinor} ELSE 0 END) AS collected '
      'FROM ${Tables.invoiceLines} l JOIN ${Tables.invoices} i ON i.$_id = l.${InvoiceLinesCols.invoiceId} '
      'LEFT JOIN (SELECT ${PaymentsCols.invoiceId} AS invoice_id, SUM(${PaymentsCols.amountMinor}) AS paid '
      "FROM ${Tables.payments} WHERE ${PaymentsCols.kind} IN ('payment', 'deposit', 'refund') "
      'AND ${PaymentsCols.invoiceId} IS NOT NULL GROUP BY ${PaymentsCols.invoiceId}) p ON p.invoice_id = i.$_id '
      'WHERE i.${InvoicesCols.contactId} IN ($marks) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.${InvoiceVoidsCols.invoiceId} = i.$_id) '
      'GROUP BY 1 HAVING collected > 0 ORDER BY collected DESC LIMIT 12';

  /// Re-emits whenever a table the report reads changes (the report is then worked out again).
  static const String changes =
      'SELECT (SELECT COUNT(*) FROM ${Tables.adSpendDays}) + (SELECT COUNT(*) FROM ${Tables.adObjects}) '
      '+ (SELECT COUNT(*) FROM ${Tables.adFxRates}) + (SELECT COUNT(*) FROM ${Tables.adTouches}) '
      '+ (SELECT COUNT(*) FROM ${Tables.adSettings}) + (SELECT COUNT(*) FROM ${Tables.adAccounts}) '
      '+ (SELECT COUNT(*) FROM ${Tables.contacts}) + (SELECT COUNT(*) FROM ${Tables.payments}) '
      '+ (SELECT COUNT(*) FROM ${Tables.appointments}) + (SELECT COUNT(*) FROM ${Tables.queueTickets}) '
      '+ (SELECT COUNT(*) FROM ${Tables.visits}) AS n';
}
