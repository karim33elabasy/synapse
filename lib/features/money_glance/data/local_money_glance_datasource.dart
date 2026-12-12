import 'dart:async';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/money_glance/domain/money_glance.dart';
import 'package:synapse/features/reports/data/report_row_reader.dart';
import 'package:synapse/features/reports/domain/report_source.dart';
import 'package:synapse/features/reports/domain/rules/income_parts.dart';
import 'package:synapse/features/reports/domain/specs/spec_kit.dart';

/// Reads the owner's money view and the "Visits not invoiced" list from the synced local tables
/// (accounts round 2). The figures come through the Reports' [ReportSource], so they match the reports.
class LocalMoneyGlanceDatasource {
  const LocalMoneyGlanceDatasource({required this.db, required this.reports});

  final AppDatabase db;
  final ReportSource reports;

  /// A non-void invoice of the ticket's appointment or of its visit.
  static const String _billed =
      'NOT EXISTS (SELECT 1 FROM ${Tables.invoices} i WHERE '
      '(i.appointment_id = t.appointment_id OR i.visit_id = v.id) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} x WHERE x.invoice_id = i.id))';

  /// A done ticket whose visit was cancelled as recorded in error is not "left unbilled".
  static const String _notCancelled =
      '(v.id IS NOT NULL OR NOT EXISTS (SELECT 1 FROM ${Tables.visits} cv '
      'WHERE cv.appointment_id = t.appointment_id AND cv.deleted_at IS NOT NULL))';

  static const String _itemsTotal =
      'COALESCE((SELECT SUM(vi.qty * COALESCE(ci.default_price_minor, 0)) FROM ${Tables.visitItems} vi '
      'LEFT JOIN ${Tables.catalogItems} ci ON ci.id = vi.item_id '
      'WHERE vi.visit_id = v.id AND vi.deleted_at IS NULL), 0)';

  /// Everyone who left the room between two days with no invoice, and visits recorded without a
  /// queue ticket that were never invoiced (`?1` from, `?2` to, `?3` branch or null).
  static const String notInvoicedSql =
      '''
SELECT t.date AS day, t.appointment_id, t.contact_id, t.doctor_id, t.branch_id,
       c.full_name AS patient_name, c.phone_e164 AS phone, v.id AS visit_id,
       $_itemsTotal AS items_total
FROM ${Tables.queueTickets} t
LEFT JOIN ${Tables.visits} v ON v.appointment_id = t.appointment_id AND v.deleted_at IS NULL
LEFT JOIN ${Tables.contacts} c ON c.id = t.contact_id
WHERE t.date BETWEEN ?1 AND ?2 AND (?3 IS NULL OR t.branch_id = ?3)
  AND t.status = 'done' AND t.deleted_at IS NULL AND $_billed
  AND $_notCancelled
UNION ALL
SELECT substr(v.visited_at, 1, 10) AS day, v.appointment_id, v.contact_id, v.doctor_id, v.branch_id,
       c.full_name AS patient_name, c.phone_e164 AS phone, v.id AS visit_id,
       $_itemsTotal AS items_total
FROM ${Tables.visits} v
LEFT JOIN ${Tables.contacts} c ON c.id = v.contact_id
WHERE v.deleted_at IS NULL AND substr(v.visited_at, 1, 10) BETWEEN ?1 AND ?2
  AND (?3 IS NULL OR v.branch_id = ?3)
  AND NOT EXISTS (SELECT 1 FROM ${Tables.queueTickets} q WHERE v.appointment_id IS NOT NULL
                  AND q.appointment_id = v.appointment_id AND q.deleted_at IS NULL)
  AND NOT EXISTS (SELECT 1 FROM ${Tables.invoices} i WHERE
                  (i.visit_id = v.id OR (v.appointment_id IS NOT NULL AND i.appointment_id = v.appointment_id))
                  AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} x WHERE x.invoice_id = i.id))
ORDER BY day, patient_name
''';

  static const String _review =
      "SELECT SUM(CASE WHEN status = 'open' THEN 1 ELSE 0 END) AS open, "
      "SUM(CASE WHEN status = 'open' AND json_extract(details, '\$.held') IN (1, 'true') THEN 1 ELSE 0 END) "
      'AS held FROM ${Tables.reviewFlags}';

  /// What the clinic owes each vendor (bills on account minus payments), only the positive balances.
  static const String _vendorsOwed =
      'SELECT COALESCE(SUM(CASE WHEN owed > 0 THEN owed ELSE 0 END), 0) AS owed FROM ('
      'SELECT COALESCE((SELECT SUM(b.amount_minor) FROM ${Tables.vendorBills} b WHERE b.vendor_id = v.id), 0) '
      '- COALESCE((SELECT SUM(e.amount_minor) FROM ${Tables.expenses} e WHERE e.vendor_id = v.id '
      'AND e.pays_vendor = 1), 0) AS owed FROM ${Tables.vendors} v)';

  /// One row of every table the view reads, so a change to any of them works it out again.
  static const String changes =
      'SELECT (SELECT 1 FROM ${Tables.payments} LIMIT 1) AS a, (SELECT 1 FROM ${Tables.invoices} LIMIT 1) AS b, '
      '(SELECT 1 FROM ${Tables.invoiceVoids} LIMIT 1) AS c, (SELECT 1 FROM ${Tables.expenses} LIMIT 1) AS d, '
      '(SELECT 1 FROM ${Tables.cashDayClosings} LIMIT 1) AS e, (SELECT 1 FROM ${Tables.queueTickets} LIMIT 1) AS f, '
      '(SELECT 1 FROM ${Tables.visits} LIMIT 1) AS g, (SELECT 1 FROM ${Tables.visitItems} LIMIT 1) AS h, '
      '(SELECT 1 FROM ${Tables.reviewFlags} LIMIT 1) AS i, (SELECT 1 FROM ${Tables.vendorBills} LIMIT 1) AS j, '
      '(SELECT 1 FROM ${Tables.doctorEarnings} LIMIT 1) AS k';

  Stream<void> watchChanges() => db.watch(changes).map((_) {});

  Future<List<NotInvoicedVisit>> notInvoiced(
    String fromDay,
    String toDay, {
    String? branchId,
  }) async => <NotInvoicedVisit>[
    for (final DbRow r in await db.getAll(notInvoicedSql, <Object?>[fromDay, toDay, branchId]))
      ?notInvoicedOf(r),
  ];

  /// One row, or null for a recorded visit with nothing to bill (a free follow-up).
  static NotInvoicedVisit? notInvoicedOf(DbRow r) {
    final String? visitId = Rows.orNull(r['visit_id']);
    final int expected = Rows.int_(r['items_total']);
    if (visitId != null && expected <= 0) {
      return null;
    }
    final String? appt = Rows.orNull(r['appointment_id']);
    return NotInvoicedVisit(
      key: visitId ?? appt ?? '${r['contact_id']}-${r['day']}',
      day: Rows.s(r['day']),
      contactId: Rows.s(r['contact_id']),
      patientName: Rows.s(r['patient_name']),
      phone: Rows.orNull(r['phone']),
      state: visitId == null ? NotInvoicedState.notRecorded : NotInvoicedState.recordedNotBilled,
      visitId: visitId,
      appointmentId: appt,
      doctorId: Rows.s(r['doctor_id']),
      branchId: Rows.s(r['branch_id']),
      expectedMinor: expected,
    );
  }

  Future<ReviewCounts> review() async {
    final List<DbRow> r = await db.getAll(_review);
    if (r.isEmpty) {
      return const ReviewCounts();
    }
    return ReviewCounts(open: Rows.int_(r.first['open']), held: Rows.int_(r.first['held']));
  }

  /// Non-cash payments of the period whose method had no destination account.
  Future<UnassignedCollections> unassigned(String fromDay, String toDay, {String? branchId}) async {
    final List<DbRow> r = await db.getAll(
      'SELECT COUNT(*) AS n, COALESCE(SUM(p.amount_minor), 0) AS total FROM ${Tables.payments} p '
      'JOIN ${Tables.paymentMethods} m ON m.id = p.payment_method_id '
      "WHERE m.kind <> 'cash' AND p.account_id IS NULL "
      'AND substr(p.paid_at, 1, 10) BETWEEN ?1 AND ?2 AND (?3 IS NULL OR p.branch_id = ?3)',
      <Object?>[fromDay, toDay, branchId],
    );
    return r.isEmpty
        ? const UnassignedCollections()
        : UnassignedCollections(
            count: Rows.int_(r.first['n']),
            totalMinor: Rows.int_(r.first['total']),
          );
  }

  Future<int> vendorsOwed() async {
    final List<DbRow> r = await db.getAll(_vendorsOwed);
    return r.isEmpty ? 0 : Rows.int_(r.first['owed']);
  }

  /// The whole view of `fromDay..toDay` for one branch or all of them.
  Future<MoneyGlance> glance(String fromDay, String toDay, {String? branchId}) async {
    final PayLedger ledger = DoctorShares.ofBranch(
      await reports.payLedger(toDay, fromDay: earnedFrom(fromDay)),
      branchId,
    );
    return MoneyGlance.build(
      fromDay: fromDay,
      toDay: toDay,
      income: await reports.income(fromDay, toDay, branchId: branchId),
      lines: await reports.serviceLines(fromDay, toDay, branchId: branchId),
      expenses: await reports.expenses(fromDay, toDay, branchId: branchId),
      debts: await reports.debts(toDay, branchId: branchId),
      doctorsMinor: DoctorShares.statements(
        ledger,
        fromDay,
        toDay,
      ).fold(0, (int a, Statement s) => a + DoctorShares.earned(s)),
      cashDays: await reports.cashDays(fromDay, toDay, branchId: branchId),
      notInvoiced: await notInvoiced(fromDay, toDay, branchId: branchId),
      review: await review(),
      vendorsOwedMinor: await vendorsOwed(),
      unassigned: await unassigned(fromDay, toDay, branchId: branchId),
    );
  }
}
