import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/arrival_hooks.dart';
import 'package:synapse/core/db/cols/billing_cols.dart';
import 'package:synapse/core/db/cols/visits_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/core/db/open_cash_day.dart';
import 'package:synapse/core/db/queue_step_log.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/billing/data/datasources/billing_sql.dart';
import 'package:synapse/features/billing/data/models/billing_models.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/failures/billing_failures.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/discount_math.dart';
import 'package:synapse/features/billing/domain/rules/money_rules.dart';
import 'package:synapse/features/booking/data/datasources/offered_sql.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/visit_charges.dart';
import 'package:synapse/features/catalog/data/datasources/local_charge_rules_datasource.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/entities/visit_charge_rule.dart';
import 'package:synapse/features/doctor_pay/data/earnings_hook.dart';
import 'package:synapse/features/instalments/data/instalments_datasource.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';
import 'package:synapse/features/patients/data/models/patient_model.dart';
import 'package:synapse/features/treatment_plans/data/plan_visit_ticks.dart';
import 'package:synapse/features/visits/domain/entities/visit_entities.dart';
import 'package:uuid/uuid.dart';

/// Visits, invoices and payments on this PC (specs/005 research R1, R8, R11). Every action is one
/// transaction; money rows are only ever inserted, never updated or deleted.
class LocalBillingDatasource implements ArrivalHooks {
  const LocalBillingDatasource({
    required this.db,
    required this.identity,
    required this.clock,
    required this.numbering,
    this.cashDay,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;
  final NumberingService numbering;

  /// The cash day of this PC (slice 006). Null in tests that do not use one.
  final OpenCashDay? cashDay;

  static const Uuid _uuid = Uuid();

  String get _stamp => clock.now().toUtc().toIso8601String();

  static int _i(Object? v) => (v as num?)?.toInt() ?? 0;

  /// Doctors' shares written with the money, in the same transaction (specs/015 T025).
  EarningsHook get _earnings => EarningsHook(orgId: identity.orgId);

  // ---- reads ----

  Stream<List<PaymentMethodEntity>> watchMethods() => db
      .watch(BillingSql.methods)
      .map((List<DbRow> rows) => rows.map(BillingModels.method).toList());

  /// The clinic's diagnosis list (catalog items of kind `diagnosis`), id and name.
  Stream<List<DiagnosisOption>> watchDiagnoses() => db
      .watch(
        "SELECT id, name, department_id FROM ${Tables.catalogItems} WHERE kind = 'diagnosis' "
        'AND is_active = 1 AND deleted_at IS NULL ORDER BY name',
      )
      .map(
        (List<DbRow> rows) => <DiagnosisOption>[
          for (final DbRow r in rows)
            DiagnosisOption(
              id: r['id'] as String,
              name: r['name'] as String,
              departmentId: r['department_id'] as String?,
            ),
        ],
      );

  /// The diagnoses recorded on the patient's visits, the latest first.
  Stream<List<PatientDiagnosis>> watchPatientDiagnoses(String contactId) => db
      .watch(
        'SELECT ci.name AS name, MAX(v.visited_at) AS at FROM ${Tables.visitItems} vi '
        'JOIN ${Tables.visits} v ON v.id = vi.visit_id '
        'JOIN ${Tables.catalogItems} ci ON ci.id = vi.item_id '
        "WHERE v.contact_id IN (${ContactRoot.ids}) AND vi.kind = 'diagnosis' AND vi.deleted_at IS NULL "
        'AND v.deleted_at IS NULL GROUP BY ci.id, ci.name ORDER BY at DESC',
        parameters: <Object?>[contactId],
      )
      .map(
        (List<DbRow> rows) => <PatientDiagnosis>[
          for (final DbRow r in rows)
            PatientDiagnosis(
              name: (r['name'] as String?) ?? '',
              lastAt: DateTime.tryParse((r['at'] as String?) ?? '')?.toLocal(),
            ),
        ],
      );

  /// Every diagnosis of the clinic (also the ones turned off), for the owner's list.
  Stream<List<DiagnosisItem>> watchAllDiagnoses() => db
      .watch(
        "SELECT id, name, name_i18n, is_active FROM ${Tables.catalogItems} WHERE kind = 'diagnosis' "
        'AND deleted_at IS NULL ORDER BY name',
      )
      .map(
        (List<DbRow> rows) => <DiagnosisItem>[
          for (final DbRow r in rows)
            DiagnosisItem(
              id: r['id'] as String,
              nameAr: _nameOf(r['name_i18n'], 'ar'),
              nameEn: _nameOf(r['name_i18n'], 'en'),
              fallback: (r['name'] as String?) ?? '',
              isActive: r['is_active'] == 1,
            ),
        ],
      );

  static String _nameOf(Object? raw, String lang) {
    try {
      final Object? d = jsonDecode((raw as String?) ?? '{}');
      return d is Map<String, dynamic> ? ((d[lang] as String?) ?? '') : '';
    } on Object {
      return '';
    }
  }

  /// Adds, renames or turns off a diagnosis (a catalog item of kind `diagnosis`, no price).
  Future<String> saveDiagnosis(SaveDiagnosisParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final String ar = p.nameAr.trim();
      final String en = p.nameEn.trim();
      final String name = en.isNotEmpty ? en : ar;
      bool bad(String v) => v.isNotEmpty && (v.length < 2 || v.length > 80);
      if (name.isEmpty || bad(ar) || bad(en)) {
        throw const ValidationFailure(field: 'name', messageKey: CatalogStrings.diagNameInvalid);
      }
      final String names = jsonEncode(<String, String>{
        if (ar.isNotEmpty) 'ar': ar,
        if (en.isNotEmpty) 'en': en,
      });
      final String id;
      if (p.id == null) {
        final DbRow? dept = p.departmentId != null
            ? <String, Object?>{'id': p.departmentId}
            : await tx.getOptional(
                'SELECT id FROM ${Tables.departments} WHERE deleted_at IS NULL ORDER BY name LIMIT 1',
              );
        if (dept == null) {
          throw const ValidationFailure(field: 'department', messageKey: CatalogStrings.diagNoDept);
        }
        id = await tx.insert(Tables.catalogItems, <String, Object?>{
          'department_id': dept['id'],
          'kind': 'diagnosis',
          'name': name,
          'name_i18n': names,
          'is_active': p.isActive ? 1 : 0,
        });
      } else {
        id = p.id!;
        await tx.update(Tables.catalogItems, id, <String, Object?>{
          'name': name,
          'name_i18n': names,
          'is_active': p.isActive ? 1 : 0,
        });
      }
      await _audit(tx, 'catalog_items', 'diagnosis_changed', id, <String, Object?>{
        'active': p.isActive,
      }, null);
      return id;
    });
  }

  Stream<PatientBalance> watchBalance(String contactId) => db
      .watch(BillingSql.balance, parameters: <Object?>[contactId, contactId])
      .map((List<DbRow> rows) => PatientBalance(_i(rows.first['owed'])));

  Stream<PatientMoney> watchMoney(String contactId) async* {
    // Re-run the three reads together whenever the balance query's tables change.
    yield* db.watch(BillingSql.invoicesOf, parameters: <Object?>[contactId]).asyncMap((
      List<DbRow> invoiceRows,
    ) async {
      final List<DbRow> lineRows = await db.getAll(BillingSql.linesOfContact, <Object?>[contactId]);
      final List<DbRow> payRows = await db.getAll(BillingSql.paymentsOf, <Object?>[contactId]);
      final DbRow? bal = await db.getOptional(BillingSql.balance, <Object?>[contactId, contactId]);
      final Map<String, List<InvoiceLineEntity>> byInvoice = <String, List<InvoiceLineEntity>>{};
      for (final DbRow l in lineRows) {
        byInvoice
            .putIfAbsent(l['invoice_id'] as String, () => <InvoiceLineEntity>[])
            .add(BillingModels.line(l));
      }
      return PatientMoney(
        balance: PatientBalance(_i(bal?['owed'])),
        invoices: <InvoiceEntity>[
          for (final DbRow r in invoiceRows)
            BillingModels.invoice(r, byInvoice[r['id'] as String] ?? const <InvoiceLineEntity>[]),
        ],
        payments: payRows.map(BillingModels.payment).toList(),
      );
    });
  }

  Stream<List<ReviewFlagEntity>> watchReviewFlags() => db
      .watch(BillingSql.reviewFlags)
      .map((List<DbRow> rows) => rows.map(BillingModels.flag).toList());

  /// The price list's price for a service at a branch and with a doctor: the doctor's own price, then the
  /// branch's, then the clinic's (the same order as slice 003's `PriceResolver`).
  Future<ListPrice> listPrice({
    required String itemId,
    required String? doctorId,
    required String? branchId,
  }) => _listPriceWith(db.getOptional, itemId: itemId, doctorId: doctorId, branchId: branchId);

  Future<ListPrice> _listPriceWith(
    Future<DbRow?> Function(String sql, [List<Object?> parameters]) read, {
    required String itemId,
    required String? doctorId,
    required String? branchId,
  }) async {
    Future<int?> one(String where, List<Object?> args) async {
      final DbRow? r = await read(
        'SELECT price_minor FROM ${Tables.itemPrices} WHERE item_id = ? AND deleted_at IS NULL '
        'AND payer_id IS NULL AND $where LIMIT 1',
        <Object?>[itemId, ...args],
      );
      return r == null ? null : _i(r['price_minor']);
    }

    if (doctorId != null) {
      final int? p = await one('doctor_id = ?', <Object?>[doctorId]);
      if (p != null) {
        return ListPrice(p);
      }
    }
    if (branchId != null) {
      final int? p = await one('branch_id = ? AND doctor_id IS NULL', <Object?>[branchId]);
      if (p != null) {
        return ListPrice(p);
      }
    }
    final DbRow? c = await read(
      'SELECT default_price_minor FROM ${Tables.catalogItems} WHERE id = ?',
      <Object?>[itemId],
    );
    return ListPrice(c?['default_price_minor'] == null ? null : _i(c!['default_price_minor']));
  }

  /// The acting member's discount limit in percent; null means no limit (the owner role, or no
  /// member on this PC). Readiness F-disc: a missing, empty or unreadable limit is 0 (fail closed,
  /// as on the server).
  Future<int?> maxDiscountPct() async {
    final DbRow? r = await db.getOptional(
      'SELECT r.key AS role_key, r.limits AS limits FROM ${Tables.members} m '
      'JOIN ${Tables.roles} r ON r.id = m.role_id WHERE m.id = ?',
      <Object?>[identity.memberId],
    );
    if (r == null || r['role_key'] == 'owner') {
      return null;
    }
    return DiscountMath.capFromLimits(r['limits']);
  }

  /// The slip for [appointmentId]: the doctor's 12 most used services and diagnoses (last 90 days on
  /// this PC), or the specialty's items in name order for a new doctor.
  Future<VisitSlipEntity> visitSlip(String appointmentId) async {
    final DbRow? a = await db.getOptional(
      'SELECT a.doctor_id, a.contact_id, a.date, a.starts, d.name AS doctor_name, d.department_id, '
      'c.full_name, c.code, c.alert_kinds, '
      '(SELECT name FROM ${Tables.doctors} WHERE id = a.covered_for_doctor_id) AS covered_for_name, '
      '(SELECT ticket_no FROM ${Tables.queueTickets} t WHERE t.appointment_id = a.id AND t.deleted_at IS NULL '
      'ORDER BY t.arrived_at DESC LIMIT 1) AS ticket_no, '
      '(SELECT name FROM ${Tables.branches} WHERE id = a.branch_id) AS branch_name '
      'FROM ${Tables.appointments} a '
      'JOIN ${Tables.doctors} d ON d.id = a.doctor_id '
      'JOIN ${Tables.contacts} c ON c.id = a.contact_id WHERE a.id = ?',
      <Object?>[appointmentId],
    );
    if (a == null) {
      throw const NotFoundFailure();
    }
    final DbRow? org = await db.getOptional('SELECT name FROM ${Tables.organizations} LIMIT 1');
    final String since = clock.now().toUtc().subtract(const Duration(days: 90)).toIso8601String();
    Future<List<String>> top(String kind) async {
      final List<DbRow> rows = await db.getAll(
        'SELECT ci.name AS name, COUNT(vi.id) AS n FROM ${Tables.catalogItems} ci '
        'LEFT JOIN ${Tables.visitItems} vi ON vi.item_id = ci.id AND vi.deleted_at IS NULL '
        'AND vi.visit_id IN (SELECT id FROM ${Tables.visits} WHERE doctor_id = ? AND visited_at >= ?) '
        "WHERE ci.kind = ? AND ci.is_active = 1 AND ci.deleted_at IS NULL "
        'AND (ci.department_id = ? OR ? IS NULL) GROUP BY ci.id ORDER BY n DESC, ci.name LIMIT 12',
        <Object?>[a['doctor_id'], since, kind, a['department_id'], a['department_id']],
      );
      return <String>[for (final DbRow r in rows) r['name'] as String];
    }

    final String date = (a['date'] as String?) ?? '';
    final String starts = (a['starts'] as String?) ?? '00:00';
    return VisitSlipEntity(
      clinicName: (org?['name'] as String?) ?? '',
      branchName: (a['branch_name'] as String?) ?? '',
      patientName: a['full_name'] as String,
      patientCode: a['code'] as String,
      doctorName: a['doctor_name'] as String,
      at: DateTime.tryParse('${date}T$starts:00') ?? clock.now(),
      ticketNo: (a['ticket_no'] as String?) ?? '',
      services: await top('service'),
      diagnoses: await top('diagnosis'),
      alertKinds: parseAlertKinds(a['alert_kinds']),
      coveredForName: a['covered_for_name'] as String?,
    );
  }

  // ---- settings: money settings, payment methods, role limits ----

  Stream<MoneySettings> watchMoneySettings() => db
      .watch('SELECT settings, currency FROM ${Tables.organizations} LIMIT 1')
      .map((List<DbRow> rows) {
        final DbRow? org = rows.isEmpty ? null : rows.first;
        Object? decoded;
        try {
          decoded = jsonDecode((org?['settings'] as String?) ?? '{}');
        } on Object {
          decoded = null;
        }
        final Object? money = decoded is Map<String, dynamic> ? decoded['money'] : null;
        return MoneySettings.fromJson(
          money is Map<String, dynamic> ? money : null,
          currencyExponent: CurrencyCode.of((org?['currency'] as String?) ?? 'EGP').exponent,
        );
      });

  /// Adds a payment method or changes one. The clinic always keeps one active cash method.
  Future<String> savePaymentMethod(SaveMethodParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final Map<String, String> names = <String, String>{
        if (p.nameAr.trim().isNotEmpty) 'ar': p.nameAr.trim(),
        if (p.nameEn.trim().isNotEmpty) 'en': p.nameEn.trim(),
      };
      String id;
      // A suggested method (specs/012 T080) that exists already is changed, never added twice.
      final DbRow? same = p.id == null && p.code != null
          ? await tx.getOptional(
              'SELECT id FROM ${Tables.paymentMethods} WHERE code = ? AND deleted_at IS NULL',
              <Object?>[p.code],
            )
          : null;
      final String? existingId = p.id ?? same?['id'] as String?;
      if (existingId == null) {
        final DbRow? max = await tx.getOptional(
          'SELECT COALESCE(MAX(sort), -1) AS m FROM ${Tables.paymentMethods}',
        );
        final String code = p.code != null && _customCode.hasMatch(p.code!)
            ? p.code!
            : 'c_${_uuid.v4().replaceAll('-', '').substring(0, 8)}';
        id = await tx.insert(Tables.paymentMethods, <String, Object?>{
          // A suggested code gets the same id on every PC, so two PCs adding it offline make one row.
          if (code == p.code) 'id': DeterministicId.of(identity.orgId, 'payment_method:$code'),
          'code': code,
          'kind': p.kind,
          'name_i18n': jsonEncode(names),
          'needs_reference': p.needsReference ? 1 : 0,
          'sort': _i(max?['m']) + 1,
          'is_active': p.isActive ? 1 : 0,
        });
      } else {
        id = existingId;
        final DbRow? old = await tx.getOptional(
          'SELECT code FROM ${Tables.paymentMethods} WHERE id = ?',
          <Object?>[id],
        );
        if (old == null) {
          throw const NotFoundFailure();
        }
        final bool custom = (old['code'] as String).startsWith('c_');
        await tx.update(Tables.paymentMethods, id, <String, Object?>{
          if (custom) 'kind': p.kind,
          'name_i18n': jsonEncode(names),
          'needs_reference': p.needsReference ? 1 : 0,
          'is_active': p.isActive ? 1 : 0,
        });
      }
      final DbRow? cash = await tx.getOptional(
        "SELECT COUNT(*) AS n FROM ${Tables.paymentMethods} "
        "WHERE kind = 'cash' AND is_active = 1 AND deleted_at IS NULL",
      );
      if (_i(cash?['n']) == 0) {
        throw const LastCashMethodFailure();
      }
      await _audit(tx, 'payment_methods', 'payment_method_changed', id, <String, Object?>{
        'kind': p.kind,
        'is_active': p.isActive,
      }, null);
      return id;
    });
  }

  static final RegExp _customCode = RegExp(r'^c_[a-z0-9]{4,12}$');

  /// Points a non-cash method at the account its money goes to (specs/012 R9). Cash has no account:
  /// it goes to the drawer of the PC that takes it. The account must be active and not a drawer.
  Future<void> setMethodDestination(SetMethodDestinationParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? m = await tx.getOptional(
        'SELECT ${PaymentMethodsCols.kind}, ${PaymentMethodsCols.destAccountId} '
        'FROM ${Tables.paymentMethods} WHERE id = ? AND deleted_at IS NULL',
        <Object?>[p.methodId],
      );
      if (m == null) {
        throw const NotFoundFailure();
      }
      if (m[PaymentMethodsCols.destAccountId] == p.accountId) {
        return;
      }
      if (p.accountId != null) {
        final DbRow? a = await tx.getOptional(
          "SELECT id FROM ${Tables.cashAccounts} WHERE id = ? AND kind <> 'drawer' "
          'AND is_active = 1 AND deleted_at IS NULL',
          <Object?>[p.accountId],
        );
        if (m[PaymentMethodsCols.kind] == 'cash' || a == null) {
          throw const ValidationFailure(field: 'account', messageKey: CashStrings.errBadAccount);
        }
      }
      // The server writes the audit row (payment_destination_changed) when the change arrives.
      await tx.update(Tables.paymentMethods, p.methodId, <String, Object?>{
        PaymentMethodsCols.destAccountId: p.accountId,
      });
    });
  }

  /// Puts the methods in the order of [orderedIds] (the order of the chips).
  Future<void> reorderPaymentMethods(List<String> orderedIds) {
    return db.writeTransaction((DbTransaction tx) async {
      for (int i = 0; i < orderedIds.length; i++) {
        await tx.update(Tables.paymentMethods, orderedIds[i], <String, Object?>{'sort': i});
      }
    });
  }

  Stream<List<RoleMoney>> watchRolesMoney() => db
      .watch(
        'SELECT id, key, permissions, limits FROM ${Tables.roles} r '
        'WHERE ${SystemMember.rolesSql('r')} ORDER BY key DESC',
      )
      .map((List<DbRow> rows) {
        const List<String> keys = <String>[
          'visits.record',
          'billing.collect',
          'billing.void',
          'billing.refund',
          'billing.review',
          'expenses.record',
          'expenses.manage',
        ];
        Map<String, dynamic> json(Object? raw) {
          try {
            final Object? v = jsonDecode((raw as String?) ?? '{}');
            return v is Map<String, dynamic> ? v : <String, dynamic>{};
          } on Object {
            return <String, dynamic>{};
          }
        }

        return <RoleMoney>[
          for (final DbRow r in rows)
            if (r['key'] == 'owner' || r['key'] == 'receptionist')
              RoleMoney(
                roleId: r['id'] as String,
                key: r['key'] as String,
                permissions: <String>{
                  for (final String k in keys)
                    if (json(r['permissions'])[k] == true) k,
                },
                maxDiscountPct: json(r['limits'])['max_discount_pct'] is num
                    ? (json(r['limits'])['max_discount_pct'] as num).toInt()
                    : null,
                maxExpenseMinor: json(r['limits'])['max_expense_minor'] is num
                    ? (json(r['limits'])['max_expense_minor'] as num).toInt()
                    : null,
              ),
        ];
      });

  // ---- visit, invoice, collection ----

  Future<RecordVisitResult> recordVisit(RecordVisitParams p) {
    if (p.lines.isEmpty && !p.allowNoServices) {
      throw const NoServiceFailure();
    }
    return db.writeTransaction((DbTransaction tx) async {
      final String currency = await _currency(tx);

      // The visit (clinical record) and its items.
      final String visitId = await _saveVisit(tx, p);

      // Without billing.issue (a doctor by default) the visit and its services are recorded and
      // reception issues the invoice: no invoice, void or payment from this member.
      if (!p.issue) {
        await _finishAppointment(tx, p.appointmentId);
        return RecordVisitResult(
          visitId: visitId,
          invoiceIds: const <String>[],
          totalMinor: 0,
          paidMinor: 0,
        );
      }

      // What the appointment already has billed decides what is new (research R11).
      final List<BilledInvoice> existing = await _billedForAppointment(tx, p.appointmentId);
      final List<BilledLine> ticked = <BilledLine>[
        for (final VisitLineParams l in p.lines) BilledLine(l.itemId, l.qty),
      ];
      // No line ticked never voids what was billed at arrival (a visit with nothing extra).
      final BillingDiff diff = p.lines.isEmpty
          ? const BillNothing()
          : VisitBillingDiff.of(invoices: existing, ticked: ticked, keepBilled: p.keepBilled);
      if (diff is BillNeedsRefund) {
        throw NeedsRefundFailure(diff.itemIds);
      }

      final List<String> newInvoiceIds = <String>[];
      if (diff is BillReplace) {
        for (final String id in diff.voidInvoiceIds) {
          await _insertVoid(tx, id, 'services_changed', null, contactId: p.contactId);
        }
      }
      if (diff is! BillNothing && p.lines.isNotEmpty) {
        final List<VisitLineParams> toBill = diff is BillExtra
            ? <VisitLineParams>[
                for (final BilledLine b in diff.lines)
                  p.lines.firstWhere((VisitLineParams l) => l.itemId == b.itemId).copyQty(b.qty),
              ]
            : p.lines;
        final bool extra = diff is BillExtra;
        final String id = await _insertInvoice(
          tx,
          p,
          lines: toBill,
          currency: currency,
          visitId: visitId,
          replacesId: diff is BillReplace ? diff.voidInvoiceIds.first : null,
          // On an extra invoice the invoice discount is not repeated, unless what was billed before is
          // kept as it is (the discount was never on it).
          allowInvoiceDiscount: !extra || p.keepBilled,
        );
        newInvoiceIds.add(id);
      }

      // The appointment is done once its visit is recorded.
      await _finishAppointment(tx, p.appointmentId);

      // Collection: against this appointment's open invoices, oldest first.
      int totalMinor = 0;
      int paidMinor = 0;
      String? receipt;
      final CollectPart? c = p.collect;
      if (c != null && (c.amountMinor > 0 || c.useCreditMinor > 0)) {
        final List<OpenInvoice> open = c.includeOldDues
            ? await _openOf(tx, p.contactId)
            : await _openOfAppointment(tx, p.contactId, p.appointmentId, newInvoiceIds);
        final ({String receiptNo, int paid}) done = await _collectInside(
          tx,
          contactId: p.contactId,
          branchId: p.branchId,
          currency: currency,
          open: open,
          amountMinor: c.amountMinor,
          methodId: c.methodId,
          reference: c.reference,
          creditUseMinor: c.useCreditMinor,
        );
        receipt = done.receiptNo;
        paidMinor = done.paid;
      }
      for (final String id in newInvoiceIds) {
        final DbRow? r = await tx.getOptional(
          'SELECT total_minor FROM ${Tables.invoices} WHERE id = ?',
          <Object?>[id],
        );
        totalMinor += _i(r?['total_minor']);
      }
      return RecordVisitResult(
        visitId: visitId,
        invoiceIds: newInvoiceIds,
        totalMinor: totalMinor,
        paidMinor: paidMinor,
        receiptNo: receipt,
      );
    });
  }

  /// A payment from the profile: against [CollectParams.invoiceId], or the oldest unpaid invoices first.
  ///
  /// An instalment collection ([CollectParams.scheduleId], QA2 F53) pays the agreement's own instalments from the
  /// first open one: the money is linked to them (receipt and day show on the row), goes on the agreement's invoice
  /// when it has one, and otherwise is a deposit linked to the agreement. It never goes to another invoice. The
  /// instalment the screen showed is checked again inside the write, so a second press (or a second PC that
  /// already synced) finds it collected and takes nothing.
  Future<({String receiptNo, int paid})> collect(CollectParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final String currency = await _currency(tx);
      final List<OpenInvoice> open = await _openOf(tx, p.contactId);
      List<OpenInvoice> targets = p.invoiceId == null
          ? open
          : open.where((OpenInvoice o) => o.id == p.invoiceId).toList();
      int creditUse = p.useCreditMinor;
      List<_Link> links = const <_Link>[];
      bool linkDeposit = false;
      if (p.scheduleId != null) {
        final InstalmentPlan? plan = await InstalmentsDatasource.loadIn(
          (String sql, List<Object?> args) => tx.getAll(sql, args),
          p.scheduleId!,
          ClinicTime.at(clock.now(), ClinicTime.clinicZone).date,
        );
        if (plan == null || plan.stopped || plan.contactId != p.contactId) {
          throw const NothingOwedFailure();
        }
        final List<InstalmentLine> lines = plan.lines
            .where((InstalmentLine l) => l.isOpen)
            .toList();
        if (lines.isEmpty ||
            (p.scheduleSeq != null && lines.first.instalment.seq != p.scheduleSeq)) {
          throw const InstalmentCollectedFailure();
        }
        links = <_Link>[
          for (final InstalmentLine l in lines) _Link(plan.id, l.instalment.seq, l.leftMinor),
        ];
        // The agreement's own invoice, or none: never an unrelated open invoice.
        targets = plan.invoiceId == null
            ? const <OpenInvoice>[]
            : open.where((OpenInvoice o) => o.id == plan.invoiceId).toList();
        linkDeposit = plan.invoiceId == null;
        if (plan.invoiceId == null) {
          creditUse = 0;
        }
      } else if (targets.isEmpty && p.invoiceId != null) {
        throw const NothingOwedFailure();
      }
      return _collectInside(
        tx,
        contactId: p.contactId,
        branchId: identity.branchId,
        currency: currency,
        open: targets,
        amountMinor: p.amountMinor,
        methodId: p.methodId,
        reference: p.reference,
        creditUseMinor: creditUse,
        links: links,
        linkDeposit: linkDeposit,
      );
    });
  }

  /// Writes one "balance reminded" history entry for an arrival (slice 005 carry-over): the patient was told what
  /// they owe. Once per appointment; without an appointment (a walk-in), once per patient per day.
  Future<void> recordBalanceReminder(String contactId, int owedMinor, String? appointmentId) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? seen = appointmentId != null
          ? await tx.getOptional(
              'SELECT id FROM ${Tables.events} WHERE contact_id = ? AND event_type_key = ? '
              "AND json_extract(data, '\$.appointment_id') = ?",
              <Object?>[contactId, EventKeys.balanceReminded, appointmentId],
            )
          : await tx.getOptional(
              'SELECT id FROM ${Tables.events} WHERE contact_id = ? AND event_type_key = ? '
              "AND json_extract(data, '\$.appointment_id') IS NULL AND substr(occurred_at, 1, 10) = ?",
              <Object?>[contactId, EventKeys.balanceReminded, _stamp.substring(0, 10)],
            );
      if (seen != null) {
        return;
      }
      await tx.insertEvent(
        contactId: contactId,
        typeKey: EventKeys.balanceReminded,
        data: <String, Object?>{'amount_minor': owedMinor, 'appointment_id': appointmentId},
      );
    });
  }

  Future<String> deposit(DepositParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final String? done = await _receiptOf(tx, p.id);
      if (done != null) {
        return done;
      }
      final String currency = await _currency(tx);
      final PaymentMethodEntity m = await _method(tx, p.methodId, p.reference);
      final String receipt = await numbering.nextReceiptNumber(tx);
      await _insertPayment(
        tx,
        id: p.id,
        receiptNo: receipt,
        groupId: _uuid.v4(),
        kind: 'deposit',
        contactId: p.contactId,
        branchId: identity.branchId,
        currency: currency,
        amountMinor: p.amountMinor,
        methodId: m.id,
        reference: p.reference,
        approvalId: p.approvalId,
        appointmentId: p.appointmentId,
      );
      await tx.insertEvent(
        contactId: p.contactId,
        typeKey: 'deposit_received',
        data: <String, Object?>{'amount_minor': p.amountMinor, 'receipt_no': receipt},
      );
      return receipt;
    });
  }

  Future<void> voidInvoice(VoidInvoiceParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      if (p.id != null &&
          await tx.getOptional('SELECT id FROM ${Tables.invoiceVoids} WHERE id = ?', <Object?>[
                p.id,
              ]) !=
              null) {
        return;
      }
      final DbRow? inv = await tx.getOptional(
        'SELECT contact_id FROM ${Tables.invoices} WHERE id = ?',
        <Object?>[p.invoiceId],
      );
      if (inv == null) {
        throw const NotFoundFailure();
      }
      await _insertVoid(
        tx,
        p.invoiceId,
        p.reasonCode,
        p.reasonText,
        contactId: inv['contact_id'] as String,
        enforce: true,
        approvalId: p.approvalId,
        id: p.id,
      );
    });
  }

  /// Refunds all or part of a payment (a negative row that points at it). Returns the receipt number.
  Future<String> refund(RefundParams p) {
    return db.writeTransaction((DbTransaction tx) async {
      final String? done = await _receiptOf(tx, p.id);
      if (done != null) {
        return done;
      }
      final DbRow? pay = await tx.getOptional(
        'SELECT * FROM ${Tables.payments} WHERE id = ?',
        <Object?>[p.paymentId],
      );
      if (pay == null) {
        throw const NotFoundFailure();
      }
      final String kind = pay['kind'] as String;
      if (kind != 'payment' && kind != 'deposit') {
        throw const NotFoundFailure();
      }
      final DbRow? earlier = await tx.getOptional(
        'SELECT COALESCE(-SUM(amount_minor), 0) AS s FROM ${Tables.payments} WHERE reverses_payment_id = ?',
        <Object?>[p.paymentId],
      );
      final int max = RefundRules.maxRefund(
        paymentMinor: _i(pay['amount_minor']),
        earlierRefundsMinor: _i(earlier?['s']),
      );
      if (p.amountMinor <= 0 || p.amountMinor > max) {
        throw RefundTooLargeFailure(max);
      }
      final String currency = pay['currency'] as String;
      final bool toCredit = p.toCredit && kind == 'payment';
      // A cash refund comes out of the drawer: never above what the open day should hold (QA2 F58). Another
      // account (bank, wallet, safe) pays it instead.
      final String? payWith = toCredit ? null : (p.methodId ?? pay['payment_method_id'] as String?);
      if (payWith != null && cashDay != null) {
        final DbRow? m = await tx.getOptional(
          'SELECT kind FROM ${Tables.paymentMethods} WHERE id = ?',
          <Object?>[payWith],
        );
        final int? drawer = m?['kind'] == 'cash' ? await cashDay!.expectedMinor(tx) : null;
        if (drawer != null && p.amountMinor > drawer) {
          throw RefundAboveDrawerFailure(drawer < 0 ? 0 : drawer);
        }
      }
      final String receipt = await numbering.nextReceiptNumber(tx);
      final String group = _uuid.v4();
      await _insertPayment(
        tx,
        id: p.id,
        receiptNo: receipt,
        groupId: group,
        kind: 'refund',
        contactId: pay['contact_id'] as String,
        branchId: identity.branchId,
        currency: currency,
        amountMinor: -p.amountMinor,
        invoiceId: pay['invoice_id'] as String?,
        methodId: toCredit ? null : (p.methodId ?? pay['payment_method_id'] as String?),
        reversesPaymentId: p.paymentId,
        reasonCode: p.reasonCode,
        reasonText: p.reasonText,
        approvalId: p.approvalId,
      );
      if (toCredit) {
        await _insertPayment(
          tx,
          id: p.creditId,
          receiptNo: receipt,
          groupId: group,
          kind: 'deposit',
          contactId: pay['contact_id'] as String,
          branchId: identity.branchId,
          currency: currency,
          amountMinor: p.amountMinor,
          methodId: pay['payment_method_id'] as String?,
        );
      }
      await _audit(tx, 'payments', 'payment_refunded', p.paymentId, <String, Object?>{
        'amount_minor': p.amountMinor,
        'to_credit': toCredit,
      }, p.reasonText ?? p.reasonCode);
      await tx.insertEvent(
        contactId: pay['contact_id'] as String,
        typeKey: 'payment_refunded',
        data: <String, Object?>{'amount_minor': p.amountMinor, 'receipt_no': receipt},
      );
      return receipt;
    });
  }

  /// The clinic's money settings (defaults for anything the owner never set).
  Future<MoneySettings> moneySettings() async {
    final DbRow? org = await db.getOptional(
      'SELECT settings, currency FROM ${Tables.organizations} LIMIT 1',
    );
    Object? decoded;
    try {
      decoded = jsonDecode((org?['settings'] as String?) ?? '{}');
    } on Object {
      decoded = null;
    }
    final Object? money = decoded is Map<String, dynamic> ? decoded['money'] : null;
    return MoneySettings.fromJson(
      money is Map<String, dynamic> ? money : null,
      currencyExponent: CurrencyCode.of((org?['currency'] as String?) ?? 'EGP').exponent,
    );
  }

  /// The service booked for an appointment, ticked first when the visit is recorded.
  Future<String?> bookedItemId(String appointmentId) async {
    final DbRow? r = await db.getOptional(
      'SELECT item_id FROM ${Tables.appointments} WHERE id = ?',
      <Object?>[appointmentId],
    );
    return r?['item_id'] as String?;
  }

  /// The services the doctor already recorded on the appointment's visit (a doctor without
  /// billing.issue records the visit; reception issues the invoice later). Reception's checkout starts
  /// with exactly these ticked, so nothing the doctor did is lost or left unbilled.
  Future<List<RecordedService>> recordedServices(String appointmentId) async {
    final List<DbRow> rows = await db.getAll(
      'SELECT vi.item_id, vi.qty, vi.site FROM ${Tables.visitItems} vi '
      'JOIN ${Tables.visits} v ON v.id = vi.visit_id '
      "WHERE v.appointment_id = ? AND v.deleted_at IS NULL AND vi.deleted_at IS NULL "
      "AND vi.kind = 'service' ORDER BY vi.created_at",
      <Object?>[appointmentId],
    );
    return RecordedService.merge(<RecordedService>[
      for (final DbRow r in rows)
        RecordedService(
          itemId: r['item_id']! as String,
          qty: (r['qty'] as num?)?.toInt() ?? 1,
          site: (r['site'] as String?) ?? '',
        ),
    ]);
  }

  /// The clinic currency code.
  Future<String> currencyCode() async {
    final DbRow? org = await db.getOptional('SELECT currency FROM ${Tables.organizations} LIMIT 1');
    return (org?['currency'] as String?) ?? 'EGP';
  }

  /// Everything the receipt of [receiptNo] prints.
  Future<ReceiptEntity> receipt(String receiptNo) async {
    final List<DbRow> pays = await db.getAll(
      'SELECT * FROM ${Tables.payments} WHERE receipt_no = ? ORDER BY paid_at, id',
      <Object?>[receiptNo],
    );
    if (pays.isEmpty) {
      throw const NotFoundFailure();
    }
    final String contactId = pays.first['contact_id'] as String;
    final DbRow? contact = await db.getOptional(
      'SELECT full_name, code FROM ${Tables.contacts} WHERE id = ?',
      <Object?>[contactId],
    );
    final DbRow? org = await db.getOptional('SELECT * FROM ${Tables.organizations} LIMIT 1');
    final DbRow? branch = await db.getOptional(
      'SELECT name FROM ${Tables.branches} WHERE id = ?',
      <Object?>[pays.first['branch_id']],
    );
    final DbRow? by = await db.getOptional(
      'SELECT display_name FROM ${Tables.members} WHERE id = ?',
      <Object?>[pays.first['received_by']],
    );
    Map<String, dynamic> json(Object? raw) {
      try {
        final Object? v = jsonDecode((raw as String?) ?? '{}');
        return v is Map<String, dynamic> ? v : <String, dynamic>{};
      } on Object {
        return <String, dynamic>{};
      }
    }

    final String currency = (org?['currency'] as String?) ?? 'EGP';
    final Map<String, dynamic> settings = json(org?['settings']);
    final Map<String, dynamic> brand = json(org?['brand']);
    final Map<String, dynamic> address = brand['address'] is Map<String, dynamic>
        ? brand['address'] as Map<String, dynamic>
        : <String, dynamic>{};

    final Map<String, PaymentMethodEntity> methods = <String, PaymentMethodEntity>{
      for (final DbRow r in await db.getAll('SELECT * FROM ${Tables.paymentMethods}'))
        r['id'] as String: BillingModels.method(r),
    };
    final List<ReceiptPayment> payments = <ReceiptPayment>[];
    for (final DbRow p in pays) {
      final PaymentEntity e = BillingModels.payment(p);
      if (e.kind == PaymentKind.creditUse) {
        continue;
      }
      payments.add(
        ReceiptPayment(
          kind: e.kind,
          amountMinor: e.amountMinor,
          method: e.methodId == null ? null : methods[e.methodId],
          reference: e.reference,
          reasonText: e.reasonText,
        ),
      );
    }

    final List<String> invoiceIds = <String>{
      for (final DbRow p in pays)
        if (p['invoice_id'] != null) p['invoice_id'] as String,
    }.toList();
    final Map<String, int> paidOn = <String, int>{};
    for (final DbRow p in pays) {
      final String? id = p['invoice_id'] as String?;
      if (id != null) {
        paidOn[id] = (paidOn[id] ?? 0) + _i(p['amount_minor']);
      }
    }
    final List<DbRow> invoiceRows = <DbRow>[
      for (final String id in invoiceIds)
        ?await db.getOptional('SELECT * FROM ${Tables.invoices} WHERE id = ?', <Object?>[id]),
    ];
    // Old dues collected with today's visit: a bill issued on an earlier day is listed on its own, so the
    // lines and totals stay today's. A receipt that pays only old bills keeps the usual layout.
    final DateTime paidAt = DateTime.parse(pays.first['paid_at'] as String).toLocal();
    bool earlier(DbRow inv) {
      final DateTime at = DateTime.parse(inv['issued_at'] as String).toLocal();
      return DateTime(
        at.year,
        at.month,
        at.day,
      ).isBefore(DateTime(paidAt.year, paidAt.month, paidAt.day));
    }

    final bool mixed = invoiceRows.any(earlier) && !invoiceRows.every(earlier);
    final List<ReceiptEarlierBill> earlierBills = <ReceiptEarlierBill>[];
    final List<ReceiptLine> lines = <ReceiptLine>[];
    final List<String> numbers = <String>[];
    int subtotal = 0;
    int lineDisc = 0;
    int invDisc = 0;
    int total = 0;
    String? invReason;
    for (final DbRow inv in invoiceRows) {
      final String id = inv['id'] as String;
      if (mixed && earlier(inv)) {
        earlierBills.add(
          ReceiptEarlierBill(
            number: inv['number'] as String,
            issuedAt: DateTime.parse(inv['issued_at'] as String),
            paidMinor: paidOn[id] ?? 0,
          ),
        );
        continue;
      }
      numbers.add(inv['number'] as String);
      subtotal += _i(inv['subtotal_minor']);
      lineDisc += _i(inv['line_discount_minor']);
      invDisc += _i(inv['invoice_discount_minor']);
      total += _i(inv['total_minor']);
      invReason ??= inv['invoice_discount_reason_text'] as String?;
      final List<DbRow> ls = await db.getAll(
        'SELECT * FROM ${Tables.invoiceLines} WHERE invoice_id = ? ORDER BY sort',
        <Object?>[id],
      );
      for (final DbRow l in ls) {
        lines.add(
          ReceiptLine(
            description: l['description'] as String,
            qty: _i(l['qty']),
            unitMinor: _i(l['unit_price_minor']),
            listMinor: l['list_price_minor'] == null ? null : _i(l['list_price_minor']),
            discountMinor: _i(l['discount_minor']) + _i(l['invoice_discount_share_minor']),
            totalMinor: _i(l['total_minor']),
            site: l['site'] as String?,
          ),
        );
      }
    }
    final DbRow? bal = await db.getOptional(BillingSql.balance, <Object?>[contactId, contactId]);
    return ReceiptEntity(
      receiptNo: receiptNo,
      issuedAt: DateTime.parse(pays.first['paid_at'] as String),
      currency: currency,
      clinicName: (org?['name'] as String?) ?? '',
      branchName: (branch?['name'] as String?) ?? '',
      patientName: (contact?['full_name'] as String?) ?? '',
      patientCode: (contact?['code'] as String?) ?? '',
      lines: lines,
      payments: payments,
      invoiceNumbers: numbers,
      earlierBills: earlierBills,
      subtotalMinor: subtotal,
      lineDiscountMinor: lineDisc,
      invoiceDiscountMinor: invDisc,
      invoiceDiscountReason: invReason,
      totalMinor: total,
      paidNowMinor: payments
          .where((ReceiptPayment p) => p.kind != PaymentKind.refund)
          .fold<int>(0, (int a, ReceiptPayment p) => a + p.amountMinor),
      balanceMinor: _i(bal?['owed']),
      receivedBy: (by?['display_name'] as String?) ?? '',
      settings: MoneySettings.fromJson(
        settings['money'] is Map<String, dynamic>
            ? settings['money'] as Map<String, dynamic>
            : null,
        currencyExponent: CurrencyCode.of(currency).exponent,
      ),
      phone: brand['phone'] as String?,
      addressAr: address['ar'] as String?,
      addressEn: address['en'] as String?,
    );
  }

  // ---- the queue's arrival (specs/005 research R11) ----

  @override
  Future<void> arrived(DbTransaction tx, String appointmentId) async {
    final MoneySettings money = await _settingsIn(tx);
    if (!money.feeDueOnArrival || !await _mayIssue(tx)) {
      return;
    }
    final DbRow? a = await tx.getOptional(
      'SELECT contact_id, branch_id, doctor_id, item_id, kind FROM ${Tables.appointments} WHERE id = ?',
      <Object?>[appointmentId],
    );
    if (a == null) {
      return;
    }
    final String? itemId = a['item_id'] as String?;
    final bool followUp = a['kind'] == AppointmentKind.followUp.value;
    final String doctorId = a['doctor_id'] as String;
    // The services charged automatically besides the opening one (phase 2 visit charge rules). A follow-up
    // with no opening service is free: nothing is charged.
    final List<String> extras = followUp && itemId == null
        ? const <String>[]
        : await autoCharges(
            tx.getAll,
            tx.getOptional,
            doctorId: doctorId,
            contactId: a['contact_id'] as String,
            followUp: followUp,
            entryItemId: itemId,
          );
    if (itemId == null && extras.isEmpty) {
      // A walk-in (or a booking without a service): billed when the visit is recorded.
      return;
    }
    final DbRow? already = await tx.getOptional(
      'SELECT 1 AS x FROM ${Tables.invoices} i WHERE i.appointment_id = ? '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id)',
      <Object?>[appointmentId],
    );
    if (already != null) {
      return;
    }
    final List<VisitLineParams> lines = <VisitLineParams>[];
    for (final String id in <String>[?itemId, ...extras]) {
      final ListPrice price = await _listPriceWith(
        tx.getOptional,
        itemId: id,
        doctorId: doctorId,
        branchId: a['branch_id'] as String?,
      );
      final DbRow? item = await tx.getOptional(
        'SELECT name FROM ${Tables.catalogItems} WHERE id = ?',
        <Object?>[id],
      );
      if (price.minor == null || item == null) {
        // No price yet: the arrival goes on, and this service is billed when the visit is recorded.
        continue;
      }
      lines.add(
        VisitLineParams(
          itemId: id,
          description: item['name'] as String,
          qty: 1,
          unitPriceMinor: price.minor!,
          listPriceMinor: price.minor,
        ),
      );
    }
    if (lines.isEmpty) {
      return;
    }
    final String currency = await _currency(tx);
    await _insertInvoice(
      tx,
      RecordVisitParams(
        contactId: a['contact_id'] as String,
        doctorId: doctorId,
        branchId: a['branch_id'] as String,
        appointmentId: appointmentId,
        roundMinor: money.roundMinor,
        lines: lines,
      ),
      lines: lines,
      currency: currency,
      visitId: null,
      replacesId: null,
      allowInvoiceDiscount: false,
    );
  }

  /// The services a visit of [doctorId] is charged automatically (specialty and doctor rules), besides
  /// [entryItemId]. "First visit" means the patient has no finished visit in the doctor's specialty yet.
  Future<List<String>> autoCharges(
    Future<List<DbRow>> Function(String sql, [List<Object?> args]) all,
    Future<DbRow?> Function(String sql, [List<Object?> args]) one, {
    required String doctorId,
    required String contactId,
    required bool followUp,
    String? entryItemId,
  }) async {
    final List<VisitChargeRule> rules = <VisitChargeRule>[
      for (final DbRow r in await all(LocalChargeRulesDatasource.rulesSql))
        ?LocalChargeRulesDatasource.fromRow(r),
    ];
    if (rules.isEmpty) {
      return const <String>[];
    }
    final ({String? departmentId, List<ServiceEntity> offered})? o = await OfferedSql.of(
      all,
      doctorId,
    );
    final String? dep = o?.departmentId;
    final DbRow? seen = await one(
      'SELECT 1 AS x FROM ${Tables.visits} v WHERE v.contact_id = ? AND v.deleted_at IS NULL '
      'AND (v.department_id = ? OR (v.department_id IS NULL AND v.doctor_id = ?)) LIMIT 1',
      <Object?>[contactId, dep, doctorId],
    );
    return VisitCharges.extras(
      rules: rules,
      doctorId: doctorId,
      departmentId: dep,
      isFollowUp: followUp,
      isFirstVisit: seen == null,
      entryItemId: entryItemId,
      offeredIds: o == null ? null : <String>{for (final ServiceEntity s in o.offered) s.id},
    );
  }

  @override
  Future<void> undone(DbTransaction tx, String appointmentId) async {
    final List<DbRow> rows = await tx.getAll(
      'SELECT i.id, i.contact_id FROM ${Tables.invoices} i WHERE i.appointment_id = ? AND i.visit_id IS NULL '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id) '
      'AND COALESCE((SELECT SUM(amount_minor) FROM ${Tables.payments} p WHERE p.invoice_id = i.id), 0) = 0',
      <Object?>[appointmentId],
    );
    for (final DbRow r in rows) {
      await _insertVoid(
        tx,
        r['id'] as String,
        'arrival_undone',
        null,
        contactId: r['contact_id'] as String,
      );
    }
  }

  /// The member on this PC issues invoices (billing.issue, or the owner role). A room assistant
  /// checking a patient in makes no fee invoice: it is issued when the visit is billed. Unknown member
  /// or role (plain tests): yes, the server holds an invoice issued without the permission anyway.
  Future<bool> _mayIssue(DbTransaction tx) async {
    final DbRow? r = await tx.getOptional(
      'SELECT r.key AS role_key, r.permissions AS permissions FROM ${Tables.members} m '
      'JOIN ${Tables.roles} r ON r.id = m.role_id WHERE m.id = ?',
      <Object?>[identity.memberId],
    );
    if (r == null) {
      return true;
    }
    if (r['role_key'] == 'owner') {
      return true;
    }
    final Object? raw = r['permissions'];
    try {
      final Object? perms = raw is String ? jsonDecode(raw) : raw;
      return perms is Map && perms['billing.issue'] == true;
    } on FormatException {
      return false;
    }
  }

  Future<MoneySettings> _settingsIn(DbTransaction tx) async {
    final DbRow? org = await tx.getOptional(
      'SELECT settings, currency FROM ${Tables.organizations} LIMIT 1',
    );
    Object? decoded;
    try {
      decoded = jsonDecode((org?['settings'] as String?) ?? '{}');
    } on Object {
      decoded = null;
    }
    final Object? money = decoded is Map<String, dynamic> ? decoded['money'] : null;
    return MoneySettings.fromJson(
      money is Map<String, dynamic> ? money : null,
      currencyExponent: CurrencyCode.of((org?['currency'] as String?) ?? 'EGP').exponent,
    );
  }

  /// The owner reverses a flagged money row: an unpaid invoice is voided, a payment is refunded in full
  /// (what is left of it), both with the reason `review_reversed`. Returns the row that reverses it.
  Future<({String entity, String id})> reverseFlagged(
    String entity,
    String entityId,
    String? reasonText,
  ) {
    return db.writeTransaction((DbTransaction tx) async {
      if (entity == 'invoices') {
        final DbRow? inv = await tx.getOptional(
          'SELECT contact_id FROM ${Tables.invoices} WHERE id = ?',
          <Object?>[entityId],
        );
        if (inv == null) {
          throw const NotFoundFailure();
        }
        final String id = await _insertVoid(
          tx,
          entityId,
          'review_reversed',
          reasonText,
          contactId: inv['contact_id'] as String,
          enforce: true,
        );
        return (entity: 'invoice_voids', id: id);
      }
      if (entity == 'payments') {
        final DbRow? pay = await tx.getOptional(
          'SELECT * FROM ${Tables.payments} WHERE id = ?',
          <Object?>[entityId],
        );
        if (pay == null || (pay['kind'] != 'payment' && pay['kind'] != 'deposit')) {
          throw const CannotReverseFailure();
        }
        final DbRow? earlier = await tx.getOptional(
          'SELECT COALESCE(-SUM(amount_minor), 0) AS s FROM ${Tables.payments} WHERE reverses_payment_id = ?',
          <Object?>[entityId],
        );
        final int max = RefundRules.maxRefund(
          paymentMinor: _i(pay['amount_minor']),
          earlierRefundsMinor: _i(earlier?['s']),
        );
        if (max <= 0) {
          throw RefundTooLargeFailure(max);
        }
        final String receipt = await numbering.nextReceiptNumber(tx);
        final String id = await _insertPayment(
          tx,
          receiptNo: receipt,
          groupId: _uuid.v4(),
          kind: 'refund',
          contactId: pay['contact_id'] as String,
          branchId: identity.branchId,
          currency: pay['currency'] as String,
          amountMinor: -max,
          invoiceId: pay['invoice_id'] as String?,
          methodId: pay['payment_method_id'] as String?,
          reversesPaymentId: entityId,
          reasonCode: 'review_reversed',
          reasonText: reasonText,
        );
        await _audit(tx, 'payments', 'payment_refunded', entityId, <String, Object?>{
          'amount_minor': max,
          'from_review': true,
        }, reasonText ?? 'review_reversed');
        return (entity: 'payments', id: id);
      }
      if (entity == 'cash_transfers') {
        final DbRow? t = await tx.getOptional(
          'SELECT * FROM ${Tables.cashTransfers} WHERE id = ?',
          <Object?>[entityId],
        );
        final String? dayId = await cashDay?.openDayId(tx);
        if (t == null || _i(t['amount_minor']) <= 0 || dayId == null) {
          throw const CannotReverseFailure();
        }
        // The correction goes on today's open day; the closed one is never changed.
        final String id = await tx.insert(Tables.cashTransfers, <String, Object?>{
          'cash_day_id': dayId,
          'from_account_id': t['from_account_id'],
          'to_account_id': t['to_account_id'],
          'amount_minor': -_i(t['amount_minor']),
          'reverses_transfer_id': entityId,
          'reason': reasonText,
          'moved_by': identity.memberId,
          'moved_at': _stamp,
        });
        await _audit(tx, 'cash_transfers', 'cash_transfer_reversed', id, <String, Object?>{
          'reverses': entityId,
          'from_review': true,
        }, reasonText ?? 'review_reversed');
        return (entity: 'cash_transfers', id: id);
      }
      throw const CannotReverseFailure();
    });
  }

  // ---- inside a transaction ----

  Future<String> _currency(DbTransaction tx) async {
    final DbRow? r = await tx.getOptional('SELECT currency FROM ${Tables.organizations} LIMIT 1');
    return (r?['currency'] as String?) ?? 'EGP';
  }

  Future<String> _saveVisit(DbTransaction tx, RecordVisitParams p) async {
    final DbRow? dept = await tx.getOptional(
      'SELECT department_id FROM ${Tables.doctors} WHERE id = ?',
      <Object?>[p.doctorId],
    );
    String? visitId;
    if (p.appointmentId != null) {
      final DbRow? old = await tx.getOptional(
        'SELECT id FROM ${Tables.visits} WHERE appointment_id = ? AND deleted_at IS NULL',
        <Object?>[p.appointmentId],
      );
      visitId = old?['id'] as String?;
    }
    if (visitId == null) {
      visitId = await tx.insert(Tables.visits, <String, Object?>{
        'contact_id': p.contactId,
        'branch_id': p.branchId,
        'doctor_id': p.doctorId,
        'department_id': dept?['department_id'],
        'appointment_id': p.appointmentId,
        'visited_at': _stamp,
        'notes': _blank(p.notes),
        ..._followUp(p),
      });
    } else {
      // With billing.issue only (readiness D3) the notes, follow-up and diagnoses stay as they are.
      if (p.clinical) {
        await tx.update(Tables.visits, visitId, <String, Object?>{
          'notes': _blank(p.notes),
          ..._followUp(p),
        });
      }
      // The visit is recorded again: its earlier items are replaced (a soft delete, never a delete).
      final List<DbRow> items = await tx.getAll(
        'SELECT id FROM ${Tables.visitItems} WHERE visit_id = ? AND deleted_at IS NULL'
        "${p.clinical ? '' : " AND kind = 'service'"}",
        <Object?>[visitId],
      );
      for (final DbRow i in items) {
        await tx.update(Tables.visitItems, i['id'] as String, <String, Object?>{
          'deleted_at': _stamp,
        });
      }
    }
    for (final VisitLineParams l in p.lines) {
      await tx.insert(Tables.visitItems, <String, Object?>{
        'visit_id': visitId,
        'item_id': l.itemId,
        'kind': 'service',
        'qty': l.qty,
        'site': _blank(l.site),
        'notes': _blank(l.notes),
      });
    }
    // specs/031 F-07: a service done on the planned teeth ticks the accepted plan's step (and may finish it).
    await PlanVisitTicks.tick(
      tx,
      contactId: p.contactId,
      visitId: visitId,
      lines: <({String itemId, String? site})>[
        for (final VisitLineParams l in p.lines) (itemId: l.itemId, site: l.site),
      ],
      now: _stamp,
    );
    for (final String d in p.diagnosisItemIds) {
      await tx.insert(Tables.visitItems, <String, Object?>{
        'visit_id': visitId,
        'item_id': d,
        'kind': 'diagnosis',
        'qty': 1,
      });
      await tx.insertEvent(
        contactId: p.contactId,
        typeKey: 'diagnosis_recorded',
        data: <String, Object?>{'visit_id': visitId, 'item_id': d},
      );
    }
    await tx.insertEvent(
      contactId: p.contactId,
      typeKey: 'visit_recorded',
      data: <String, Object?>{
        'visit_id': visitId,
        'doctor_id': p.doctorId,
        'services': p.lines.length,
      },
    );
    return visitId;
  }

  /// The doctor's follow-up grant (specs/visit-flow Phase 3): until the clinic date plus the days.
  Map<String, Object?> _followUp(RecordVisitParams p) {
    final int? days = p.followUpDays;
    final String? fee = p.followUpFee;
    if (days == null || fee == null) {
      return <String, Object?>{VisitsCols.followUpUntil: null, VisitsCols.followUpFee: null};
    }
    final DateTime until = ClinicTime.at(
      clock.now(),
      ClinicTime.clinicZone,
    ).date.add(Duration(days: days));
    String two(int v) => v.toString().padLeft(2, '0');
    return <String, Object?>{
      VisitsCols.followUpUntil: '${until.year}-${two(until.month)}-${two(until.day)}',
      VisitsCols.followUpFee: fee,
    };
  }

  static String? _blank(String? v) => (v ?? '').trim().isEmpty ? null : v!.trim();

  Future<List<BilledInvoice>> _billedForAppointment(DbTransaction tx, String? appointmentId) async {
    if (appointmentId == null) {
      return const <BilledInvoice>[];
    }
    final List<DbRow> rows = await tx.getAll(BillingSql.invoicesOfAppointment, <Object?>[
      appointmentId,
    ]);
    final List<BilledInvoice> out = <BilledInvoice>[];
    for (final DbRow r in rows) {
      final List<DbRow> lines = await tx.getAll(
        'SELECT item_id, qty FROM ${Tables.invoiceLines} WHERE invoice_id = ?',
        <Object?>[r['id']],
      );
      out.add(
        BilledInvoice(
          id: r['id'] as String,
          lines: <BilledLine>[
            for (final DbRow l in lines)
              if (l['item_id'] != null) BilledLine(l['item_id'] as String, _i(l['qty'])),
          ],
          paidNetMinor: _i(r['paid_net']),
          voided: _i(r['voided']) == 1,
        ),
      );
    }
    return out;
  }

  Future<String> _insertInvoice(
    DbTransaction tx,
    RecordVisitParams p, {
    required List<VisitLineParams> lines,
    required String currency,
    required String? visitId,
    required String? replacesId,
    required bool allowInvoiceDiscount,
  }) async {
    final DiscountSpec? invSpec = allowInvoiceDiscount ? p.invoiceDiscount : null;
    final InvoiceResult r = DiscountMath.apply(
      <LineInput>[
        for (final VisitLineParams l in lines)
          LineInput(qty: l.qty, unitMinor: l.unitPriceMinor, discount: l.discount),
      ],
      invSpec,
      roundMinor: p.roundMinor,
    );
    for (final VisitLineParams l in lines) {
      if (l.discount != null && (l.discountReasonCode ?? '').isEmpty) {
        throw const ReasonRequiredFailure();
      }
    }
    if (r.invoiceDiscountMinor > 0 && (p.invoiceDiscountReasonCode ?? '').isEmpty) {
      throw const ReasonRequiredFailure();
    }
    // An approved request (T043) stands in for the limit; the server checks it again.
    if (p.approvalId == null &&
        !DiscountMath.withinLimit(
          subtotalMinor: r.subtotalMinor,
          totalDiscountMinor: r.lineDiscountMinor + r.invoiceDiscountMinor,
          maxPct: p.maxDiscountPct,
        )) {
      throw OverDiscountLimitFailure(p.maxDiscountPct!);
    }
    final String number = await numbering.nextInvoiceNumber(tx);
    final String invoiceId = await tx.insert(Tables.invoices, <String, Object?>{
      if (p.invoiceId != null) 'id': p.invoiceId,
      'number': number,
      'contact_id': p.contactId,
      'branch_id': p.branchId,
      'doctor_id': p.doctorId,
      'visit_id': visitId,
      'appointment_id': p.appointmentId,
      'replaces_invoice_id': replacesId,
      'currency': currency,
      'subtotal_minor': r.subtotalMinor,
      'line_discount_minor': r.lineDiscountMinor,
      'invoice_discount_minor': r.invoiceDiscountMinor,
      'invoice_discount_reason_code': r.invoiceDiscountMinor > 0
          ? p.invoiceDiscountReasonCode
          : null,
      'invoice_discount_reason_text': r.invoiceDiscountMinor > 0
          ? _blank(p.invoiceDiscountReasonText)
          : null,
      'total_minor': r.totalMinor,
      'payer_share_minor': 0,
      'line_count': lines.length,
      'issued_at': _stamp,
      'issued_by': identity.memberId,
    });
    // The approval is cited once, on the line with the largest discount share. With only an invoice
    // discount no line cites it; the server still clears the invoice flag from the approval itself.
    final int citing = p.approvalId == null ? -1 : _largestDiscountLine(lines, r.lines);
    for (int i = 0; i < lines.length; i++) {
      final VisitLineParams l = lines[i];
      final LineResult lr = r.lines[i];
      final String source = l.listPriceMinor == null
          ? 'typed'
          : (l.unitPriceMinor == l.listPriceMinor ? 'rule' : 'edited');
      await tx.insert(Tables.invoiceLines, <String, Object?>{
        'invoice_id': invoiceId,
        InvoiceLinesCols.assistantId: l.assistantId,
        'item_id': l.itemId,
        'description': l.description,
        'qty': l.qty,
        'site': _blank(l.site),
        'list_price_minor': l.listPriceMinor,
        'unit_price_minor': l.unitPriceMinor,
        'price_source': source,
        'discount_minor': lr.discountMinor,
        'discount_reason_code': lr.discountMinor > 0 ? l.discountReasonCode : null,
        'discount_reason_text': lr.discountMinor > 0 ? _blank(l.discountReasonText) : null,
        'invoice_discount_share_minor': lr.shareMinor,
        'total_minor': lr.totalMinor,
        'doctor_id': p.doctorId,
        // The item's lab or material cost (specs/015 T026), taken off a share that deducts it.
        'external_cost_minor': await EarningsHook.externalCost(
          tx,
          itemId: l.itemId,
          qty: l.qty,
          unitPriceMinor: l.unitPriceMinor,
        ),
        'sort': i,
        if (i == citing) 'approval_id': p.approvalId,
      });
      if (source != 'rule') {
        await _audit(
          tx,
          'invoices',
          source == 'typed' ? 'price_typed' : 'price_edited',
          invoiceId,
          <String, Object?>{
            'item_id': l.itemId,
            'list_minor': l.listPriceMinor,
            'charged_minor': l.unitPriceMinor,
          },
          null,
        );
      }
    }
    if (r.lineDiscountMinor + r.invoiceDiscountMinor > 0) {
      await _audit(tx, 'invoices', 'discount_given', invoiceId, <String, Object?>{
        'line_discount_minor': r.lineDiscountMinor,
        'invoice_discount_minor': r.invoiceDiscountMinor,
        'subtotal_minor': r.subtotalMinor,
      }, _blank(p.invoiceDiscountReasonText) ?? p.invoiceDiscountReasonCode);
    }
    await _earnings.afterInvoice(tx, invoiceId);
    await tx.insertEvent(
      contactId: p.contactId,
      typeKey: 'invoice_issued',
      data: <String, Object?>{
        'invoice_id': invoiceId,
        'number': number,
        'total_minor': r.totalMinor,
      },
    );
    return invoiceId;
  }

  /// Index of the line whose own discount is the largest share of its gross, or -1 when no line has one.
  static int _largestDiscountLine(List<VisitLineParams> lines, List<LineResult> results) {
    int best = -1;
    double bestPct = 0;
    for (int i = 0; i < lines.length; i++) {
      final int gross = lines[i].qty * lines[i].unitPriceMinor;
      final int disc = results[i].discountMinor;
      if (disc <= 0 || gross <= 0) {
        continue;
      }
      final double pct = disc / gross;
      if (pct > bestPct) {
        bestPct = pct;
        best = i;
      }
    }
    return best;
  }

  Future<String> _insertVoid(
    DbTransaction tx,
    String invoiceId,
    String reasonCode,
    String? reasonText, {
    required String contactId,
    bool enforce = false,
    String? approvalId,
    String? id,
  }) async {
    if (enforce) {
      final DbRow? state = await tx.getOptional(
        'SELECT (SELECT COALESCE(SUM(amount_minor), 0) FROM ${Tables.payments} WHERE invoice_id = ?) AS paid, '
        'EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} WHERE invoice_id = ?) AS voided',
        <Object?>[invoiceId, invoiceId],
      );
      if (_i(state?['voided']) == 1) {
        throw const AlreadyVoidFailure();
      }
      if (_i(state?['paid']) != 0) {
        throw const HasPaymentsFailure();
      }
      if (reasonCode.isEmpty) {
        throw const ReasonRequiredFailure();
      }
    }
    final String voidedAt = _stamp;
    final String voidId = await tx.insert(Tables.invoiceVoids, <String, Object?>{
      'id': ?id,
      'invoice_id': invoiceId,
      'reason_code': reasonCode,
      'reason_text': _blank(reasonText),
      'voided_by': identity.memberId,
      'voided_at': voidedAt,
      'approval_id': approvalId,
    });
    await _earnings.afterVoid(tx, invoiceId, voidId, voidedAt);
    await _audit(tx, 'invoices', 'invoice_voided', invoiceId, <String, Object?>{
      'reason_code': reasonCode,
    }, _blank(reasonText) ?? reasonCode);
    await tx.insertEvent(
      contactId: contactId,
      typeKey: 'invoice_voided',
      data: <String, Object?>{'invoice_id': invoiceId, 'reason_code': reasonCode},
    );
    return voidId;
  }

  Future<void> _finishAppointment(DbTransaction tx, String? appointmentId) async {
    if (appointmentId == null) {
      return;
    }
    final DbRow? a = await tx.getOptional(
      'SELECT status FROM ${Tables.appointments} WHERE id = ?',
      <Object?>[appointmentId],
    );
    final String? status = a?['status'] as String?;
    if (status != 'arrived' && status != 'in_room') {
      return;
    }
    final DbRow? t = await tx.getOptional(
      'SELECT id FROM ${Tables.queueTickets} WHERE appointment_id = ? AND deleted_at IS NULL '
      "AND status <> 'undone'",
      <Object?>[appointmentId],
    );
    final DbRow? before = t == null
        ? null
        : await tx.getOptional(QueueStepLog.ticketById, <Object?>[t['id']]);
    final String? stage = before?['status'] as String?;
    // A recorded visit says the patient saw the doctor: a called or in-room patient is done. A
    // patient still waiting stays in the line (a visit saved early, or for the wrong patient):
    // nothing is assumed, and reception finishes them when they really go in.
    if (stage == 'waiting') {
      return;
    }
    await tx.update(Tables.appointments, appointmentId, <String, Object?>{'status': 'done'});
    if (before != null && (stage == 'called' || stage == 'in_room')) {
      final String at = _stamp;
      await tx.update(Tables.queueTickets, before['id']! as String, <String, Object?>{
        'status': 'done',
        'done_at': at,
        'in_room_at': before['in_room_at'] ?? before['called_at'] ?? at,
      });
      // Kept as a step, so "Undo last step" puts the patient back as they were.
      await QueueStepLog.write(tx, before: before, action: 'done', to: 'done', at: at);
    }
  }

  Future<List<OpenInvoice>> _openOf(DbTransaction tx, String contactId) async {
    final List<DbRow> rows = await tx.getAll(BillingSql.openInvoices, <Object?>[contactId]);
    return <OpenInvoice>[
      for (final DbRow r in rows)
        OpenInvoice(
          id: r['id'] as String,
          number: r['number'] as String,
          issuedAt: DateTime.parse(r['issued_at'] as String),
          owedMinor: _i(r['owed']),
        ),
    ];
  }

  /// The open invoices of one appointment (the ones just made and any earlier unpaid ones).
  Future<List<OpenInvoice>> _openOfAppointment(
    DbTransaction tx,
    String contactId,
    String? appointmentId,
    List<String> newIds,
  ) async {
    final List<OpenInvoice> all = await _openOf(tx, contactId);
    final Set<String> mine = <String>{...newIds};
    if (appointmentId != null) {
      final List<DbRow> rows = await tx.getAll(
        'SELECT id FROM ${Tables.invoices} WHERE appointment_id = ?',
        <Object?>[appointmentId],
      );
      mine.addAll(rows.map((DbRow r) => r['id'] as String));
    }
    return all.where((OpenInvoice o) => mine.contains(o.id)).toList();
  }

  Future<PaymentMethodEntity> _method(DbTransaction tx, String id, String? reference) async {
    final DbRow? r = await tx.getOptional(
      'SELECT * FROM ${Tables.paymentMethods} WHERE id = ? AND deleted_at IS NULL',
      <Object?>[id],
    );
    if (r == null) {
      throw const NotFoundFailure();
    }
    final PaymentMethodEntity m = BillingModels.method(r);
    if (!m.isActive) {
      throw const MethodOffFailure();
    }
    if (m.needsReference && (reference ?? '').trim().isEmpty) {
      throw const ReferenceRequiredFailure();
    }
    return m;
  }

  /// Takes [amountMinor] (cash-like) and [creditUseMinor] (from the patient's credit) over [open], oldest
  /// first; what is left of the amount becomes a deposit. One receipt number covers every row.
  Future<({String receiptNo, int paid})> _collectInside(
    DbTransaction tx, {
    required String contactId,
    required String branchId,
    required String currency,
    required List<OpenInvoice> open,
    required int amountMinor,
    required String methodId,
    required String? reference,
    required int creditUseMinor,
    List<_Link> links = const <_Link>[],
    bool linkDeposit = false,
  }) async {
    if (amountMinor < 0 || creditUseMinor < 0) {
      throw const NothingOwedFailure();
    }
    PaymentMethodEntity? method;
    if (amountMinor > 0) {
      method = await _method(tx, methodId, reference);
    }
    final String receipt = await numbering.nextReceiptNumber(tx);
    final String group = _uuid.v4();
    List<OpenInvoice> left = open;

    if (creditUseMinor > 0) {
      final SplitResult credit = PaymentSplit.oldestFirst(left, creditUseMinor);
      for (final (String invoiceId, int amount) in credit.parts) {
        await _insertPayment(
          tx,
          receiptNo: receipt,
          groupId: group,
          kind: 'credit_use',
          contactId: contactId,
          branchId: branchId,
          currency: currency,
          amountMinor: -amount,
        );
        await _insertPayment(
          tx,
          receiptNo: receipt,
          groupId: group,
          kind: 'credit_use',
          contactId: contactId,
          branchId: branchId,
          currency: currency,
          amountMinor: amount,
          invoiceId: invoiceId,
        );
      }
      left = <OpenInvoice>[
        for (final OpenInvoice o in left)
          OpenInvoice(
            id: o.id,
            number: o.number,
            issuedAt: o.issuedAt,
            owedMinor:
                o.owedMinor -
                credit.parts
                    .where(((String, int) x) => x.$1 == o.id)
                    .fold<int>(0, (int a, (String, int) x) => a + x.$2),
          ),
      ];
    }

    int paid = 0;
    if (amountMinor > 0) {
      final SplitResult split = PaymentSplit.oldestFirst(left, amountMinor);
      for (final (String invoiceId, int amount) in split.parts) {
        for (final (int piece, _Link? link) in _cut(amount, links)) {
          await _insertPayment(
            tx,
            receiptNo: receipt,
            groupId: group,
            kind: 'payment',
            contactId: contactId,
            branchId: branchId,
            currency: currency,
            amountMinor: piece,
            invoiceId: invoiceId,
            methodId: method!.id,
            reference: reference,
            scheduleId: link?.scheduleId,
            scheduleSeq: link?.seq,
          );
        }
        paid += amount;
        await tx.insertEvent(
          contactId: contactId,
          typeKey: 'payment_received',
          data: <String, Object?>{
            'invoice_id': invoiceId,
            'amount_minor': amount,
            'receipt_no': receipt,
          },
        );
      }
      if (split.extraToCreditMinor > 0) {
        // On an agreement with no invoice the instalment money is a deposit linked to the agreement; what is
        // above the open instalments (and any extra on an invoice) is an ordinary deposit.
        for (final (int piece, _Link? link) in _cut(
          split.extraToCreditMinor,
          linkDeposit ? links : const <_Link>[],
        )) {
          await _insertPayment(
            tx,
            receiptNo: receipt,
            groupId: group,
            kind: 'deposit',
            contactId: contactId,
            branchId: branchId,
            currency: currency,
            amountMinor: piece,
            methodId: method!.id,
            reference: reference,
            scheduleId: link?.scheduleId,
            scheduleSeq: link?.seq,
          );
        }
        paid += split.extraToCreditMinor;
        await tx.insertEvent(
          contactId: contactId,
          typeKey: 'deposit_received',
          data: <String, Object?>{'amount_minor': split.extraToCreditMinor, 'receipt_no': receipt},
        );
      }
    }
    if (creditUseMinor > 0) {
      await tx.insertEvent(
        contactId: contactId,
        typeKey: 'credit_used',
        data: <String, Object?>{'amount_minor': creditUseMinor, 'receipt_no': receipt},
      );
    }
    return (receiptNo: receipt, paid: paid);
  }

  /// Cuts [amount] into pieces for the open instalments in [queue] (each piece no larger than what is left of
  /// its instalment; [queue] is used up as it goes); what is above them is one piece with no link.
  List<(int, _Link?)> _cut(int amount, List<_Link> queue) {
    final List<(int, _Link?)> out = <(int, _Link?)>[];
    int rest = amount;
    for (final _Link l in queue) {
      if (rest <= 0) {
        break;
      }
      final int take = l.left < rest ? l.left : rest;
      if (take <= 0) {
        continue;
      }
      l.left -= take;
      rest -= take;
      out.add((take, l));
    }
    if (rest > 0) {
      out.add((rest, null));
    }
    return out;
  }

  /// The receipt of a payment row already written with [id] (a second run of the same step);
  /// null when there is none, or no id was chosen ahead.
  Future<String?> _receiptOf(DbTransaction tx, String? id) async {
    if (id == null) {
      return null;
    }
    final DbRow? r = await tx.getOptional(
      'SELECT receipt_no FROM ${Tables.payments} WHERE id = ?',
      <Object?>[id],
    );
    return r == null ? null : (r['receipt_no'] as String? ?? '');
  }

  Future<String> _insertPayment(
    DbTransaction tx, {
    String? id,
    required String receiptNo,
    required String groupId,
    required String kind,
    required String contactId,
    required String branchId,
    required String currency,
    required int amountMinor,
    String? invoiceId,
    String? methodId,
    String? reference,
    String? reversesPaymentId,
    String? reasonCode,
    String? reasonText,
    String? approvalId,
    String? appointmentId,
    String? scheduleId,
    int? scheduleSeq,
  }) async {
    // A payment carries the cash day this PC has open (slice 006). Cash needs one when the clinic asks for it;
    // credit use never touches the drawer.
    String? cashDayId;
    if (kind != 'credit_use' && cashDay != null) {
      cashDayId = await cashDay!.openDayId(tx);
      if (cashDayId == null && methodId != null) {
        final DbRow? m = await tx.getOptional(
          'SELECT kind FROM ${Tables.paymentMethods} WHERE id = ?',
          <Object?>[methodId],
        );
        if (m?['kind'] == 'cash') {
          throw const CashDayNotOpenFailure();
        }
      }
    }
    final String? accountId = await _destinationOf(tx, methodId, reversesPaymentId);
    final String paymentId = await tx.insert(Tables.payments, <String, Object?>{
      'id': ?id,
      'receipt_no': receiptNo,
      'group_id': groupId,
      'kind': kind,
      'contact_id': contactId,
      'branch_id': branchId,
      'invoice_id': invoiceId,
      'payment_method_id': methodId,
      'reverses_payment_id': reversesPaymentId,
      'amount_minor': amountMinor,
      'currency': currency,
      'reference': _blank(reference),
      'reason_code': reasonCode,
      'reason_text': _blank(reasonText),
      'approval_id': approvalId,
      'appointment_id': ?appointmentId,
      PaymentsCols.scheduleId: scheduleId,
      PaymentsCols.scheduleSeq: scheduleSeq,
      'received_by': identity.memberId,
      'paid_at': _stamp,
      'cash_day_id': cashDayId,
      PaymentsCols.accountId: accountId,
    });
    // A payment, credit use or refund on an invoice passes the doctors' shares (a deposit earns
    // nothing until it is used).
    if (invoiceId != null && kind != 'deposit') {
      await _earnings.afterPayment(tx, paymentId);
    }
    return paymentId;
  }

  /// Where the money of a payment goes, snapshotted at collection (specs/012 R9): the method's account,
  /// null for cash (the drawer of this PC) and for credit use. A refund leaves the account the payment it
  /// reverses went to, so a later change of the method's account never moves old money.
  Future<String?> _destinationOf(
    DbTransaction tx,
    String? methodId,
    String? reversesPaymentId,
  ) async {
    if (methodId == null) {
      return null;
    }
    final DbRow? m = await tx.getOptional(
      'SELECT ${PaymentMethodsCols.kind}, ${PaymentMethodsCols.destAccountId} '
      'FROM ${Tables.paymentMethods} WHERE id = ?',
      <Object?>[methodId],
    );
    if (m == null || m[PaymentMethodsCols.kind] == 'cash') {
      return null;
    }
    if (reversesPaymentId != null) {
      final DbRow? original = await tx.getOptional(
        'SELECT ${PaymentsCols.accountId}, ${PaymentsCols.paymentMethodId} FROM ${Tables.payments} WHERE id = ?',
        <Object?>[reversesPaymentId],
      );
      final String? kept = original?[PaymentsCols.accountId] as String?;
      if (kept != null && original?[PaymentsCols.paymentMethodId] == methodId) {
        return kept;
      }
    }
    return m[PaymentMethodsCols.destAccountId] as String?;
  }

  Future<void> _audit(
    DbTransaction tx,
    String entity,
    String action,
    String entityId,
    Map<String, Object?> diff,
    String? reason,
  ) {
    return tx.insert(Tables.auditLog, <String, Object?>{
      'actor_member_id': identity.memberId,
      'entity': entity,
      'entity_id': entityId,
      'action': action,
      'diff': jsonEncode(diff),
      'reason': reason,
      'at': _stamp,
    });
  }
}

/// The open instalment a collection is being cut for: what is left of it as the pieces are written.
class _Link {
  _Link(this.scheduleId, this.seq, this.left);

  final String scheduleId;
  final int seq;
  int left;
}

extension on VisitLineParams {
  VisitLineParams copyQty(int qty) => VisitLineParams(
    itemId: itemId,
    description: description,
    qty: qty,
    unitPriceMinor: unitPriceMinor,
    listPriceMinor: listPriceMinor,
    site: site,
    notes: notes,
    discount: discount,
    discountReasonCode: discountReasonCode,
    discountReasonText: discountReasonText,
    assistantId: assistantId,
  );
}
