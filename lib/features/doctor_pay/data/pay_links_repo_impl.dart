import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/doctor_pay/data/doctor_pay_rows.dart';
import 'package:synapse/features/doctor_pay/data/earnings_hook.dart';
import 'package:synapse/features/doctor_pay/data/local_doctor_pay_datasource.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';

/// The lab-bill line picker, "Apply to work since …" and the doctors still without a plan
/// (specs/015 T023, T028, T029), over the local database.
class LocalPayLinksDatasource {
  const LocalPayLinksDatasource({required this.db, required this.identity});

  final AppDatabase db;
  final CurrentIdentity identity;

  EarningsHook get _hook => EarningsHook(orgId: identity.orgId);

  Stream<List<LinkableLine>> watchLinkableLines(String sinceDay) => db
      .watch(
        'SELECT l.id, l.description, l.total_minor, i.issued_at, c.full_name, d.name AS doctor '
        'FROM ${Tables.invoiceLines} l JOIN ${Tables.invoices} i ON i.id = l.invoice_id '
        'LEFT JOIN ${Tables.contacts} c ON c.id = i.contact_id '
        'LEFT JOIN ${Tables.doctors} d ON d.id = l.doctor_id '
        'WHERE l.doctor_id IS NOT NULL AND i.issued_at >= ? '
        'AND NOT EXISTS (SELECT 1 FROM ${Tables.invoiceVoids} v WHERE v.invoice_id = i.id) '
        'ORDER BY i.issued_at DESC LIMIT 300',
        parameters: <Object?>[sinceDay],
      )
      .map(
        (List<DbRow> rows) => <LinkableLine>[
          for (final DbRow r in rows)
            LinkableLine(
              lineId: r['id']! as String,
              patientName: DoctorPayRows.text(r['full_name']),
              serviceName: DoctorPayRows.text(r['description']),
              doctorName: DoctorPayRows.text(r['doctor']),
              issuedOn: EarningsHook.clinicDay(r['issued_at'] as String?),
              totalMinor: DoctorPayRows.intOf(r['total_minor']),
            ),
        ],
      );

  /// Payments since [p.fromDay] on the doctor's lines, and the rows each would give and lacks.
  Future<BackfillPreview> previewBackfill(BackfillParams p, [PayRead? read]) async {
    final PayRead r = read ?? db.getAll;
    final List<DbRow> pays = await r(
      'SELECT DISTINCT p.id, p.paid_at FROM ${Tables.payments} p '
      'JOIN ${Tables.invoiceLines} l ON l.invoice_id = p.invoice_id '
      "WHERE (l.doctor_id = ? OR l.assistant_id = ?) AND p.kind IN ('payment', 'credit_use', 'refund') "
      'AND p.paid_at >= ? ORDER BY p.paid_at',
      <Object?>[p.doctorId, p.doctorId, EarningsHook.dayStartUtc(p.fromDay)],
    );
    final List<Earning> rows = <Earning>[];
    int payments = 0;
    for (final DbRow x in pays) {
      if (EarningsHook.clinicDay(x['paid_at'] as String?).compareTo(p.fromDay) < 0) {
        continue;
      }
      final Set<String> have = <String>{
        for (final DbRow e in await r(
          'SELECT id FROM ${Tables.doctorEarnings} WHERE source_id = ? AND doctor_id = ?',
          <Object?>[x['id'], p.doctorId],
        ))
          e['id']! as String,
      };
      final List<Earning> mine = <Earning>[
        for (final Earning e in await _hook.rowsForPayment(r, x['id']! as String, backfill: true))
          if (e.doctorId == p.doctorId && !have.contains(e.id)) e,
      ];
      if (mine.isNotEmpty) {
        payments++;
        rows.addAll(mine);
      }
    }
    return BackfillPreview(fromDay: p.fromDay, payments: payments, rows: rows);
  }

  Future<int> applyBackfill(BackfillParams p) => db.writeTransaction((DbTransaction tx) async {
    final BackfillPreview plan = await previewBackfill(p, tx.getAll);
    return LocalDoctorPayDatasource.insertEarnings(tx, plan.rows);
  });

  Stream<List<UnpaidDoctor>> watchDoctorsWithoutPlan() => db
      .watch(
        'SELECT d.id, d.name FROM ${Tables.doctors} d WHERE d.deleted_at IS NULL AND d.is_active = 1 '
        'AND NOT EXISTS (SELECT 1 FROM ${Tables.doctorPayPlans} p WHERE p.doctor_id = d.id '
        'AND p.deleted_at IS NULL) ORDER BY d.name',
      )
      .map(
        (List<DbRow> rows) => <UnpaidDoctor>[
          for (final DbRow r in rows) (id: r['id']! as String, name: DoctorPayRows.text(r['name'])),
        ],
      );
}

class PayLinksRepoImpl with RepoExecutor implements PayLinksRepo {
  const PayLinksRepoImpl({required this.local});

  final LocalPayLinksDatasource local;

  @override
  Stream<Either<Failure, List<LinkableLine>>> watchLinkableLines(String sinceDay) =>
      executeStream(() => local.watchLinkableLines(sinceDay));

  @override
  Future<Either<Failure, BackfillPreview>> previewBackfill(BackfillParams params) =>
      execute(() => local.previewBackfill(params));

  @override
  Future<Either<Failure, int>> applyBackfill(BackfillParams params) =>
      execute(() => local.applyBackfill(params));

  @override
  Stream<Either<Failure, List<UnpaidDoctor>>> watchDoctorsWithoutPlan() =>
      executeStream(local.watchDoctorsWithoutPlan);
}
