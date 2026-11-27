import 'dart:convert';

import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/staff_tasks_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/money_task.dart';
import 'package:synapse/features/patients/data/datasources/contact_roots_sql.dart';

/// The money steps waiting for a manager (`money_tasks`) on this PC. Written through `merge_row`.
class LocalMoneyTasksDatasource {
  const LocalMoneyTasksDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  static const String _select =
      'SELECT t.*, c.full_name AS patient_name FROM ${Tables.moneyTasks} t '
      'LEFT JOIN ${Tables.contacts} c ON c.id = t.contact_id '
      "WHERE t.deleted_at IS NULL AND t.status = 'waiting'";

  /// The requests the waiting steps asked for, whoever decided them.
  static const String _approvals =
      'SELECT a.id, a.kind, a.entity_id, a.requested_by, a.status, a.created_at '
      'FROM ${Tables.approvals} a WHERE a.deleted_at IS NULL AND a.entity_id IN ('
      "SELECT json_extract(j.value, '\$.entity_id') FROM ${Tables.moneyTasks} t, "
      "json_each(t.plan, '\$.asks') j WHERE t.deleted_at IS NULL AND t.status = 'waiting')";

  Stream<List<MoneyTask>> watchBranch(String branchId) =>
      _watch('$_select AND t.branch_id = ? ORDER BY t.created_at', <Object?>[branchId]);

  Stream<List<MoneyTask>> watchPatient(String contactId) => _watch(
    '$_select AND t.contact_id IN (${ContactRoot.ids}) ORDER BY t.created_at',
    <Object?>[contactId],
  );

  Stream<List<MoneyTask>> _watch(String sql, List<Object?> params) => combineLatest2(
    db.watch(sql, parameters: params),
    db.watch(_approvals),
    (List<DbRow> rows, List<DbRow> approvals) => <MoneyTask>[
      for (final DbRow r in rows) ?_task(r, approvals),
    ],
  );

  Future<MoneyTask?> get(String id) async {
    final DbRow? r = await db.getOptional(
      'SELECT t.*, c.full_name AS patient_name FROM ${Tables.moneyTasks} t '
      'LEFT JOIN ${Tables.contacts} c ON c.id = t.contact_id WHERE t.id = ?',
      <Object?>[id],
    );
    if (r == null) {
      return null;
    }
    return _task(r, await db.getAll(_approvals));
  }

  /// Keeps the step (a new one, or the same patient's step with a new choice while it waits).
  Future<void> save(MoneyTask t) => db.writeTransaction((DbTransaction tx) async {
    final DbRow? old = await tx.getOptional(
      'SELECT status FROM ${Tables.moneyTasks} WHERE id = ?',
      <Object?>[t.id],
    );
    final DbRow row = <String, Object?>{
      MoneyTasksCols.branchId: t.branchId,
      MoneyTasksCols.appointmentId: t.appointmentId,
      MoneyTasksCols.contactId: t.contactId,
      MoneyTasksCols.choice: t.choice.value,
      MoneyTasksCols.differenceMinor: t.differenceMinor,
      MoneyTasksCols.plan: jsonEncode(t.planJson()),
      MoneyTasksCols.reasonText: t.reasonText.isEmpty ? null : t.reasonText,
    };
    if (old == null) {
      await tx.insert(Tables.moneyTasks, <String, Object?>{
        CommonCols.id: t.id,
        ...row,
        MoneyTasksCols.requestedBy: identity.memberId,
        MoneyTasksCols.status: MoneyTaskStatus.waiting.value,
      });
    } else if (old[MoneyTasksCols.status] == MoneyTaskStatus.waiting.value) {
      await tx.update(Tables.moneyTasks, t.id, row);
    }
  });

  /// Done (by this member, now) or dropped. A done step is never changed again.
  Future<void> mark(String id, MoneyTaskStatus status) =>
      db.writeTransaction((DbTransaction tx) async {
        final DbRow? old = await tx.getOptional(
          'SELECT status FROM ${Tables.moneyTasks} WHERE id = ?',
          <Object?>[id],
        );
        if (old == null || old[MoneyTasksCols.status] == MoneyTaskStatus.done.value) {
          return;
        }
        await tx.update(Tables.moneyTasks, id, <String, Object?>{
          MoneyTasksCols.status: status.value,
          if (status == MoneyTaskStatus.done) ...<String, Object?>{
            MoneyTasksCols.doneBy: identity.memberId,
            MoneyTasksCols.doneAt: clock.now().toUtc().toIso8601String(),
          },
        });
      });

  /// Which of [ids] are already written here: payments or bill voids (a step run before).
  Future<Set<String>> existing(List<String> ids) async {
    if (ids.isEmpty) {
      return <String>{};
    }
    final String marks = List<String>.filled(ids.length, '?').join(', ');
    final List<DbRow> rows = await db.getAll(
      'SELECT id FROM ${Tables.payments} WHERE id IN ($marks) '
      'UNION SELECT id FROM ${Tables.invoiceVoids} WHERE id IN ($marks)',
      <Object?>[...ids, ...ids],
    );
    return <String>{for (final DbRow r in rows) r['id']! as String};
  }

  /// The payments of [ids] that exist here, each with what was given back from it (the amount is
  /// always positive, a refund row's too).
  Future<List<PaidPayment>> payments(List<String> ids) async {
    if (ids.isEmpty) {
      return const <PaidPayment>[];
    }
    final String marks = List<String>.filled(ids.length, '?').join(', ');
    final List<DbRow> rows = await db.getAll(
      'SELECT p.id, p.invoice_id, ABS(p.amount_minor) AS amount, p.payment_method_id, '
      '(SELECT COALESCE(-SUM(r.amount_minor), 0) FROM ${Tables.payments} r '
      'WHERE r.reverses_payment_id = p.id) AS refunded '
      'FROM ${Tables.payments} p WHERE p.id IN ($marks)',
      ids,
    );
    return <PaidPayment>[
      for (final DbRow r in rows)
        PaidPayment(
          id: r['id']! as String,
          invoiceId: (r['invoice_id'] as String?) ?? '',
          amountMinor: (r['amount'] as num?)?.toInt() ?? 0,
          refundedMinor: (r['refunded'] as num?)?.toInt() ?? 0,
          methodId: r['payment_method_id'] as String?,
        ),
    ];
  }

  static MoneyTask? _task(DbRow r, List<DbRow> approvals) {
    final MoneyChoice? choice = MoneyChoiceValue.of(r[MoneyTasksCols.choice] as String?);
    if (choice == null) {
      return null;
    }
    Map<String, dynamic> plan = const <String, dynamic>{};
    final Object? raw = r[MoneyTasksCols.plan];
    if (raw is String && raw.isNotEmpty) {
      try {
        final Object? d = jsonDecode(raw);
        if (d is Map<String, dynamic>) {
          plan = d;
        }
      } on FormatException {
        // an unreadable plan finishes nothing
      }
    }
    final String appointmentId = r[MoneyTasksCols.appointmentId]! as String;
    final String? contactId = r[MoneyTasksCols.contactId] as String?;
    final String requester = (r[MoneyTasksCols.requestedBy] as String?) ?? '';
    final ({PaidVisit paid, List<MoneyAsk> asks}) p = MoneyTask.readPlan(
      plan,
      appointmentId: appointmentId,
      contactId: contactId,
    );
    final Map<String, String> approved = <String, String>{};
    bool waiting = false;
    bool refused = false;
    for (final MoneyAsk a in p.asks) {
      final List<DbRow> mine =
          approvals
              .where(
                (DbRow x) =>
                    x['entity_id'] == a.entityId &&
                    x['kind'] == a.kind.value &&
                    x['requested_by'] == requester,
              )
              .toList()
            ..sort(
              (DbRow x, DbRow y) => ((y['created_at'] as String?) ?? '').compareTo(
                (x['created_at'] as String?) ?? '',
              ),
            );
      final DbRow? ok = mine
          .where((DbRow x) => x['status'] == ApprovalStatus.approved.value)
          .firstOrNull;
      if (ok != null) {
        approved[a.entityId] = ok['id']! as String;
      } else if (mine.isEmpty ||
          mine.any((DbRow x) => x['status'] == ApprovalStatus.pending.value)) {
        waiting = true;
      } else {
        refused = true;
      }
    }
    return MoneyTask(
      id: r[CommonCols.id]! as String,
      branchId: r[MoneyTasksCols.branchId]! as String,
      appointmentId: appointmentId,
      contactId: contactId,
      patientName: r['patient_name'] as String?,
      choice: choice,
      differenceMinor: (r[MoneyTasksCols.differenceMinor] as num?)?.toInt() ?? 0,
      paid: p.paid,
      asks: p.asks,
      reasonText: (r[MoneyTasksCols.reasonText] as String?) ?? '',
      requestedBy: requester,
      status: MoneyTaskStatus.of(r[MoneyTasksCols.status] as String?),
      approvals: approved,
      answer: refused
          ? MoneyAnswer.refused
          : waiting
          ? MoneyAnswer.waiting
          : MoneyAnswer.approved,
      createdAt: DateTime.tryParse((r[CommonCols.createdAt] as String?) ?? ''),
    );
  }
}
