import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/national_id_check.dart';
import 'package:synapse/core/utils/age_util.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/patients/data/datasources/local_leads_datasource.dart';
import 'package:synapse/features/patients/data/datasources/main_patients_datasource.dart';
import 'package:synapse/features/patients/data/datasources/patient_search_sql.dart';
import 'package:synapse/features/patients/data/datasources/patients_sql.dart';
import 'package:synapse/features/patients/data/models/patient_history_entry_model.dart';
import 'package:synapse/features/patients/data/models/patient_model.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';

/// Patients on the local database. Every user action is one transaction that also
/// writes its history event.
class LocalPatientsDatasource implements MainPatientsDatasource {
  const LocalPatientsDatasource({
    required this.db,
    required this.identity,
    required this.clock,
    required this.numbering,
  });

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;
  final NumberingService numbering;

  //══════════════════════════════════════════════
  // WATCH
  //══════════════════════════════════════════════

  @override
  Stream<List<PatientSummaryModel>> watchPatients({required String query, required int limit}) {
    final PatientSearchSql search = PatientSearchSql(query);
    final Stream<List<DbRow>> rows = search.isEmpty
        ? db.watch(PatientsSql.recent, parameters: <Object?>[limit])
        : db.watch(PatientsSql.search(search), parameters: PatientsSql.searchParams(search, limit));
    return rows.map((List<DbRow> r) => r.map(PatientSummaryModel.fromRow).toList(growable: false));
  }

  @override
  Stream<PatientModel> watchPatient({required String id}) {
    return db.watch(PatientsSql.byId, parameters: <Object?>[id]).map((List<DbRow> rows) {
      if (rows.isEmpty) {
        throw const NotFoundException();
      }
      return PatientModel.fromRow(rows.first);
    });
  }

  @override
  Stream<List<PatientSummaryModel>> watchFamilyMembers({required String patientId}) {
    return db
        .watch(PatientsSql.familyMembers, parameters: <Object?>[patientId, patientId])
        .map((List<DbRow> r) => r.map(PatientSummaryModel.fromRow).toList(growable: false));
  }

  @override
  Stream<List<FamilyMemberModel>> watchFamilyBalances({required String patientId}) {
    return db
        .watch(PatientsSql.familyBalances, parameters: <Object?>[patientId])
        .map((List<DbRow> r) => r.map(FamilyMemberModel.fromRow).toList(growable: false));
  }

  @override
  Stream<List<PatientHistoryEntryModel>> watchPatientHistory({required String patientId}) {
    return db
        .watch(PatientsSql.history, parameters: <Object?>[patientId])
        .map((List<DbRow> r) => r.map(PatientHistoryEntryModel.fromRow).toList(growable: false));
  }

  @override
  Future<List<PatientSummaryModel>> findByPhone({
    required PhoneNumber phone,
    String? exceptPatientId,
  }) async {
    final List<DbRow> rows = await db.getAll(PatientsSql.byPhone, <Object?>[phone.e164]);
    return rows
        .map(PatientSummaryModel.fromRow)
        .where((PatientSummaryModel p) => p.id != exceptPatientId)
        .toList(growable: false);
  }

  @override
  Future<List<PatientSummaryModel>> findByNationalId({
    required String nationalId,
    String? exceptPatientId,
  }) async {
    final String key = NationalIdCheck.normalise(nationalId);
    if (key.isEmpty) {
      return const <PatientSummaryModel>[];
    }
    final List<DbRow> rows = await db.getAll(PatientsSql.byNationalId, <Object?>[key]);
    return rows
        .map(PatientSummaryModel.fromRow)
        .where((PatientSummaryModel p) => p.id != exceptPatientId)
        .toList(growable: false);
  }

  //══════════════════════════════════════════════
  // REGISTER
  //══════════════════════════════════════════════

  @override
  Future<PatientModel> registerPatient({required RegisterPatientParams params}) {
    final PhoneNumber phone = PhoneUtil.parse(params.phoneInput)!;
    final String name = PatientValidators.tidyName(params.fullName);
    return db.writeTransaction((DbTransaction tx) async {
      final String? familyId = params.familyOfPatientId == null
          ? null
          : await _joinFamily(tx, relativeId: params.familyOfPatientId!, phoneE164: phone.e164);
      final String code = await numbering.nextPatientCode(tx);
      final String id = await tx.insert(Tables.contacts, <String, Object?>{
        ContactsCols.code: code,
        ContactsCols.fullName: name,
        ContactsCols.phoneE164: phone.e164,
        ContactsCols.gender: params.gender?.value,
        ContactsCols.birthDateIsEstimate: 0,
        ContactsCols.familyId: familyId,
        ContactsCols.phoneRelation: familyId == null
            ? null
            : (params.phoneRelation ?? PhoneRelation.other).value,
        ContactsCols.source: params.source,
        ContactsCols.nationalId: _idOrNull(params.nationalId),
        ContactsCols.lifecycle: 'active',
        ContactsCols.firstBranchId: identity.branchId,
        ContactsCols.searchText: SearchNormalizer.buildSearchText(
          fullName: name,
          code: code,
          phones: <String?>[phone.e164],
        ),
      });
      await tx.insertEvent(contactId: id, typeKey: EventKeys.contactCreated);
      if (params.takeNumber) {
        await _releaseNumber(tx, phone.e164, keep: id);
      }
      if (params.linkLeadId != null) {
        await LocalLeadsDatasource.queueLink(tx, leadId: params.linkLeadId!, patientId: id);
      }
      return PatientModel.fromRow((await tx.getOptional(PatientsSql.byId, <Object?>[id]))!);
    });
  }

  static String? _idOrNull(String? raw) {
    final String id = NationalIdCheck.normalise(raw ?? '');
    return id.isEmpty ? null : id;
  }

  //══════════════════════════════════════════════
  // UPDATE
  //══════════════════════════════════════════════

  @override
  Future<PatientModel> updatePatient({required UpdatePatientParams params}) {
    final PhoneNumber phone = PhoneUtil.parse(params.phoneInput)!;
    final PhoneNumber? phone2 = (params.phone2Input ?? '').trim().isEmpty
        ? null
        : PhoneUtil.parse(params.phone2Input!);
    final bool fromAge = params.ageYears != null;
    final DateTime? birthDate = fromAge
        ? AgeUtil.birthDateFromAge(params.ageYears!, clock.now())
        : params.birthDate;
    String? tidy(String? v) => (v ?? '').trim().isEmpty ? null : v!.trim();
    final String normalisedId = NationalIdCheck.normalise(params.nationalId ?? '');
    final String? nationalId = normalisedId.isEmpty ? null : normalisedId;

    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? current = await tx.getOptional(PatientsSql.byId, <Object?>[params.id]);
      if (current == null) {
        throw const NotFoundException();
      }
      final PatientModel before = PatientModel.fromRow(current);
      // An age that still matches the stored estimate keeps the stored date.
      final bool keepEstimate =
          fromAge &&
          before.isBirthDateEstimate &&
          before.birthDate != null &&
          AgeUtil.ageFrom(before.birthDate!, clock.now()) == params.ageYears;
      final DbRow wanted = PatientModel.detailsRow(
        fullName: PatientValidators.tidyName(params.fullName),
        phoneE164: phone.e164,
        phone2: phone2?.e164,
        gender: params.gender,
        birthDate: keepEstimate ? before.birthDate : birthDate,
        isBirthDateEstimate: fromAge,
        area: tidy(params.area),
        notes: tidy(params.notes),
        nationalId: nationalId,
        email: tidy(params.email),
      )..[ContactsCols.spokenName] = tidy(params.spokenName);
      if (params.source != null) {
        wanted[ContactsCols.source] = params.source;
      }

      final DbRow changes = <String, Object?>{};
      final Map<String, Object?> diff = <String, Object?>{};
      wanted.forEach((String col, Object? to) {
        final Object? from = current[col];
        final bool same = (from ?? '') == (to ?? '') || (from == null && to == 0);
        if (!same) {
          changes[col] = to;
          diff[col] = <String, Object?>{'from': from, 'to': to};
        }
      });

      String? reason;
      if (params.familyOfPatientId != null) {
        final String familyId = await _joinFamily(
          tx,
          relativeId: params.familyOfPatientId!,
          phoneE164: phone.e164,
        );
        if (familyId != current[ContactsCols.familyId]) {
          changes[ContactsCols.familyId] = familyId;
          reason = 'family_link';
        }
      }

      // Saving the details of a patient booked by phone completes the profile (slice 010).
      if ((current[ContactsCols.needsCompletion] as int? ?? 0) == 1) {
        changes[ContactsCols.needsCompletion] = 0;
      }
      if (changes.isEmpty) {
        return before;
      }
      changes[ContactsCols.searchText] = SearchNormalizer.buildSearchText(
        fullName: wanted[ContactsCols.fullName]! as String,
        code: before.code,
        phones: <String?>[phone.e164, phone2?.e164],
      );
      await tx.update(Tables.contacts, params.id, changes);
      await tx.insertEvent(
        contactId: params.id,
        typeKey: EventKeys.contactUpdated,
        data: <String, Object?>{if (diff.isNotEmpty) 'changes': diff, 'reason': ?reason},
      );
      return PatientModel.fromRow((await tx.getOptional(PatientsSql.byId, <Object?>[params.id]))!);
    });
  }

  //══════════════════════════════════════════════
  // FAMILY LINK
  //══════════════════════════════════════════════

  /// Returns the family id the new member joins. When nobody on [phoneE164] has a family
  /// yet, one is created and written to every existing patient on that phone (and to
  /// [relativeId]), each with a history event, in the caller's transaction.
  Future<String> _joinFamily(
    DbTransaction tx, {
    required String relativeId,
    required String phoneE164,
  }) async {
    final DbRow? relative = await tx.getOptional(PatientsSql.familyOf, <Object?>[relativeId]);
    final String? existing = relative?[ContactsCols.familyId] as String?;
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final List<DbRow> onPhone = await tx.getAll(
      'SELECT ${CommonCols.id}, ${ContactsCols.familyId} FROM ${Tables.contacts} '
      'WHERE ${CommonCols.deletedAt} IS NULL AND ${ContactsCols.phoneE164} = ?',
      <Object?>[phoneE164],
    );
    for (final DbRow r in onPhone) {
      final String? f = r[ContactsCols.familyId] as String?;
      if (f != null && f.isNotEmpty) {
        return f;
      }
    }
    final String familyId = RowStamper(identity: identity, clock: clock).newId();
    final Set<String> members = <String>{
      relativeId,
      ...onPhone.map((DbRow r) => r[CommonCols.id]! as String),
    };
    for (final String id in members) {
      await tx.update(Tables.contacts, id, <String, Object?>{ContactsCols.familyId: familyId});
      await tx.insertEvent(
        contactId: id,
        typeKey: EventKeys.contactUpdated,
        data: <String, Object?>{'reason': 'family_link'},
      );
    }
    return familyId;
  }

  /// The number changed hands: everyone else on [e164] loses it (a main number is replaced by their second one,
  /// or emptied). The server then makes the person who kept it the number's owner.
  static Future<void> _releaseNumber(DbTransaction tx, String e164, {required String keep}) async {
    final List<DbRow> rows = await tx.getAll(
      'SELECT ${CommonCols.id}, ${ContactsCols.phoneE164}, ${ContactsCols.phone2} FROM ${Tables.contacts} '
      'WHERE ${CommonCols.deletedAt} IS NULL AND ${CommonCols.id} != ? '
      'AND (${ContactsCols.phoneE164} = ? OR ${ContactsCols.phone2} = ?)',
      <Object?>[keep, e164, e164],
    );
    for (final DbRow r in rows) {
      final bool main = r[ContactsCols.phoneE164] == e164;
      final String? second = r[ContactsCols.phone2] as String?;
      await tx.update(Tables.contacts, r[CommonCols.id]! as String, <String, Object?>{
        if (main) ContactsCols.phoneE164: second == e164 ? '' : (second ?? ''),
        if (main) ContactsCols.phoneRelation: null,
        ContactsCols.phone2: null,
      });
    }
  }
}
