import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/patients/data/datasources/main_merge_datasource.dart';
import 'package:synapse/features/patients/data/models/patient_model.dart';
import 'package:synapse/features/patients/domain/entities/merge_preview.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/rules/merge_rule.dart';

typedef _Get = Future<DbRow?> Function(String sql, [List<Object?> parameters]);

/// Merge on the local database. The write is one transaction; the server does the heavy
/// lifting (moving visits, money and appointments) when it uploads.
class LocalMergeDatasource implements MainMergeDatasource {
  const LocalMergeDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  String get _now => clock.now().toUtc().toIso8601String();

  static const String _contact =
      'SELECT * FROM ${Tables.contacts} WHERE ${CommonCols.id} = ? '
      'AND ${CommonCols.deletedAt} IS NULL';

  /// Any ticket of the patient that is still open. Not just the latest: an older ticket left
  /// waiting still blocks, the same as on the server (P0012).
  static final String _openTicket =
      'SELECT status FROM ${Tables.queueTickets} WHERE contact_id = ? '
      'AND ${CommonCols.deletedAt} IS NULL '
      "AND status IN (${MergeRule.openTicket.map((String s) => "'$s'").join(', ')}) LIMIT 1";

  /// Money tables (`invoices`, `payments`) are insert-only and have no `deleted_at` column locally
  /// (F70): they are counted whole; the others skip the soft-deleted rows.
  static String _count(String table, {required bool soft}) =>
      'SELECT COUNT(*) AS n FROM $table WHERE contact_id = ?'
      '${soft ? ' AND ${CommonCols.deletedAt} IS NULL' : ''}';

  static const ValidationFailure _blocked = ValidationFailure(
    field: 'merge',
    messageKey: PatientsStrings.mergeTicketOpen,
  );

  Future<PatientModel> _patient(_Get get, String id) async {
    final DbRow? row = await get(_contact, <Object?>[id]);
    if (row == null) {
      throw const NotFoundFailure();
    }
    return PatientModel.fromRow(row);
  }

  Future<int> _n(_Get get, String table, String id, {bool soft = true}) async {
    final DbRow? row = await get(_count(table, soft: soft), <Object?>[id]);
    return (row?['n'] as num?)?.toInt() ?? 0;
  }

  Future<MergeCounts> _counts(_Get get, String id) async => MergeCounts(
    visits: await _n(get, Tables.visits, id),
    invoices: await _n(get, Tables.invoices, id, soft: false),
    payments: await _n(get, Tables.payments, id, soft: false),
    appointments: await _n(get, Tables.appointments, id),
  );

  Future<MergePreview> _preview(_Get get, String a, String b) async {
    final PatientEntity pa = await _patient(get, a);
    final PatientEntity pb = await _patient(get, b);
    final Map<String, String> tickets = <String, String>{};
    for (final PatientEntity p in <PatientEntity>[pa, pb]) {
      final DbRow? t = await get(_openTicket, <Object?>[p.id]);
      final String? status = t?['status'] as String?;
      if (status != null) {
        tickets[p.id] = status;
      }
    }
    final String keep = MergeRule.survivor(pa, pb);
    final PatientEntity survivor = keep == pa.id ? pa : pb;
    final PatientEntity merged = keep == pa.id ? pb : pa;
    return MergePreview(
      survivor: survivor,
      merged: merged,
      fields: MergeRule.fields(survivor, merged),
      blockers: MergeRule.blockers(pa, pb, tickets),
      survivorCounts: await _counts(get, survivor.id),
      mergedCounts: await _counts(get, merged.id),
    );
  }

  @override
  Future<MergePreview> preview({required String a, required String b}) =>
      _preview(db.getOptional, a, b);

  @override
  Future<void> merge({required MergeRequest request}) {
    return db.writeTransaction((DbTransaction tx) async {
      final MergePreview p = await _preview(tx.getOptional, request.a, request.b);
      if (!p.canMerge) {
        throw _blocked;
      }
      final Map<String, Object?> values = MergeRule.apply(p.survivor, p.merged, request.choices);
      await tx.insert(Tables.contactMerges, <String, Object?>{
        CommonCols.id: request.id,
        ContactMergesCols.survivorId: p.survivor.id,
        ContactMergesCols.mergedId: p.merged.id,
        ContactMergesCols.choices: jsonEncode(<String, String>{
          for (final MapEntry<String, MergeSide> e in request.choices.entries) e.key: e.value.name,
        }),
        ContactMergesCols.reason: request.reason,
        ContactMergesCols.mergedAt: _now,
      });
      await tx.update(Tables.contacts, p.survivor.id, values);
      await tx.update(Tables.contacts, p.merged.id, <String, Object?>{
        ContactsCols.mergedIntoId: p.survivor.id,
        ContactsCols.lifecycle: 'merged',
      });
    });
  }
}
