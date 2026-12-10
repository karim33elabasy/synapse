import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/doctor_pay_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/doctor_pay/data/doctor_pay_rows.dart';
import 'package:synapse/features/doctor_pay/data/local_doctor_pay_datasource.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/doctor_pay_calculator.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';

/// A read inside a transaction or on the database.
typedef PayRead = Future<List<DbRow>> Function(String sql, [List<Object?> parameters]);

/// Writes doctors' earnings inside the transaction that writes the money (constitution III,
/// specs/015 T025): a payment, credit use or refund on the collection basis, an invoice issued or
/// voided on the production basis, and a lab bill linked to a line. Every row comes from
/// [DoctorPayCalculator] and has a deterministic id, so a second run (or a second PC) adds nothing.
class EarningsHook {
  const EarningsHook({required this.orgId});

  final String orgId;

  DoctorPayCalculator get _calc => DoctorPayCalculator(orgId: orgId);

  /// The clinic day (`yyyy-MM-dd`) of a stored instant.
  static String clinicDay(String? stamp) {
    final DateTime? at = DateTime.tryParse(stamp ?? '');
    if (at == null) {
      return '';
    }
    final ClinicNow c = ClinicTime.at(at, ClinicTime.clinicZone);
    return PayDay.of(c.date);
  }

  /// A stored-instant bound safely before the clinic day [day] starts (time zones are within a
  /// day of UTC); rows are then filtered by [clinicDay].
  static String dayStartUtc(String day) => PayDay.add(day, -1);

  /// No plan anywhere: nothing to work out (the common case before the owner sets pay).
  static Future<bool> _noPlans(PayRead read) async =>
      (await read('SELECT 1 AS x FROM ${Tables.doctorPayPlans} WHERE deleted_at IS NULL LIMIT 1'))
          .isEmpty;

  /// SQL true when the invoice bound to `?` (twice) is a long-treatment case: it has an instalment
  /// agreement, or it is an invoice of a treatment plan with an agreement or earning terms. The
  /// server books those earnings by the case's earning mode (specs/032 §E), so the PC writes none.
  static const String caseInvoiceSql =
      'EXISTS (SELECT 1 FROM ${Tables.paymentSchedules} s WHERE s.invoice_id = ?) OR EXISTS ('
      'SELECT 1 FROM ${Tables.invoices} ci JOIN ${Tables.treatmentPlanItems} ct '
      'ON ct.visit_id = ci.visit_id AND ct.deleted_at IS NULL '
      'JOIN ${Tables.treatmentPlans} cp ON cp.id = ct.plan_id AND cp.deleted_at IS NULL '
      'WHERE ci.id = ? AND ci.visit_id IS NOT NULL AND (cp.earning_mode IS NOT NULL '
      'OR cp.doctor_fee_minor IS NOT NULL '
      'OR EXISTS (SELECT 1 FROM ${Tables.paymentSchedules} cs WHERE cs.treatment_plan_id = cp.id) '
      'OR EXISTS (SELECT 1 FROM ${Tables.treatmentPlanItems} cf WHERE cf.plan_id = cp.id '
      'AND cf.deleted_at IS NULL AND cf.doctor_fee_minor IS NOT NULL)))';

  /// Whether [invoiceId] is a long-treatment case (see [caseInvoiceSql]).
  static Future<bool> isCase(PayRead read, String invoiceId) async => (await read(
    'SELECT 1 AS x WHERE $caseInvoiceSql',
    <Object?>[invoiceId, invoiceId],
  )).isNotEmpty;

  /// The invoice with its lines (and each line's category), or null when it is not there.
  static Future<PayInvoice?> invoice(PayRead read, String invoiceId) async {
    final List<DbRow> inv = await read(
      'SELECT id, branch_id, issued_at FROM ${Tables.invoices} WHERE id = ?',
      <Object?>[invoiceId],
    );
    if (inv.isEmpty) {
      return null;
    }
    final List<DbRow> rows = await read(
      'SELECT l.*, ci.department_id AS category_id FROM ${Tables.invoiceLines} l '
      'LEFT JOIN ${Tables.catalogItems} ci ON ci.id = l.item_id '
      'WHERE l.invoice_id = ? ORDER BY l.sort',
      <Object?>[invoiceId],
    );
    int n(Object? v) => DoctorPayRows.intOf(v);
    return PayInvoice(
      id: invoiceId,
      branchId: DoctorPayRows.text(inv.first['branch_id']),
      issuedOn: clinicDay(inv.first['issued_at'] as String?),
      lines: <PayLine>[
        for (final DbRow r in rows)
          PayLine(
            id: r['id']! as String,
            doctorId: r['doctor_id'] as String?,
            assistantId: r['assistant_id'] as String?,
            itemId: r['item_id'] as String?,
            categoryId: r['category_id'] as String?,
            qty: n(r['qty']) == 0 ? 1 : n(r['qty']),
            unitPriceMinor: n(r['unit_price_minor']),
            discountMinor: n(r['discount_minor']),
            invoiceDiscountShareMinor: n(r['invoice_discount_share_minor']),
            totalMinor: n(r['total_minor']),
            externalCostMinor: n(r['external_cost_minor']),
          ),
      ],
    );
  }

  /// The plans and rules of everyone who earns on [inv].
  static Future<(List<PayPlan>, List<PayRule>)> plansFor(PayRead read, PayInvoice inv) async {
    final Set<String> who = <String>{
      for (final PayLine l in inv.lines) ...<String>[?l.doctorId, ?l.assistantId],
    };
    if (who.isEmpty) {
      return (const <PayPlan>[], const <PayRule>[]);
    }
    final String marks = List<String>.filled(who.length, '?').join(',');
    final List<PayPlan> plans = (await read(
      'SELECT * FROM ${Tables.doctorPayPlans} WHERE deleted_at IS NULL AND doctor_id IN ($marks)',
      who.toList(),
    )).map(DoctorPayRows.plan).toList();
    if (plans.isEmpty) {
      return (plans, const <PayRule>[]);
    }
    final String pm = List<String>.filled(plans.length, '?').join(',');
    final List<PayRule> rules = (await read(
      'SELECT * FROM ${Tables.doctorPayRules} WHERE deleted_at IS NULL AND plan_id IN ($pm)',
      <Object?>[for (final PayPlan p in plans) p.id],
    )).map(DoctorPayRows.rule).toList();
    return (plans, rules);
  }

  /// The money events on [invoiceId] in the order they happened.
  static Future<List<PayPayment>> events(PayRead read, String invoiceId) async {
    final List<DbRow> rows = await read(
      'SELECT p.id, p.kind, p.amount_minor, p.paid_at, p.reverses_payment_id, m.kind AS method_kind '
      'FROM ${Tables.payments} p LEFT JOIN ${Tables.paymentMethods} m ON m.id = p.payment_method_id '
      "WHERE p.invoice_id = ? AND p.kind IN ('payment', 'credit_use', 'refund') "
      'ORDER BY p.paid_at, CASE p.kind WHEN \'refund\' THEN 1 ELSE 0 END',
      <Object?>[invoiceId],
    );
    return <PayPayment>[for (final DbRow r in rows) _event(r)];
  }

  static PayPayment _event(DbRow r) => PayPayment(
    id: r['id']! as String,
    kind: switch (r['kind']) {
      'refund' => PayEventKind.refund,
      'credit_use' => PayEventKind.creditUse,
      _ => PayEventKind.payment,
    },
    amountMinor: DoctorPayRows.intOf(r['amount_minor']).abs(),
    paidOn: clinicDay(r['paid_at'] as String?),
    isCard: r['method_kind'] == 'card',
    reversesId: r['reverses_payment_id'] as String?,
  );

  /// The earning rows of one payment, credit use or refund (none for a deposit).
  Future<List<Earning>> rowsForPayment(
    PayRead read,
    String paymentId, {
    bool backfill = false,
  }) async {
    final List<DbRow> p = await read(
      'SELECT invoice_id FROM ${Tables.payments} WHERE id = ?',
      <Object?>[paymentId],
    );
    final String? invoiceId = p.isEmpty ? null : p.first['invoice_id'] as String?;
    if (invoiceId == null || await isCase(read, invoiceId)) {
      return const <Earning>[];
    }
    final PayInvoice? inv = await invoice(read, invoiceId);
    if (inv == null) {
      return const <Earning>[];
    }
    final (List<PayPlan> plans, List<PayRule> rules) = await plansFor(read, inv);
    if (plans.isEmpty) {
      return const <Earning>[];
    }
    final List<PayPayment> all = await events(read, invoiceId);
    final int at = all.indexWhere((PayPayment x) => x.id == paymentId);
    if (at < 0) {
      return const <Earning>[];
    }
    return _calc.earningsFor(
      payment: all[at],
      invoice: inv,
      plans: plans,
      rules: rules,
      earlier: all.sublist(0, at),
      backfill: backfill,
    );
  }

  /// After a payment row is inserted in [tx].
  Future<int> afterPayment(DbTransaction tx, String paymentId) async {
    if (await _noPlans(tx.getAll)) {
      return 0;
    }
    return LocalDoctorPayDatasource.insertEarnings(tx, await rowsForPayment(tx.getAll, paymentId));
  }

  /// After an invoice and its lines are inserted in [tx] (production basis).
  Future<int> afterInvoice(DbTransaction tx, String invoiceId) =>
      _production(tx, invoiceId, null, null);

  /// After a void is inserted in [tx]: takes back production-basis shares.
  Future<int> afterVoid(DbTransaction tx, String invoiceId, String voidId, String voidedAt) =>
      _production(tx, invoiceId, voidId, clinicDay(voidedAt));

  Future<int> _production(DbTransaction tx, String invoiceId, String? voidId, String? on) async {
    if (await _noPlans(tx.getAll) || await isCase(tx.getAll, invoiceId)) {
      return 0;
    }
    final PayInvoice? inv = await invoice(tx.getAll, invoiceId);
    if (inv == null) {
      return 0;
    }
    final (List<PayPlan> plans, List<PayRule> rules) = await plansFor(tx.getAll, inv);
    if (!plans.any((PayPlan p) => p.basis == PayBasis.production)) {
      return 0;
    }
    return LocalDoctorPayDatasource.insertEarnings(
      tx,
      _calc.productionEarnings(
        invoice: inv,
        plans: plans,
        rules: rules,
        voidId: voidId,
        voidedOn: on,
      ),
    );
  }

  /// After a lab bill linked to [lineId] is inserted in [tx]: the `cost_link` correction, dated on
  /// the bill's day [spentOn].
  Future<int> afterLabBill(
    DbTransaction tx, {
    required String expenseId,
    required String lineId,
    required int amountMinor,
    required String spentOn,
  }) async {
    if (await _noPlans(tx.getAll)) {
      return 0;
    }
    final List<DbRow> l = await tx.getAll(
      'SELECT invoice_id FROM ${Tables.invoiceLines} WHERE id = ?',
      <Object?>[lineId],
    );
    final PayInvoice? inv = l.isEmpty
        ? null
        : await invoice(tx.getAll, l.first['invoice_id']! as String);
    final PayLine? line = inv?.lines.where((PayLine x) => x.id == lineId).firstOrNull;
    if (inv == null || line == null) {
      return 0;
    }
    final (List<PayPlan> plans, List<PayRule> rules) = await plansFor(tx.getAll, inv);
    final List<Earning> before = (await tx.getAll(
      'SELECT * FROM ${Tables.doctorEarnings} WHERE ${DoctorEarningsCols.invoiceLineId} = ?',
      <Object?>[lineId],
    )).map(DoctorPayRows.earning).toList();
    final Earning? e = _calc.costLinkAdjustment(
      invoice: inv,
      line: line,
      bill: LabBill(id: expenseId, amountMinor: amountMinor, spentOn: spentOn),
      earnings: before,
      plans: plans,
      rules: rules,
    );
    return e == null ? 0 : LocalDoctorPayDatasource.insertEarnings(tx, <Earning>[e]);
  }

  /// After a linked lab bill is reversed: its `cost_link` rows are taken back on [on].
  Future<int> afterLabBillReversed(
    DbTransaction tx, {
    required String reversalId,
    required String originalId,
    required String on,
  }) async {
    final List<Earning> rows = (await tx.getAll(
      'SELECT * FROM ${Tables.doctorEarnings} WHERE ${DoctorEarningsCols.sourceId} = ? '
      "AND ${DoctorEarningsCols.source} = 'cost_link'",
      <Object?>[originalId],
    )).map(DoctorPayRows.earning).toList();
    return LocalDoctorPayDatasource.insertEarnings(tx, <Earning>[
      for (final Earning e in rows)
        Earning(
          id: _calc.earningId(reversalId, e.invoiceLineId, e.role),
          doctorId: e.doctorId,
          branchId: e.branchId,
          earnedOn: on,
          source: EarningSource.costLink,
          sourceId: reversalId,
          invoiceLineId: e.invoiceLineId,
          role: e.role,
          baseMinor: -e.baseMinor,
          costMinor: e.costMinor,
          ruleSource: e.ruleSource,
          rateKind: e.rateKind,
          rateValue: e.rateValue,
          planId: e.planId,
          shareMinor: -e.shareMinor,
        ),
    ]);
  }

  /// The lab or material cost of a new line from its item (R5): a fixed amount per unit, or a
  /// percent of the price before any discount.
  static Future<int> externalCost(
    DbTransaction tx, {
    required String? itemId,
    required int qty,
    required int unitPriceMinor,
  }) async {
    if (itemId == null) {
      return 0;
    }
    final DbRow? r = await tx.getOptional(
      'SELECT cost_kind, cost_value FROM ${Tables.catalogItems} WHERE id = ?',
      <Object?>[itemId],
    );
    final int v = DoctorPayRows.intOf(r?['cost_value']);
    return switch (r?['cost_kind']) {
      'fixed' => v * qty,
      'percent' => PayMath.ratio(qty * unitPriceMinor * v, 10000),
      _ => 0,
    };
  }
}
