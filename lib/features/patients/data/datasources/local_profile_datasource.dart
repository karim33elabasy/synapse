import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/builtin_flags.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/db/event_keys.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/patients/data/datasources/main_profile_datasource.dart';
import 'package:synapse/features/patients/data/datasources/patients_sql.dart';
import 'package:synapse/features/patients/data/datasources/profile_sql.dart';
import 'package:synapse/features/patients/data/models/profile_mappers.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/patient_flag.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';

/// Profile extras on the local database. Each write is one transaction.
class LocalProfileDatasource implements MainProfileDatasource {
  const LocalProfileDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  String get _now => clock.now().toUtc().toIso8601String();

  //══════════════════════════════════════════════
  // WATCH
  //══════════════════════════════════════════════

  @override
  Stream<List<PatientAlert>> watchAlerts({required String contactId}) => db
      .watch(ProfileSql.alerts, parameters: <Object?>[contactId])
      .map((List<DbRow> r) => r.map(ProfileMappers.alert).toList(growable: false));

  @override
  Stream<Payer?> watchPayer({required String contactId}) => db
      .watch(ProfileSql.payerOf, parameters: <Object?>[contactId])
      .map((List<DbRow> r) => r.isEmpty ? null : ProfileMappers.payer(r.first));

  @override
  Stream<List<Payer>> watchPayers() => db
      .watch(ProfileSql.payers)
      .map((List<DbRow> r) => r.map(ProfileMappers.payer).toList(growable: false));

  @override
  Stream<List<PatientFlag>> watchFlagCatalogue() => db
      .watch(ProfileSql.flagCatalogue)
      .map((List<DbRow> r) => r.map(_flag).toList(growable: false));

  @override
  Stream<List<ContactFlag>> watchFlagsOf({required String contactId}) => db
      .watch(ProfileSql.flagsOf, parameters: <Object?>[contactId])
      .map((List<DbRow> r) => r.map(ProfileMappers.contactFlag).toList(growable: false));

  @override
  Stream<List<ChannelConsent>> watchConsents({required String contactId}) => db
      .watch(ProfileSql.consents, parameters: <Object?>[contactId, contactId, contactId])
      .map((List<DbRow> r) => r.map(ProfileMappers.consent).toList(growable: false));

  //══════════════════════════════════════════════
  // ALERTS
  //══════════════════════════════════════════════

  @override
  Future<PatientAlert> addAlert({
    required String contactId,
    required AlertKind kind,
    required String text,
    DateTime? recheckOn,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final String id = await tx.insert(Tables.contactAlerts, <String, Object?>{
        ContactAlertsCols.contactId: contactId,
        ContactAlertsCols.kind: kind.value,
        ContactAlertsCols.text: text.trim(),
        ContactAlertsCols.recordedAt: _now,
        ContactAlertsCols.recheckOn: ProfileMappers.dateText(recheckOn),
      });
      await _syncAlertKinds(tx, contactId);
      return ProfileMappers.alert((await tx.getOptional(ProfileSql.alertById, <Object?>[id]))!);
    });
  }

  @override
  Future<PatientAlert> editAlert({
    required String alertId,
    required String text,
    DateTime? recheckOn,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(ProfileSql.alertById, <Object?>[alertId]);
      if (row == null || row[CommonCols.deletedAt] != null) {
        throw const NotFoundException();
      }
      await tx.update(Tables.contactAlerts, alertId, <String, Object?>{
        ContactAlertsCols.text: text.trim(),
        ContactAlertsCols.recheckOn: ProfileMappers.dateText(recheckOn),
      });
      return ProfileMappers.alert(
        (await tx.getOptional(ProfileSql.alertById, <Object?>[alertId]))!,
      );
    });
  }

  @override
  Future<void> removeAlert({required String alertId}) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(ProfileSql.alertById, <Object?>[alertId]);
      if (row == null || row[CommonCols.deletedAt] != null) {
        throw const NotFoundException();
      }
      await tx.update(Tables.contactAlerts, alertId, <String, Object?>{CommonCols.deletedAt: _now});
      await _syncAlertKinds(tx, row[ContactAlertsCols.contactId]! as String);
    });
  }

  /// Keeps the denormalised `contacts.alert_kinds` (JSON array text) in step with the rows.
  Future<void> _syncAlertKinds(DbTransaction tx, String contactId) async {
    final List<DbRow> kinds = await tx.getAll(ProfileSql.alertKinds, <Object?>[contactId]);
    await tx.update(Tables.contacts, contactId, <String, Object?>{
      ContactsCols.alertKinds: jsonEncode(kinds.map((DbRow r) => r['kind']).toList()),
    });
  }

  //══════════════════════════════════════════════
  // PAYER, FLAGS, CONSENTS
  //══════════════════════════════════════════════

  @override
  Stream<List<Payer>> watchAllPayers() => db
      .watch(ProfileSql.allPayers)
      .map((List<DbRow> r) => r.map(ProfileMappers.payer).toList(growable: false));

  @override
  Stream<List<PatientFlag>> watchAllFlags() => db
      .watch(ProfileSql.allFlags)
      .map((List<DbRow> r) => r.map(_flag).toList(growable: false));

  /// A flag row, with the built-in "Check phone" recognised by its id (specs/011 US3).
  PatientFlag _flag(DbRow r) {
    final PatientFlag f = ProfileMappers.flag(r);
    return f.id == BuiltinFlags.checkPhoneIdOf(identity.orgId)
        ? f.withBuiltInKey(BuiltinFlags.checkPhone)
        : f;
  }

  static String? _i18nText(Map<String, String> m) {
    final Map<String, String> clean = <String, String>{
      for (final MapEntry<String, String> e in m.entries)
        if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
    };
    return clean.isEmpty ? null : jsonEncode(clean);
  }

  @override
  Future<Payer> savePayer({
    String? id,
    required PayerKind kind,
    required String name,
    Map<String, String> nameI18n = const <String, String>{},
    bool isActive = true,
  }) {
    final String n = name.trim();
    if (n.isEmpty || n.length > 80) {
      throw const ValidationFailure(field: 'name', messageKey: PatientsStrings.payerNameBad);
    }
    return db.writeTransaction((DbTransaction tx) async {
      final Map<String, Object?> row = <String, Object?>{
        PayersCols.kind: kind.value,
        PayersCols.name: n,
        PayersCols.nameI18n: _i18nText(nameI18n),
        PayersCols.isActive: isActive ? 1 : 0,
      };
      final String savedId;
      if (id == null) {
        savedId = await tx.insert(Tables.payers, row);
      } else {
        if (await tx.getOptional(ProfileSql.payerById, <Object?>[id]) == null) {
          throw const NotFoundException();
        }
        await tx.update(Tables.payers, id, row);
        savedId = id;
      }
      return ProfileMappers.payer(
        (await tx.getOptional(ProfileSql.payerById, <Object?>[savedId]))!,
      );
    });
  }

  @override
  Future<PatientFlag> saveFlag({
    String? id,
    required String name,
    Map<String, String> nameI18n = const <String, String>{},
    int colorIndex = 0,
    bool isActive = true,
    int sort = 0,
  }) {
    final String n = name.trim();
    if (n.isEmpty || n.length > 30) {
      throw const ValidationFailure(field: 'name', messageKey: PatientsStrings.flagNameBad);
    }
    return db.writeTransaction((DbTransaction tx) async {
      final Map<String, Object?> row = <String, Object?>{
        PatientFlagsCols.name: n,
        PatientFlagsCols.nameI18n: _i18nText(nameI18n),
        PatientFlagsCols.colorIndex: colorIndex.clamp(0, 7),
        PatientFlagsCols.isActive: isActive ? 1 : 0,
        PatientFlagsCols.sort: sort,
      };
      final String savedId;
      if (id == null) {
        savedId = await tx.insert(Tables.patientFlags, row);
      } else {
        if (await tx.getOptional(ProfileSql.flagById, <Object?>[id]) == null) {
          throw const NotFoundException();
        }
        await tx.update(Tables.patientFlags, id, row);
        savedId = id;
      }
      return ProfileMappers.flag((await tx.getOptional(ProfileSql.flagById, <Object?>[savedId]))!);
    });
  }

  @override
  Future<int> payerUse(String id) async =>
      ((await db.getOptional(ProfileSql.payerUse, <Object?>[id]))?['n'] as int?) ?? 0;

  @override
  Future<int> flagUse(String id) async =>
      ((await db.getOptional(ProfileSql.flagUse, <Object?>[id]))?['n'] as int?) ?? 0;

  @override
  Future<void> setPayer({required String contactId, String? payerId, String? memberNo}) {
    return db.writeTransaction((DbTransaction tx) async {
      final String? no = memberNo?.trim();
      await tx.update(Tables.contacts, contactId, <String, Object?>{
        ContactsCols.payerId: payerId,
        ContactsCols.payerMemberNo: payerId == null || no == null || no.isEmpty ? null : no,
      });
    });
  }

  @override
  Future<void> toggleFlag({required String contactId, required String flagId, required bool on}) {
    final String id = DeterministicId.of(identity.orgId, '$contactId|$flagId');
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? link = await tx.getOptional(ProfileSql.flagLink, <Object?>[contactId, flagId]);
      if (link == null) {
        if (on) {
          await tx.insert(Tables.contactFlags, <String, Object?>{
            CommonCols.id: id,
            ContactFlagsCols.contactId: contactId,
            ContactFlagsCols.flagId: flagId,
          });
        }
        return;
      }
      final bool isOn = link[CommonCols.deletedAt] == null;
      if (isOn != on) {
        await tx.update(Tables.contactFlags, link[CommonCols.id]! as String, <String, Object?>{
          CommonCols.deletedAt: on ? null : _now,
        });
      }
    });
  }

  @override
  Future<ChannelConsent> setConsent({
    required String contactId,
    required ConsentChannel channel,
    required String address,
    required ConsentStatus status,
    required ConsentSource source,
  }) {
    final String id = DeterministicId.of(identity.orgId, '${channel.value}|$address');
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? before = await tx.getOptional(ProfileSql.consentById, <Object?>[id]);
      final ConsentStatus from = before == null || before[CommonCols.deletedAt] != null
          ? ConsentStatus.unknown
          : ConsentStatus.fromValue(before[ChannelConsentsCols.status] as String?);
      if (before == null) {
        await tx.insert(Tables.channelConsents, <String, Object?>{
          CommonCols.id: id,
          ChannelConsentsCols.channel: channel.value,
          ChannelConsentsCols.address: address,
          ChannelConsentsCols.status: status.value,
          ChannelConsentsCols.source: source.value,
          ChannelConsentsCols.changedAt: _now,
        });
      } else if (from != status) {
        await tx.update(Tables.channelConsents, id, <String, Object?>{
          ChannelConsentsCols.status: status.value,
          ChannelConsentsCols.source: source.value,
          ChannelConsentsCols.changedAt: _now,
          CommonCols.deletedAt: null,
        });
      }
      if (from != status) {
        await tx.insert(Tables.consentChanges, <String, Object?>{
          ConsentChangesCols.consentId: id,
          ConsentChangesCols.contactId: contactId,
          ConsentChangesCols.fromStatus: from.value,
          ConsentChangesCols.toStatus: status.value,
          ConsentChangesCols.source: source.value,
        });
      }
      return ProfileMappers.consent((await tx.getOptional(ProfileSql.consentById, <Object?>[id]))!);
    });
  }

  //══════════════════════════════════════════════
  // FAMILY AND GUARDIAN
  //══════════════════════════════════════════════

  @override
  Future<void> joinFamily({required String patientId, required String relativeId, String? role}) {
    return db.writeTransaction((DbTransaction tx) async {
      if (patientId == relativeId) {
        throw const ValidationFailure(field: 'family', messageKey: PatientsStrings.familySelf);
      }
      final DbRow? a = await tx.getOptional(PatientsSql.byId, <Object?>[patientId]);
      final DbRow? b = await tx.getOptional(PatientsSql.byId, <Object?>[relativeId]);
      if (a == null || b == null) {
        throw const NotFoundException();
      }
      final String? fa = _nonEmpty(a[ContactsCols.familyId]);
      final String? fb = _nonEmpty(b[ContactsCols.familyId]);
      if (fa != null && fb != null && fa != fb) {
        throw const ValidationFailure(field: 'family', messageKey: PatientsStrings.familyConflict);
      }
      final String familyId = fa ?? fb ?? RowStamper(identity: identity, clock: clock).newId();
      if (fa != familyId) {
        await tx.update(Tables.contacts, patientId, <String, Object?>{
          ContactsCols.familyId: familyId,
          ContactsCols.familyRole: ?role,
        });
        await tx.insertEvent(
          contactId: patientId,
          typeKey: EventKeys.contactUpdated,
          data: <String, Object?>{'reason': 'family_link'},
        );
      } else if (role != null) {
        await tx.update(Tables.contacts, patientId, <String, Object?>{
          ContactsCols.familyRole: role,
        });
      }
      if (fb != familyId) {
        await tx.update(Tables.contacts, relativeId, <String, Object?>{
          ContactsCols.familyId: familyId,
        });
        await tx.insertEvent(
          contactId: relativeId,
          typeKey: EventKeys.contactUpdated,
          data: <String, Object?>{'reason': 'family_link'},
        );
      }
    });
  }

  @override
  Future<void> leaveFamily({required String patientId}) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? row = await tx.getOptional(PatientsSql.byId, <Object?>[patientId]);
      if (row == null) {
        throw const NotFoundException();
      }
      final String? old = _nonEmpty(row[ContactsCols.familyId]);
      if (old == null) {
        return;
      }
      await tx.update(Tables.contacts, patientId, <String, Object?>{
        ContactsCols.familyId: null,
        ContactsCols.familyRole: null,
      });
      await tx.insertEvent(
        contactId: patientId,
        typeKey: EventKeys.familyLeft,
        data: <String, Object?>{'family_id': old},
      );
    });
  }

  @override
  Future<void> setGuardian({
    required String patientId,
    String? guardianContactId,
    String? name,
    String? phoneE164,
    String? relation,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final String? link = _nonEmpty(guardianContactId);
      if (link == patientId) {
        throw const ValidationFailure(field: 'guardian', messageKey: PatientsStrings.guardianSelf);
      }
      if (link != null && await tx.getOptional(ProfileSql.liveContact, <Object?>[link]) == null) {
        throw const NotFoundFailure();
      }
      final String? n = _nonEmpty(name?.trim());
      final String? ph = _nonEmpty(phoneE164?.trim());
      final String? rel = _nonEmpty(relation?.trim());
      final bool typed = n != null && ph != null && rel != null;
      final bool any = link != null || n != null || ph != null || rel != null;
      if (any && link == null && !typed) {
        throw const ValidationFailure(
          field: 'guardian',
          messageKey: PatientsStrings.guardianIncomplete,
        );
      }
      await tx.update(Tables.contacts, patientId, <String, Object?>{
        ContactsCols.guardianContactId: link,
        ContactsCols.guardianName: link == null ? n : null,
        ContactsCols.guardianPhoneE164: link == null ? ph : null,
        ContactsCols.guardianRelation: link == null ? rel : null,
      });
      await tx.insertEvent(
        contactId: patientId,
        typeKey: EventKeys.contactUpdated,
        data: <String, Object?>{'reason': 'guardian'},
      );
    });
  }

  static String? _nonEmpty(Object? v) {
    final String? s = v as String?;
    return s == null || s.isEmpty ? null : s;
  }
}
