import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/doctor_pay_cols.dart';
import 'package:synapse/core/db/cols/phase4_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/doctor_pay/data/doctor_pay_rows.dart';
import 'package:synapse/features/doctor_pay/data/earnings_hook.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_repo.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_order.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/domain/rules/statement_inputs.dart';

/// Doctor pay on the PC (specs/015): live queries over the synced rows, and writes the connector
/// sends through `merge_row` (plans, rules, shift marks), `record_doctor_earnings` and
/// `record_doctor_money` (both insert-only).
class LocalDoctorPayDatasource {
  LocalDoctorPayDatasource({
    required this.db,
    required this.identity,
    required this.clock,
    this.remoteOwed,
    this.remoteCaseDues,
    this.remoteSetLongMode,
  });

  /// Writes the clinic's default earning mode (`set_doctor_long_mode`); null: no server.
  final Future<void> Function(String? mode)? remoteSetLongMode;

  /// The clinic's default earning mode for long treatments (`organizations.settings`).
  Stream<EarningMode?> watchClinicLongMode() => db
      .watch(
        'SELECT settings FROM ${Tables.organizations} WHERE id = ?',
        parameters: <Object?>[identity.orgId],
      )
      .map((List<DbRow> rows) {
        final Object? raw = rows.isEmpty ? null : rows.first['settings'];
        try {
          final Object? j = raw is String ? jsonDecode(raw) : raw;
          return j is Map ? EarningMode.of(j['doctor_long_mode'] as String?) : null;
        } on FormatException {
          return null;
        }
      });

  /// Sets it on the server (it syncs back). False when offline or refused.
  Future<bool> setClinicLongMode(EarningMode? m) async {
    final Future<void> Function(String?)? remote = remoteSetLongMode;
    if (remote == null) {
      return false;
    }
    try {
      await remote(m?.wire);
      return true;
    } on Object {
      return false;
    }
  }

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  /// The doctor's unpaid lines worked out on the server (`doctor_owed_lines`), for a PC where the
  /// payments do not sync (a doctor's own): the local figure would call every invoice unpaid. Null:
  /// never asked (tests, or a build without the server).
  final Future<List<Map<String, dynamic>>> Function(String doctorId)? remoteOwed;

  /// The doctor's long-treatment dues (`doctor_case_dues`, specs/032 §E): worked out on the server
  /// for every PC (the case's earning mode decides them). Null: never asked.
  final Future<Map<String, dynamic>> Function(String doctorId)? remoteCaseDues;

  final Map<String, (DateTime, CaseDues)> _duesCache = <String, (DateTime, CaseDues)>{};

  /// The server's answer, kept a minute so a watched statement does not ask on every change.
  final Map<String, (DateTime, List<OwedLine>)> _owedCache = <String, (DateTime, List<OwedLine>)>{};

  /// uuid v5 of `org + 'shift_worked|' + doctor + '|' + date + '|' + period` (R6).
  static String shiftId(String orgId, String doctorId, String date, String? periodId) =>
      DeterministicId.global('${orgId}shift_worked|$doctorId|$date|${periodId ?? ''}');

  static int _int(Object? v) => DoctorPayRows.intOf(v);

  static String _s(Object? v) => DoctorPayRows.text(v);

  /// A `(doctor, from, to)` filter on [dateCol].
  static (String, List<Object?>) _range(PayRange r, String dateCol) {
    final List<String> where = <String>['$dateCol <= ?'];
    final List<Object?> args = <Object?>[r.toDay];
    if (r.fromDay != null) {
      where.add('$dateCol >= ?');
      args.add(r.fromDay);
    }
    if (r.doctorId != null) {
      where.add('doctor_id = ?');
      args.add(r.doctorId);
    }
    return (where.join(' AND '), args);
  }

  // ---- plans and rules ------------------------------------------------------------------------

  static const String _plansSql =
      'SELECT * FROM ${Tables.doctorPayPlans} WHERE ${CommonCols.deletedAt} IS NULL';

  Stream<List<PayPlan>> watchPlans(String doctorId) => db
      .watch(
        '$_plansSql AND ${DoctorPayPlansCols.doctorId} = ? ORDER BY valid_from DESC',
        parameters: <Object?>[doctorId],
      )
      .map((List<DbRow> rows) => rows.map(DoctorPayRows.plan).toList());

  static const String _rulesSql =
      'SELECT r.* FROM ${Tables.doctorPayRules} r JOIN ${Tables.doctorPayPlans} p ON p.id = r.plan_id '
      'WHERE r.${CommonCols.deletedAt} IS NULL AND p.${CommonCols.deletedAt} IS NULL';

  Stream<List<PayRule>> watchRules(String doctorId) => db
      .watch(
        '$_rulesSql AND p.doctor_id = ? ORDER BY r.scope, r.target_id',
        parameters: <Object?>[doctorId],
      )
      .map((List<DbRow> rows) => rows.map(DoctorPayRows.rule).toList());

  Future<void> savePlan(PayPlan p) => _upsert(Tables.doctorPayPlans, p.id, <String, Object?>{
    DoctorPayPlansCols.doctorId: p.doctorId,
    DoctorPayPlansCols.validFrom: p.validFrom,
    DoctorPayPlansCols.preset: p.preset.stored,
    DoctorPayPlansCols.basis: p.basis.wire,
    DoctorPayPlansCols.fixedKind: p.fixedKind.wire,
    DoctorPayPlansCols.fixedMinor: p.fixedMinor,
    DoctorPayPlansCols.shareKind: p.shareKind.wire,
    DoctorPayPlansCols.shareValue: p.shareValue,
    DoctorPayPlansCols.discountRule: p.discountRule.wire,
    DoctorPayPlansCols.deductExternal: p.deductExternal ? 1 : 0,
    DoctorPayPlansCols.cardFeeBp: p.cardFeeBp,
    DoctorPayPlansCols.guaranteeKind: p.guaranteeKind.wire,
    DoctorPayPlansCols.guaranteeMinor: p.guaranteeMinor,
    DoctorPayPlansCols.withholdingBp: p.withholdingBp,
    DoctorPayPlansCols.assistKind: p.assistKind.wire,
    DoctorPayPlansCols.assistValue: p.assistValue,
    DoctorPayPlansCols.showStatement: p.showStatement ? 1 : 0,
    DoctorPayPlansCols.note: (p.note ?? '').trim().isEmpty ? null : p.note!.trim(),
    DoctorPayPlansCols.payEvery: p.payEvery.wire,
    DoctorPayPlansCols.payDay: p.payDay,
    DoctorPayPlansCols.targetMinor: p.hasTarget ? p.targetMinor : 0,
    DoctorPayPlansCols.longMode: p.longMode?.wire,
  });

  Future<void> saveRule(PayRule r) => _upsert(Tables.doctorPayRules, r.id, <String, Object?>{
    DoctorPayRulesCols.planId: r.planId,
    DoctorPayRulesCols.scope: r.scope.wire,
    DoctorPayRulesCols.targetId: r.targetId,
    DoctorPayRulesCols.shareKind: r.shareKind.wire,
    DoctorPayRulesCols.shareValue: r.shareValue,
    DoctorPayRulesCols.earningMode: r.earningMode?.wire,
  });

  Future<void> removeRule(String id) => db.writeTransaction((DbTransaction tx) async {
    await tx.update(Tables.doctorPayRules, id, <String, Object?>{
      CommonCols.deletedAt: clock.now().toUtc().toIso8601String(),
    });
  });

  Future<void> _upsert(String table, String id, DbRow row) => db.writeTransaction((
    DbTransaction tx,
  ) async {
    final DbRow? old = await tx.getOptional('SELECT id FROM $table WHERE id = ?', <Object?>[id]);
    if (old == null) {
      await tx.insert(table, <String, Object?>{'id': id, ...row});
    } else {
      await tx.update(table, id, row);
    }
  });

  // ---- pay orders (review C item 20) --------------------------------------------------------

  /// One order per doctor and period: two accountants sending the same month merge into one row.
  static String orderId(String orgId, String doctorId, String periodTo) =>
      DeterministicId.global('${orgId}pay_order|$doctorId|$periodTo');

  /// Open orders (oldest first), or every order of a doctor when [doctorId] is given.
  Stream<List<PayOrder>> watchOrders({String? doctorId}) => db
      .watch(
        'SELECT * FROM ${Tables.doctorPayOrders} WHERE ${CommonCols.deletedAt} IS NULL AND '
        "${doctorId == null ? "status = 'open'" : 'doctor_id = ?'} ORDER BY period_to",
        parameters: <Object?>[?doctorId],
      )
      .map(
        (List<DbRow> rows) => <PayOrder>[
          for (final DbRow r in rows)
            PayOrder(
              id: r['id']! as String,
              doctorId: _s(r[DoctorPayOrdersCols.doctorId]),
              branchId: r[DoctorPayOrdersCols.branchId] as String?,
              periodFrom: _s(r[DoctorPayOrdersCols.periodFrom]),
              periodTo: _s(r[DoctorPayOrdersCols.periodTo]),
              amountMinor: _int(r[DoctorPayOrdersCols.amountMinor]),
              status: _s(r[DoctorPayOrdersCols.status]),
              moneyId: r[DoctorPayOrdersCols.moneyId] as String?,
              note: r[DoctorPayOrdersCols.note] as String?,
            ),
        ],
      );

  /// Sends orders to reception (an order already paid is left alone).
  Future<void> sendOrders(List<PayOrder> orders) => db.writeTransaction((DbTransaction tx) async {
    for (final PayOrder o in orders) {
      final String id = orderId(identity.orgId, o.doctorId, o.periodTo);
      final DbRow? old = await tx.getOptional(
        'SELECT status FROM ${Tables.doctorPayOrders} WHERE id = ?',
        <Object?>[id],
      );
      final DbRow row = <String, Object?>{
        DoctorPayOrdersCols.doctorId: o.doctorId,
        DoctorPayOrdersCols.branchId: o.branchId,
        DoctorPayOrdersCols.kind: 'month_end',
        DoctorPayOrdersCols.periodFrom: o.periodFrom,
        DoctorPayOrdersCols.periodTo: o.periodTo,
        DoctorPayOrdersCols.amountMinor: o.amountMinor,
        DoctorPayOrdersCols.assignTo: 'branch',
        DoctorPayOrdersCols.status: 'open',
        DoctorPayOrdersCols.note: o.note,
      };
      if (old == null) {
        await tx.insert(Tables.doctorPayOrders, <String, Object?>{'id': id, ...row});
      } else if (old[DoctorPayOrdersCols.status] != 'paid') {
        await tx.update(Tables.doctorPayOrders, id, row);
      }
    }
  });

  /// The order was paid by [moneyId] (the payout row).
  Future<void> markOrderPaid(String orderId, String moneyId) =>
      db.writeTransaction((DbTransaction tx) async {
        await tx.update(Tables.doctorPayOrders, orderId, <String, Object?>{
          DoctorPayOrdersCols.status: 'paid',
          DoctorPayOrdersCols.moneyId: moneyId,
          DoctorPayOrdersCols.doneBy: identity.memberId,
          DoctorPayOrdersCols.doneAt: clock.now().toUtc().toIso8601String(),
        });
      });

  // ---- shift marks ----------------------------------------------------------------------------

  Stream<List<ShiftWorked>> watchShifts(PayRange r) {
    final (String where, List<Object?> args) = _range(r, DoctorShiftsWorkedCols.date);
    return db
        .watch(
          'SELECT * FROM ${Tables.doctorShiftsWorked} WHERE $where ORDER BY date',
          parameters: args,
        )
        .map((List<DbRow> rows) => rows.map(DoctorPayRows.shift).toList());
  }

  /// Writes the mark, or brings back an undone one. Two PCs make the same id, so one row.
  Future<String> markShift(ShiftMarkParams p) => db.writeTransaction((DbTransaction tx) async {
    final String id = shiftId(identity.orgId, p.doctorId, p.date, p.periodId);
    final DbRow? old = await tx.getOptional(
      'SELECT id, ${CommonCols.deletedAt} AS gone FROM ${Tables.doctorShiftsWorked} WHERE id = ?',
      <Object?>[id],
    );
    if (old == null) {
      await tx.insert(Tables.doctorShiftsWorked, <String, Object?>{
        'id': id,
        DoctorShiftsWorkedCols.doctorId: p.doctorId,
        DoctorShiftsWorkedCols.branchId: p.branchId,
        DoctorShiftsWorkedCols.date: p.date,
        DoctorShiftsWorkedCols.periodId: p.periodId,
        DoctorShiftsWorkedCols.how: p.how.wire,
      });
    } else if (old['gone'] != null) {
      await tx.update(Tables.doctorShiftsWorked, id, <String, Object?>{
        CommonCols.deletedAt: null,
        DoctorShiftsWorkedCols.how: p.how.wire,
      });
    }
    return id;
  });

  Future<void> undoShift(String id) => db.writeTransaction((DbTransaction tx) async {
    await tx.update(Tables.doctorShiftsWorked, id, <String, Object?>{
      CommonCols.deletedAt: clock.now().toUtc().toIso8601String(),
    });
  });

  // ---- earnings -------------------------------------------------------------------------------

  Stream<List<Earning>> watchEarnings(PayRange r) {
    final (String where, List<Object?> args) = _range(r, DoctorEarningsCols.earnedOn);
    return db
        .watch(
          'SELECT * FROM ${Tables.doctorEarnings} WHERE $where ORDER BY earned_on, created_at',
          parameters: args,
        )
        .map((List<DbRow> rows) => rows.map(DoctorPayRows.earning).toList());
  }

  /// Inserts the rows in one transaction; ids already there are skipped. Returns how many were new.
  Future<int> writeEarnings(List<Earning> rows) =>
      db.writeTransaction((DbTransaction tx) => insertEarnings(tx, rows));

  /// [writeEarnings] inside a caller's transaction (the payment hook writes them with the payment).
  static Future<int> insertEarnings(DbTransaction tx, List<Earning> rows) async {
    int added = 0;
    for (final Earning e in rows) {
      final DbRow? old = await tx.getOptional(
        'SELECT id FROM ${Tables.doctorEarnings} WHERE id = ?',
        <Object?>[e.id],
      );
      if (old != null) {
        continue;
      }
      await tx.insert(Tables.doctorEarnings, <String, Object?>{
        'id': e.id,
        DoctorEarningsCols.doctorId: e.doctorId,
        DoctorEarningsCols.branchId: e.branchId,
        DoctorEarningsCols.earnedOn: e.earnedOn,
        DoctorEarningsCols.source: e.source.wire,
        DoctorEarningsCols.sourceId: e.sourceId,
        DoctorEarningsCols.invoiceLineId: e.invoiceLineId,
        DoctorEarningsCols.role: e.role.wire,
        DoctorEarningsCols.baseMinor: e.baseMinor,
        DoctorEarningsCols.costMinor: e.costMinor,
        DoctorEarningsCols.feeMinor: e.feeMinor,
        DoctorEarningsCols.discountMinor: e.discountMinor,
        DoctorEarningsCols.ruleSource: e.ruleSource.wire,
        DoctorEarningsCols.rateKind: e.rateKind.wire,
        DoctorEarningsCols.rateValue: e.rateValue,
        DoctorEarningsCols.planId: e.planId,
        DoctorEarningsCols.shareMinor: e.shareMinor,
      });
      added++;
    }
    return added;
  }

  // ---- money ----------------------------------------------------------------------------------

  Stream<List<DoctorMoney>> watchMoney(PayRange r) {
    final (String where, List<Object?> args) = _range(r, DoctorMoneyCols.paidAt);
    return db
        .watch(
          'SELECT * FROM ${Tables.doctorMoney} WHERE $where ORDER BY paid_at, created_at',
          parameters: args,
        )
        .map((List<DbRow> rows) => rows.map(DoctorPayRows.money).toList());
  }

  static const String _lastPayoutSql =
      "SELECT MAX(paid_at) AS d FROM ${Tables.doctorMoney} WHERE doctor_id = ? AND kind = 'payout' AND amount_minor > 0";

  Stream<String?> watchLastPayout(String doctorId) => db
      .watch(_lastPayoutSql, parameters: <Object?>[doctorId])
      .map((List<DbRow> rows) => rows.isEmpty ? null : rows.first['d'] as String?);

  Future<String?> lastPayout(String doctorId) async =>
      (await db.getOptional(_lastPayoutSql, <Object?>[doctorId]))?['d'] as String?;

  /// Inserts one money row (never changed afterwards). Returns its id.
  Future<String> recordMoney(DoctorMoney m) => db.writeTransaction((DbTransaction tx) async {
    final String currency = m.currency.isNotEmpty
        ? m.currency
        : ((await tx.getOptional(
                    'SELECT currency FROM ${Tables.organizations} LIMIT 1',
                  ))?['currency']
                  as String?) ??
              'EGP';
    // An adjustment or a reversal changes what a doctor is owed by hand: it is audited with its
    // reason (constitution V). Payouts and advances are their own trail (insert-only rows).
    final String? action = m.reversesId != null
        ? 'doctor_money_reversed'
        : (m.kind == DoctorMoneyKind.adjustment ? 'doctor_adjusted' : null);
    if (action != null) {
      await tx.insert(Tables.auditLog, <String, Object?>{
        'actor_member_id': identity.memberId,
        'entity': 'doctor_money',
        'entity_id': m.id,
        'action': action,
        'diff': jsonEncode(<String, Object?>{
          'doctor_id': m.doctorId,
          'kind': m.kind.wire,
          'amount_minor': m.amountMinor,
          'reverses_id': m.reversesId,
        }),
        'reason': (m.reason ?? '').trim().isEmpty ? null : m.reason!.trim(),
        'at': clock.now().toUtc().toIso8601String(),
      });
    }
    return tx.insert(Tables.doctorMoney, <String, Object?>{
      'id': m.id,
      DoctorMoneyCols.doctorId: m.doctorId,
      DoctorMoneyCols.branchId: m.branchId,
      DoctorMoneyCols.kind: m.kind.wire,
      DoctorMoneyCols.amountMinor: m.amountMinor,
      DoctorMoneyCols.withholdingMinor: m.withholdingMinor,
      DoctorMoneyCols.currency: currency,
      DoctorMoneyCols.accountId: m.accountId,
      DoctorMoneyCols.cashDayId: m.cashDayId,
      DoctorMoneyCols.instalments: m.instalments,
      DoctorMoneyCols.reason: (m.reason ?? '').trim().isEmpty ? null : m.reason!.trim(),
      DoctorMoneyCols.periodTo: m.periodTo,
      DoctorMoneyCols.reversesId: m.reversesId,
      DoctorMoneyCols.approvalId: m.approvalId,
      DoctorMoneyCols.paidAt: m.paidAt,
    });
  });

  // ---- the ledger -----------------------------------------------------------------------------

  /// Changes whenever any table a statement reads changes.
  static const String _ledgerTrigger =
      'SELECT (SELECT MAX(updated_at) FROM ${Tables.doctorPayPlans}) AS a, '
      '(SELECT MAX(updated_at) FROM ${Tables.doctorPayRules}) AS b, '
      '(SELECT COUNT(*) FROM ${Tables.doctorEarnings}) AS c, '
      '(SELECT COUNT(*) FROM ${Tables.doctorMoney}) AS d, '
      '(SELECT MAX(updated_at) FROM ${Tables.doctorShiftsWorked}) AS e, '
      '(SELECT COUNT(*) FROM ${Tables.payments}) AS f, '
      '(SELECT COUNT(*) FROM ${Tables.invoiceVoids}) AS g';

  Stream<PayLedger> watchLedger(PayRange r) => db.watch(_ledgerTrigger).asyncMap((_) => ledger(r));

  Future<PayLedger> ledger(PayRange r) async {
    final String? d = r.doctorId;
    final List<DbRow> plans = await db.getAll(
      d == null ? _plansSql : '$_plansSql AND doctor_id = ?',
      <Object?>[?d],
    );
    final List<DbRow> rules = await db.getAll(
      d == null ? _rulesSql : '$_rulesSql AND p.doctor_id = ?',
      <Object?>[?d],
    );
    final (String ew, List<Object?> ea) = _range(r, DoctorEarningsCols.earnedOn);
    final (String mw, List<Object?> ma) = _range(r, DoctorMoneyCols.paidAt);
    final (String sw, List<Object?> sa) = _range(r, DoctorShiftsWorkedCols.date);
    return PayLedger(
      plans: plans.map(DoctorPayRows.plan).toList(),
      rules: rules.map(DoctorPayRows.rule).toList(),
      earnings: (await db.getAll(
        'SELECT * FROM ${Tables.doctorEarnings} WHERE $ew',
        ea,
      )).map(DoctorPayRows.earning).toList(),
      money: (await db.getAll(
        'SELECT * FROM ${Tables.doctorMoney} WHERE $mw ORDER BY paid_at, created_at',
        ma,
      )).map(DoctorPayRows.money).toList(),
      shifts: (await db.getAll(
        'SELECT * FROM ${Tables.doctorShiftsWorked} WHERE $sw',
        sa,
      )).map(DoctorPayRows.shift).toList(),
      owed: d == null ? const <OwedLine>[] : await _owed(d),
      caseDues: d == null ? CaseDues.none : await _caseDues(d),
    );
  }

  /// [doctorId]'s long-treatment dues from the server, kept a minute; none when offline (no
  /// figure rather than a wrong one).
  Future<CaseDues> _caseDues(String doctorId) async {
    final Future<Map<String, dynamic>> Function(String)? remote = remoteCaseDues;
    if (remote == null) {
      return CaseDues.none;
    }
    final DateTime now = clock.now();
    final (DateTime, CaseDues)? hit = _duesCache[doctorId];
    if (hit != null && now.difference(hit.$1) < const Duration(minutes: 1)) {
      return hit.$2;
    }
    try {
      final CaseDues dues = CaseDues.fromJson(await remote(doctorId));
      _duesCache[doctorId] = (now, dues);
      return dues;
    } on Object {
      return hit?.$2 ?? CaseDues.none;
    }
  }

  /// What patients still owe on [doctorId]'s lines. Worked out here when this PC sees payments;
  /// otherwise asked from the server (nothing when offline: no figure rather than a wrong one).
  Future<List<OwedLine>> _owed(String doctorId) async {
    final Future<List<Map<String, dynamic>>> Function(String)? remote = remoteOwed;
    if (remote == null) {
      return owedLines(doctorId);
    }
    final DbRow? anyPayment = await db.getOptional('SELECT 1 AS x FROM ${Tables.payments} LIMIT 1');
    if (anyPayment != null) {
      return owedLines(doctorId);
    }
    final DateTime now = clock.now();
    final (DateTime, List<OwedLine>)? hit = _owedCache[doctorId];
    if (hit != null && now.difference(hit.$1) < const Duration(minutes: 1)) {
      return hit.$2;
    }
    try {
      final List<OwedLine> lines = <OwedLine>[
        for (final Map<String, dynamic> r in await remote(doctorId)) ?owedLineOf(r),
      ];
      _owedCache[doctorId] = (now, lines);
      return lines;
    } on Object {
      return hit?.$2 ?? const <OwedLine>[];
    }
  }

  static final String _caseOfRow = EarningsHook.caseInvoiceSql.replaceAll('?', 'i.id');

  /// The doctor's lines (as doctor or assistant) on invoices not voided and not fully paid. Every
  /// payment is spread by what each line owes, so each line owes the invoice's unpaid fraction.
  Future<List<OwedLine>> owedLines(String doctorId) async {
    final List<DbRow> rows = await db.getAll(
      'SELECT l.*, i.branch_id AS inv_branch, i.issued_at AS inv_issued, i.total_minor AS inv_total, '
      'ci.department_id AS category_id, '
      '(SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.invoice_id = i.id) AS inv_paid '
      'FROM ${Tables.invoiceLines} l JOIN ${Tables.invoices} i ON i.id = l.invoice_id '
      'LEFT JOIN ${Tables.catalogItems} ci ON ci.id = l.item_id '
      'WHERE (l.doctor_id = ? OR l.assistant_id = ?) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id) '
      // A long-treatment case has its own dues from the server (doctor_case_dues, specs/032 §E).
      'AND NOT ($_caseOfRow)',
      <Object?>[doctorId, doctorId],
    );
    return <OwedLine>[for (final DbRow r in rows) ?owedLineOf(r)];
  }

  /// One unpaid line from a local row or the server's answer (the same names); null when nothing is owed.
  static OwedLine? owedLineOf(Map<String, Object?> r) {
    final int total = _int(r['inv_total']);
    final int owedInv = total - _int(r['inv_paid']);
    final int lineTotal = _int(r['total_minor']);
    if (total <= 0 || owedInv <= 0 || lineTotal <= 0) {
      return null;
    }
    final DateTime? issued = DateTime.tryParse(_s(r['inv_issued']))?.toLocal();
    final PayLine line = PayLine(
      id: r['id']! as String,
      doctorId: r['doctor_id'] as String?,
      assistantId: r['assistant_id'] as String?,
      itemId: r['item_id'] as String?,
      categoryId: r['category_id'] as String?,
      qty: _int(r['qty']) == 0 ? 1 : _int(r['qty']),
      unitPriceMinor: _int(r['unit_price_minor']),
      discountMinor: _int(r['discount_minor']),
      invoiceDiscountShareMinor: _int(r['invoice_discount_share_minor']),
      totalMinor: lineTotal,
      externalCostMinor: _int(r['external_cost_minor']),
    );
    return OwedLine(
      invoice: PayInvoice(
        id: _s(r['invoice_id']),
        branchId: _s(r['inv_branch']),
        issuedOn: issued == null ? '' : PayDay.of(issued),
        lines: <PayLine>[line],
      ),
      line: line,
      owedMinor: PayMath.ratio(lineTotal * owedInv, total),
    );
  }
}
