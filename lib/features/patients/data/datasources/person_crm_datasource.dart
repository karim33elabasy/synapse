import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/data/models/patient_model.dart';
import 'package:synapse/features/patients/domain/entities/lead_fold.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/domain/entities/phone_person.dart';

/// The person model's own calls (specs/031): the stage set by hand and the owner of a number go online (the
/// server audits them); who is on a number, possible duplicates, a relation and the preferred number are on this
/// PC (the two columns upload through `merge_contact`).
class PersonCrmDatasource {
  const PersonCrmDatasource({required this.db, required this.pool, required this.identity});

  static const Duration timeout = Duration(seconds: 15);

  final AppDatabase db;
  final MemberSessionPool pool;
  final CurrentIdentity identity;

  static const String _c = 'c';
  static const String _cols =
      '$_c.${CommonCols.id}, $_c.${ContactsCols.code}, $_c.${ContactsCols.fullName}, '
      '$_c.${ContactsCols.phoneE164}, $_c.${ContactsCols.phone2}, $_c.${ContactsCols.birthDate}, '
      '$_c.${ContactsCols.alertKinds}, $_c.${ContactsCols.temperature}, $_c.${ContactsCols.lifecycle}, '
      '$_c.${ContactsCols.stage}, $_c.${ContactsCols.phoneRelation}, $_c.${CommonCols.updatedAt}, '
      '$_c.${CommonCols.createdAt}';
  static const String _alive =
      "$_c.${CommonCols.deletedAt} IS NULL AND $_c.${ContactsCols.mergedIntoId} IS NULL "
      "AND COALESCE($_c.${ContactsCols.lifecycle}, '') NOT IN ('merged', 'archived')";

  SupabaseClient _client() {
    final SupabaseClient? c = pool.clientFor(identity.memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
  }

  //══════════════════════════════════════════════
  // ONLINE
  //══════════════════════════════════════════════

  /// `person_set_stage`: [stage] `lost` (with [reason]), `contacted`, or null (back to automatic).
  Future<void> setStage({
    required String contactId,
    required String? stage,
    String? reason,
    String? note,
  }) async {
    await _client()
        .rpc(
          'person_set_stage',
          params: <String, Object?>{
            'p_contact': contactId,
            'p_stage': stage,
            'p_reason': reason,
            'p_note': note == null || note.trim().isEmpty ? null : note.trim(),
          },
        )
        .timeout(timeout);
  }

  /// `phone_set_owner`: [contactId] becomes the primary owner of [phone]. [mode] `family` (everyone keeps it;
  /// the old owner is now [oldRelation] of the new one) or `changed_hands` (the others lose it).
  Future<void> setPhoneOwner({
    required String contactId,
    required String phone,
    required String mode,
    PhoneRelation? oldRelation,
  }) async {
    await _client()
        .rpc(
          'phone_set_owner',
          params: <String, Object?>{
            'p_contact': contactId,
            'p_phone': phone,
            'p_mode': mode,
            'p_old_relation': oldRelation?.value,
          },
        )
        .timeout(timeout);
  }

  /// `lead_folds_of`: the conversations folded into [patientId] that can still be undone.
  Future<List<LeadFold>> leadFolds(String patientId) async {
    final Object? rows = await _client()
        .rpc('lead_folds_of', params: <String, Object?>{'p_patient': patientId})
        .timeout(timeout);
    return (rows as List<Object?>? ?? const <Object?>[])
        .cast<Map<String, Object?>>()
        .map(
          (Map<String, Object?> r) => LeadFold(
            mergeId: r['merge_id']! as String,
            leadId: r['lead_id']! as String,
            leadName: (r['lead_name'] as String?) ?? '',
            automatic: r['mode'] == 'auto_wa',
            mergedAt: DateTime.tryParse((r['merged_at'] as String?) ?? ''),
          ),
        )
        .toList(growable: false);
  }

  /// `unlink_lead`: undoes a fold made in error (audited on the server).
  Future<void> unlinkLead({required String mergeId, required String reason}) async {
    await _client()
        .rpc('unlink_lead', params: <String, Object?>{'p_merge_id': mergeId, 'p_reason': reason})
        .timeout(timeout);
  }

  //══════════════════════════════════════════════
  // ON THIS PC
  //══════════════════════════════════════════════

  /// Everyone on [phoneE164], the primary owner first. Before the owner row has synced, the oldest person who
  /// holds the number themselves is shown as its owner.
  Stream<List<PhonePerson>> watchPhonePeople(String phoneE164) {
    if (phoneE164.isEmpty) {
      return Stream<List<PhonePerson>>.value(const <PhonePerson>[]);
    }
    return db
        .watch(
          'SELECT $_cols, o.${PhoneOwnersCols.contactId} AS owner_id FROM ${Tables.contacts} $_c '
          'LEFT JOIN ${Tables.phoneOwners} o ON o.${PhoneOwnersCols.phoneE164} = ? '
          'AND o.${CommonCols.deletedAt} IS NULL '
          'WHERE $_alive AND ($_c.${ContactsCols.phoneE164} = ? OR $_c.${ContactsCols.phone2} = ?) '
          'ORDER BY $_c.${CommonCols.createdAt}',
          parameters: <Object?>[phoneE164, phoneE164, phoneE164],
        )
        .map((List<DbRow> rows) => peopleOn(phoneE164, rows));
  }

  /// Orders the rows of one number: the owner, then people reached through it, then second numbers.
  static List<PhonePerson> peopleOn(String phoneE164, List<DbRow> rows) {
    String? owner = rows.isEmpty ? null : rows.first['owner_id'] as String?;
    if (owner == null || !rows.any((DbRow r) => r[CommonCols.id] == owner)) {
      owner = null;
      for (final DbRow r in rows) {
        final bool holds =
            r[ContactsCols.phone2] == phoneE164 ||
            (r[ContactsCols.phoneE164] == phoneE164 && r[ContactsCols.phoneRelation] == null);
        if (holds) {
          owner = r[CommonCols.id] as String?;
          break;
        }
      }
    }
    final List<PhonePerson> out = <PhonePerson>[
      for (final DbRow r in rows)
        PhonePerson(
          id: r[CommonCols.id] as String? ?? '',
          name: r[ContactsCols.fullName] as String? ?? '',
          code: r[ContactsCols.code] as String? ?? '',
          isOwner: r[CommonCols.id] == owner,
          stage: PersonStage.fromRow(
            stage: r[ContactsCols.stage],
            lifecycle: r[ContactsCols.lifecycle],
          ),
          relation: r[CommonCols.id] == owner || r[ContactsCols.phoneE164] != phoneE164
              ? null
              : PhoneRelation.fromValue(r[ContactsCols.phoneRelation]),
          isSecondNumber: r[ContactsCols.phoneE164] != phoneE164,
        ),
    ];
    int rank(PhonePerson p) => p.isOwner ? 0 : (p.isSecondNumber ? 2 : 1);
    out.sort((PhonePerson a, PhonePerson b) => rank(a).compareTo(rank(b)));
    return out;
  }

  /// Two records on one number whose names can be the same person; people already known to be family on the
  /// number (a relation other than "not confirmed") are left out.
  Stream<List<DuplicatePair>> watchDuplicates() {
    return db
        .watch(
          'SELECT $_cols FROM ${Tables.contacts} $_c WHERE $_alive '
          "AND COALESCE($_c.${ContactsCols.phoneE164}, '') != '' "
          "AND COALESCE($_c.${ContactsCols.phoneRelation}, 'unknown') = 'unknown' "
          'AND $_c.${ContactsCols.phoneE164} IN ('
          '  SELECT x.${ContactsCols.phoneE164} FROM ${Tables.contacts} x '
          '  WHERE x.${CommonCols.deletedAt} IS NULL AND x.${ContactsCols.mergedIntoId} IS NULL '
          "  AND COALESCE(x.${ContactsCols.phoneRelation}, 'unknown') = 'unknown' "
          "  AND COALESCE(x.${ContactsCols.phoneE164}, '') != '' "
          '  GROUP BY x.${ContactsCols.phoneE164} HAVING COUNT(*) > 1) '
          'ORDER BY $_c.${ContactsCols.phoneE164}, $_c.${CommonCols.createdAt} LIMIT 2000',
        )
        .map(pairsOf);
  }

  /// The pairs among rows ordered by phone then age (oldest first in each pair).
  static List<DuplicatePair> pairsOf(List<DbRow> rows) {
    final Map<String, List<PatientSummaryEntity>> byPhone = <String, List<PatientSummaryEntity>>{};
    for (final DbRow r in rows) {
      byPhone
          .putIfAbsent(r[ContactsCols.phoneE164] as String? ?? '', () => <PatientSummaryEntity>[])
          .add(PatientSummaryModel.fromRow(r));
    }
    final List<DuplicatePair> out = <DuplicatePair>[];
    for (final List<PatientSummaryEntity> people in byPhone.values) {
      for (int i = 0; i < people.length; i++) {
        for (int j = i + 1; j < people.length; j++) {
          if (PersonNameRule.sameName(people[i].fullName, people[j].fullName)) {
            out.add(DuplicatePair(a: people[i], b: people[j]));
          }
        }
      }
    }
    return out;
  }

  /// How [contactId] is related to the owner of their main number (null: they hold it themselves).
  Future<void> setRelation({required String contactId, required PhoneRelation? relation}) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.contacts, contactId, <String, Object?>{
        ContactsCols.phoneRelation: relation?.value,
      });
    });
  }

  /// `phone2` when the second number is the one to call first, else null (the main number).
  Future<void> setPreferred({required String contactId, required bool second}) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.contacts, contactId, <String, Object?>{
        ContactsCols.phonePreferred: second ? 'phone2' : null,
      });
    });
  }
}
