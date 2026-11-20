import 'dart:convert';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/documents/logo_cache.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/doctor_pay/data/doctor_pay_rows.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_lookup.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';

/// [DoctorPayLookup] over the local database (specs/015 US3, US4).
class DoctorPayLookupImpl with RepoExecutor implements DoctorPayLookup {
  const DoctorPayLookupImpl({required this.db, this.logo});

  final AppDatabase db;

  /// The clinic logo on this PC; null prints without it.
  final LogoCache? logo;

  @override
  Stream<Either<Failure, Map<String, PayPlan>>> watchCurrentPlans(String day) => executeStream(
    () => db
        .watch(
          'SELECT * FROM ${Tables.doctorPayPlans} WHERE deleted_at IS NULL AND valid_from <= ? '
          'ORDER BY doctor_id, valid_from DESC',
          parameters: <Object?>[day],
        )
        .map((List<DbRow> rows) {
          final Map<String, PayPlan> out = <String, PayPlan>{};
          for (final DbRow r in rows) {
            final PayPlan p = DoctorPayRows.plan(r);
            out.putIfAbsent(p.doctorId, () => p);
          }
          return out;
        }),
  );

  @override
  Future<Either<Failure, Map<String, LineLabel>>> lineLabels(List<String> lineIds) =>
      execute(() async {
        final Map<String, LineLabel> out = <String, LineLabel>{};
        // SQLite takes up to 999 parameters; a statement period stays far below in chunks.
        for (int i = 0; i < lineIds.length; i += 500) {
          final List<String> part = lineIds.sublist(i, (i + 500).clamp(0, lineIds.length));
          final String marks = List<String>.filled(part.length, '?').join(',');
          final List<DbRow> rows = await db.getAll(
            'SELECT l.id, COALESCE(NULLIF(l.description, \'\'), ci.name, \'\') AS service, '
            'COALESCE(c.full_name, \'\') AS patient '
            'FROM ${Tables.invoiceLines} l JOIN ${Tables.invoices} i ON i.id = l.invoice_id '
            'LEFT JOIN ${Tables.contacts} c ON c.id = i.contact_id '
            'LEFT JOIN ${Tables.catalogItems} ci ON ci.id = l.item_id WHERE l.id IN ($marks)',
            part,
          );
          for (final DbRow r in rows) {
            out[r['id']! as String] = LineLabel(
              patient: DoctorPayRows.text(r['patient']),
              service: DoctorPayRows.text(r['service']),
            );
          }
        }
        return out;
      });

  @override
  Future<Either<Failure, String?>> shiftPeriod(ShiftPeriodQuery q) => execute(() async {
    final List<DbRow> rows = await db.getAll(
      'SELECT id, starts, ends FROM ${Tables.doctorPeriods} WHERE doctor_id = ? AND branch_id = ? '
      'AND weekday = ? AND deleted_at IS NULL ORDER BY starts',
      <Object?>[q.doctorId, q.branchId, PayDay.parse(q.day).weekday],
    );
    String? started;
    for (final DbRow r in rows) {
      final int from = _minute(r['starts']);
      final int to = _minute(r['ends']);
      if (from <= q.minute && q.minute < to) {
        return r['id']! as String;
      }
      if (from <= q.minute) {
        started = r['id']! as String;
      }
    }
    // Before the first period starts: the doctor came early for it.
    return started ?? (rows.isEmpty ? null : rows.first['id']! as String);
  });

  static int _minute(Object? hhmm) {
    final List<String> p = DoctorPayRows.text(hhmm).split(':');
    if (p.length < 2) {
      return 0;
    }
    return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
  }

  @override
  Future<Either<Failure, PayDocHeader>> header(String branchId) => execute(() async {
    final DbRow? org = await db.getOptional(
      'SELECT name, currency, settings FROM ${Tables.organizations} LIMIT 1',
    );
    final DbRow? branch = await db.getOptional(
      'SELECT name FROM ${Tables.branches} WHERE id = ?',
      <Object?>[branchId],
    );
    bool a4 = false;
    try {
      final Object? s = jsonDecode((org?['settings'] as String?) ?? '{}');
      final Object? money = s is Map<String, dynamic> ? s['money'] : null;
      a4 = money is Map<String, dynamic> && money['paper'] == 'A4';
    } on Object {
      a4 = false;
    }
    List<int>? bytes;
    try {
      bytes = await logo?.bytes();
    } on Object {
      bytes = null;
    }
    return PayDocHeader(
      clinicName: DoctorPayRows.text(org?['name']),
      branchName: DoctorPayRows.text(branch?['name']),
      currency: (org?['currency'] as String?) ?? 'EGP',
      paperA4: a4,
      logo: bytes,
    );
  });
}
