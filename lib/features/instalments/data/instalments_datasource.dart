import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/cols/payment_schedule_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning_mode.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';

/// Instalment agreements on this PC (specs/032 §D). Sent through `save_payment_schedule`; the server checks the
/// totals again. What is paid is the net of the ordinary payments on the agreement's invoices (the same rule as
/// the server's `payment_schedule_lines`): this PC holds every payment its role may see, and a role that holds
/// no payments sees no agreement figures (the screens are behind billing.collect / reports.view).
class InstalmentsDatasource {
  const InstalmentsDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  static const String _s = 's';

  /// The agreement's own invoice and the invoices of the visits its plan's steps were done in.
  static const String _planInvoices =
      '(SELECT $_s.invoice_id UNION SELECT i.id FROM ${Tables.invoices} i '
      'WHERE $_s.treatment_plan_id IS NOT NULL AND i.visit_id IN (SELECT t.visit_id FROM ${Tables.treatmentPlanItems} t '
      'WHERE t.plan_id = $_s.treatment_plan_id AND t.deleted_at IS NULL AND t.visit_id IS NOT NULL))';

  static const String _notVoided =
      'NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = p.invoice_id)';

  /// What is paid on the agreement: the net of the payments on its live invoices (its own invoice and those of the
  /// visits its plan's steps were done in; a voided invoice's payments became credit and are not counted) PLUS the
  /// deposits collected for it (QA2 F53: a plan with no invoice takes its instalments as deposits linked to the
  /// agreement) that the patient has not spent as credit (spent on one of those invoices it counts there, as the
  /// credit use; spent on another invoice it is gone from the plan). The same rule as the server's `_payment_schedule_paid`.
  static const String _paid =
      '((SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p '
      'WHERE p.invoice_id IN $_planInvoices AND $_notVoided) '
      '+ MAX(0, (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p '
      "WHERE (p.kind = 'deposit' AND p.schedule_id = $_s.id) "
      "OR (p.kind = 'refund' AND p.reverses_payment_id IN (SELECT q.id FROM ${Tables.payments} q "
      "WHERE q.schedule_id = $_s.id AND q.kind = 'deposit'))) "
      "- (SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.kind = 'credit_use' "
      'AND p.amount_minor > 0 AND p.contact_id = $_s.contact_id AND $_notVoided)))';

  /// The collections made for the agreement's instalments (receipt and day), shown on the paid rows.
  static const String _collections =
      "(SELECT json_group_array(json_object('seq', p.schedule_seq, 'receipt', p.receipt_no, "
      "'at', p.paid_at)) FROM ${Tables.payments} p WHERE p.schedule_id = $_s.id "
      "AND p.kind IN ('payment', 'deposit'))";

  static const String _select =
      'SELECT $_s.*, $_paid AS paid, $_collections AS collections, '
      "($_s.status = 'cancelled' OR EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v "
      'WHERE v.invoice_id = $_s.invoice_id)) AS stopped, '
      'c.${ContactsCols.fullName} AS contact_name, c.${ContactsCols.phoneE164} AS contact_phone, '
      '(SELECT number FROM ${Tables.invoices} WHERE id = $_s.invoice_id) AS invoice_number, '
      '(SELECT title FROM ${Tables.treatmentPlans} WHERE id = $_s.treatment_plan_id) AS plan_title '
      'FROM ${Tables.paymentSchedules} $_s '
      'LEFT JOIN ${Tables.contacts} c ON c.${CommonCols.id} = $_s.contact_id ';

  DateTime get _today => ClinicTime.at(clock.now(), ClinicTime.clinicZone).date;

  /// One person's live agreements (merged records roll up), newest first.
  Stream<List<InstalmentPlan>> watchForContact(String contactId) => db
      .watch(
        '$_select WHERE $_s.contact_id IN (${ContactRoot.ids}) '
        "AND $_s.status = 'active' ORDER BY $_s.created_at DESC",
        parameters: <Object?>[contactId],
      )
      .map(_plans);

  /// Every live agreement of the clinic (the due list, Money at a glance, the Desk).
  Stream<List<InstalmentPlan>> watchAll() =>
      db.watch("$_select WHERE $_s.status = 'active' ORDER BY $_s.created_at").map(_plans);

  /// One agreement worked out for [today], read through [all] (a transaction's reader, so a collection checks
  /// what is paid inside its own write).
  static Future<InstalmentPlan?> loadIn(
    Future<List<DbRow>> Function(String sql, List<Object?> args) all,
    String id,
    DateTime today,
  ) async {
    final List<DbRow> rows = await all('$_select WHERE $_s.id = ?', <Object?>[id]);
    return rows.isEmpty ? null : planOf(rows.first, today);
  }

  /// The live agreement on an invoice or on a treatment plan, if any.
  Future<InstalmentPlan?> find({String? invoiceId, String? planId}) async {
    final List<DbRow> rows = await db.getAll(
      "$_select WHERE $_s.status = 'active' AND ($_s.invoice_id = ? OR $_s.treatment_plan_id = ?) "
      'ORDER BY ($_s.invoice_id = ?) DESC LIMIT 1',
      <Object?>[invoiceId, planId, invoiceId],
    );
    final List<InstalmentPlan> out = _plans(rows);
    return out.isEmpty ? null : out.first;
  }

  /// The person's unpaid invoices that have no live plan, newest first: (id, number, total, owed).
  Future<List<(String, String, int, int)>> openInvoices(String contactId) async {
    final List<DbRow> rows = await db.getAll(
      'SELECT i.id, i.number, i.total_minor, i.total_minor - '
      '(SELECT COALESCE(SUM(p.amount_minor), 0) FROM ${Tables.payments} p WHERE p.invoice_id = i.id) AS owed '
      'FROM ${Tables.invoices} i WHERE i.contact_id IN (${ContactRoot.ids}) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id) '
      'AND NOT EXISTS (SELECT 1 FROM ${Tables.paymentSchedules} s WHERE s.invoice_id = i.id '
      "AND s.status = 'active') AND i.total_minor > 0 ORDER BY i.issued_at DESC",
      <Object?>[contactId],
    );
    return <(String, String, int, int)>[
      for (final DbRow r in rows)
        if (_int(r['owed']) > 0)
          (
            r['id']! as String,
            r['number'] as String? ?? '',
            _int(r['total_minor']),
            _int(r['owed']),
          ),
    ];
  }

  /// The live plans of the patient a receipt was written for (the receipt's "left" line).
  Future<List<InstalmentPlan>> forReceipt(String receiptNo) async {
    final DbRow? r = await db.getOptional(
      'SELECT contact_id FROM ${Tables.payments} WHERE receipt_no = ? LIMIT 1',
      <Object?>[receiptNo],
    );
    final String? contact = r?['contact_id'] as String?;
    if (contact == null) {
      return const <InstalmentPlan>[];
    }
    return _plans(
      await db.getAll(
        '$_select WHERE $_s.contact_id IN (${ContactRoot.ids}) '
        "AND $_s.status = 'active' ORDER BY $_s.created_at",
        <Object?>[contact],
      ),
    );
  }

  Future<String> clinicName() async {
    final DbRow? org = await db.getOptional('SELECT name FROM ${Tables.organizations} LIMIT 1');
    return (org?['name'] as String?) ?? '';
  }

  /// How the doctor earns on an agreement (specs/032 §E): the levels above the agreement, the
  /// agreement's own mode, and the doctor's name and share for the plain sentence. Read from what
  /// this PC holds (a PC without the doctor's pay plan shows "no share yet").
  Future<AgreementEarning> earning({String? id, String? invoiceId, String? planId}) async {
    String? text(DbRow? r, String k) => r?[k] as String?;
    final DbRow? sched = id == null
        ? null
        : await db.getOptional(
            'SELECT earning_mode, invoice_id, treatment_plan_id FROM ${Tables.paymentSchedules} '
            'WHERE id = ?',
            <Object?>[id],
          );
    final String? inv = invoiceId ?? text(sched, 'invoice_id');
    final String? plan = planId ?? text(sched, 'treatment_plan_id');
    final DbRow? p = plan == null
        ? null
        : await db.getOptional(
            'SELECT doctor_id, earning_mode FROM ${Tables.treatmentPlans} WHERE id = ?',
            <Object?>[plan],
          );
    String? doctor = text(p, 'doctor_id');
    if (doctor == null && inv != null) {
      final DbRow? l = await db.getOptional(
        'SELECT COALESCE(l.doctor_id, i.doctor_id) AS d FROM ${Tables.invoices} i '
        'LEFT JOIN ${Tables.invoiceLines} l ON l.invoice_id = i.id AND l.doctor_id IS NOT NULL '
        'WHERE i.id = ? ORDER BY l.sort LIMIT 1',
        <Object?>[inv],
      );
      doctor = text(l, 'd');
    }
    final DbRow? d = doctor == null
        ? null
        : await db.getOptional('SELECT name FROM ${Tables.doctors} WHERE id = ?', <Object?>[
            doctor,
          ]);
    final String day = InstalmentDates.iso(_today);
    final DbRow? pay = doctor == null
        ? null
        : await db.getOptional(
            'SELECT long_mode, share_kind, share_value FROM ${Tables.doctorPayPlans} '
            'WHERE doctor_id = ? AND deleted_at IS NULL AND valid_from <= ? '
            'ORDER BY valid_from DESC LIMIT 1',
            <Object?>[doctor, day],
          );
    final DbRow? org = await db.getOptional(
      'SELECT settings FROM ${Tables.organizations} WHERE id = ?',
      <Object?>[identity.orgId],
    );
    String? clinic;
    try {
      final Object? raw = org?['settings'];
      final Object? j = raw is String ? jsonDecode(raw) : raw;
      clinic = j is Map ? j['doctor_long_mode'] as String? : null;
    } on FormatException {
      clinic = null;
    }
    final bool stepFee =
        plan != null &&
        doctor != null &&
        (await db.getOptional(
              'SELECT 1 AS x FROM ${Tables.treatmentPlanItems} t WHERE t.plan_id = ? '
              'AND t.deleted_at IS NULL AND t.doctor_fee_minor IS NOT NULL '
              'AND COALESCE(t.doctor_id, ?) = ? LIMIT 1',
              <Object?>[plan, doctor, doctor],
            )) !=
            null;
    return AgreementEarning(
      agreement: EarningMode.of(text(sched, 'earning_mode')),
      plan: EarningMode.of(text(p, 'earning_mode')),
      doctor: EarningMode.of(text(pay, 'long_mode')),
      clinic: EarningMode.of(clinic),
      hasStepFee: stepFee,
      doctorName: text(d, 'name') ?? '',
      shareKind: text(pay, 'share_kind') ?? 'none',
      shareValue: (pay?['share_value'] as num?)?.toInt() ?? 0,
    );
  }

  /// The earning terms of a treatment plan (specs/032 §E): its mode, its fee per case, and per step
  /// the doctor who does it (null: the plan's) and his fixed fee (null: none).
  Future<PlanEarningTerms> planTerms(String planId) async {
    final DbRow? p = await db.getOptional(
      'SELECT earning_mode, doctor_fee_minor FROM ${Tables.treatmentPlans} WHERE id = ?',
      <Object?>[planId],
    );
    final List<DbRow> steps = await db.getAll(
      'SELECT t.id, COALESCE(c.name, t.label, \'\') AS name, t.site, t.doctor_id, t.doctor_fee_minor '
      'FROM ${Tables.treatmentPlanItems} t LEFT JOIN ${Tables.catalogItems} c ON c.id = t.item_id '
      'WHERE t.plan_id = ? AND t.deleted_at IS NULL ORDER BY t.stage, t.sort',
      <Object?>[planId],
    );
    final List<DbRow> doctors = await db.getAll(
      'SELECT id, name FROM ${Tables.doctors} WHERE deleted_at IS NULL ORDER BY name',
    );
    int? n(Object? v) => (v as num?)?.toInt();
    return PlanEarningTerms(
      mode: EarningMode.of(p?['earning_mode'] as String?),
      caseFeeMinor: n(p?['doctor_fee_minor']),
      steps: <PlanStepTerms>[
        for (final DbRow r in steps)
          PlanStepTerms(
            id: r['id']! as String,
            name: <String>[
              (r['name'] as String?) ?? '',
              if ((r['site'] as String?)?.isNotEmpty ?? false) r['site']! as String,
            ].join(' · '),
            doctorId: r['doctor_id'] as String?,
            feeMinor: n(r['doctor_fee_minor']),
          ),
      ],
      doctors: <String, String>{
        for (final DbRow d in doctors) d['id']! as String: (d['name'] as String?) ?? '',
      },
    );
  }

  /// Saves what [planTerms] gives (only the changed rows are written; the server lets only the
  /// owner / doctors.manage set them).
  Future<void> savePlanTerms(String planId, PlanEarningTerms before, PlanEarningTerms after) =>
      db.writeTransaction((DbTransaction tx) async {
        if (before.mode != after.mode || before.caseFeeMinor != after.caseFeeMinor) {
          await tx.update(Tables.treatmentPlans, planId, <String, Object?>{
            'earning_mode': after.mode?.wire,
            'doctor_fee_minor': after.caseFeeMinor,
          });
        }
        for (final PlanStepTerms s in after.steps) {
          final PlanStepTerms? old = before.steps
              .where((PlanStepTerms x) => x.id == s.id)
              .firstOrNull;
          if (old == null || old.doctorId != s.doctorId || old.feeMinor != s.feeMinor) {
            await tx.update(Tables.treatmentPlanItems, s.id, <String, Object?>{
              'doctor_id': s.doctorId,
              'doctor_fee_minor': s.feeMinor,
            });
          }
        }
      });

  /// Saves an agreement: a new row, or the edited rows of [id]. The rows must add up to [totalMinor]
  /// (checked here and by the server).
  Future<String> save({
    required String contactId,
    required int totalMinor,
    required List<Instalment> rows,
    String? id,
    String? invoiceId,
    String? planId,
    String? note,
    EarningMode? Function()? earningMode,
  }) {
    if (InstalmentSplit.check(rows, totalMinor) != null || (invoiceId == null && planId == null)) {
      throw ArgumentError('instalments do not add up');
    }
    final String json = jsonEncode(<Map<String, Object?>>[
      for (final Instalment r in rows) r.toJson(),
    ]);
    return db.writeTransaction((DbTransaction tx) async {
      final Map<String, Object?> data = <String, Object?>{
        PaymentSchedulesCols.contactId: contactId,
        PaymentSchedulesCols.invoiceId: invoiceId,
        PaymentSchedulesCols.treatmentPlanId: planId,
        PaymentSchedulesCols.totalMinor: totalMinor,
        PaymentSchedulesCols.instalments: json,
        PaymentSchedulesCols.status: 'active',
        PaymentSchedulesCols.note: note == null || note.trim().isEmpty ? null : note.trim(),
        // Only the owner / doctors.manage sends it (the server refuses anyone else).
        if (earningMode != null) PaymentSchedulesCols.earningMode: earningMode()?.wire,
      };
      if (id != null) {
        await tx.update(Tables.paymentSchedules, id, data);
        return id;
      }
      final DbRow? org = await tx.getOptional(
        'SELECT currency FROM ${Tables.organizations} LIMIT 1',
      );
      return tx.insert(Tables.paymentSchedules, <String, Object?>{
        ...data,
        PaymentSchedulesCols.branchId: identity.branchId,
        PaymentSchedulesCols.currency: (org?['currency'] as String?) ?? 'EGP',
      });
    });
  }

  Future<void> cancel(String id) => db.writeTransaction(
    (DbTransaction tx) => tx.update(Tables.paymentSchedules, id, <String, Object?>{
      PaymentSchedulesCols.status: 'cancelled',
    }),
  );

  List<InstalmentPlan> _plans(List<DbRow> rows) {
    final DateTime today = _today;
    return <InstalmentPlan>[for (final DbRow r in rows) planOf(r, today)];
  }

  static int _int(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);

  /// One row of [_select] worked out for [today].
  static InstalmentPlan planOf(DbRow r, DateTime today) {
    final List<Instalment> rows = <Instalment>[];
    try {
      final Object? raw = jsonDecode(r[PaymentSchedulesCols.instalments] as String? ?? '[]');
      if (raw is List) {
        for (final Object? e in raw) {
          final Instalment? i = Instalment.fromJson(e);
          if (i != null) {
            rows.add(i);
          }
        }
      }
    } on FormatException {
      // an unreadable row shows no instalments
    }
    final int paid = _int(r['paid']);
    final bool stopped = _int(r['stopped']) == 1;
    final Map<int, (String, DateTime)> collected = _collected(r['collections']);
    return InstalmentPlan(
      id: r[CommonCols.id]! as String,
      contactId: r[PaymentSchedulesCols.contactId] as String? ?? '',
      contactName: r['contact_name'] as String?,
      contactPhone: r['contact_phone'] as String?,
      invoiceId: r[PaymentSchedulesCols.invoiceId] as String?,
      invoiceNumber: r['invoice_number'] as String?,
      treatmentPlanId: r[PaymentSchedulesCols.treatmentPlanId] as String?,
      planTitle: r['plan_title'] as String?,
      branchId: r[PaymentSchedulesCols.branchId] as String?,
      note: r[PaymentSchedulesCols.note] as String?,
      totalMinor: _int(r[PaymentSchedulesCols.totalMinor]),
      paidMinor: paid,
      stopped: stopped,
      lines: <InstalmentLine>[
        for (final InstalmentLine l in InstalmentRules.allocate(
          rows: rows,
          paidMinor: paid,
          today: today,
          stopped: stopped,
        ))
          if (l.state == InstalmentState.paid && collected[l.instalment.seq] != null)
            InstalmentLine(
              instalment: l.instalment,
              paidMinor: l.paidMinor,
              state: l.state,
              receiptNo: collected[l.instalment.seq]!.$1,
              collectedOn: collected[l.instalment.seq]!.$2,
            )
          else
            l,
      ],
    );
  }

  /// The latest collection made for each instalment: seq -> (receipt, day).
  static Map<int, (String, DateTime)> _collected(Object? raw) {
    final Map<int, (String, DateTime)> out = <int, (String, DateTime)>{};
    final Map<int, String> at = <int, String>{};
    try {
      final Object? j = raw is String ? jsonDecode(raw) : raw;
      if (j is List) {
        for (final Object? e in j) {
          if (e is! Map) {
            continue;
          }
          final Object? seq = e['seq'];
          final String when = '${e['at'] ?? ''}';
          final DateTime? day = DateTime.tryParse(when);
          if (seq is! num || day == null) {
            continue;
          }
          final int k = seq.toInt();
          if (at[k] == null || when.compareTo(at[k]!) > 0) {
            at[k] = when;
            out[k] = ('${e['receipt'] ?? ''}', ClinicTime.at(day, ClinicTime.clinicZone).date);
          }
        }
      }
    } on FormatException {
      // no receipts on the rows
    }
    return out;
  }
}
