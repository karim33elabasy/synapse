import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/utils/age_util.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/family_member.dart';
import 'package:synapse/features/patients/domain/entities/family_role.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';

DateTime _time(Object? v) => DateTime.tryParse(v as String? ?? '')?.toUtc() ?? DateTime.utc(1970);

String? _text(Object? v) {
  final String? s = v as String?;
  return s == null || s.isEmpty ? null : s;
}

/// `alert_kinds` is stored as a JSON array text (PowerSync has no array type).
List<AlertKind> parseAlertKinds(Object? v) {
  final String? s = v as String?;
  if (s == null || s.isEmpty) {
    return const <AlertKind>[];
  }
  try {
    final Object? d = jsonDecode(s);
    if (d is List) {
      return <AlertKind>[
        for (final Object? e in d)
          if (AlertKind.fromValue(e as String?) case final AlertKind k) k,
      ];
    }
  } on FormatException {
    // fall through to the empty list
  }
  return const <AlertKind>[];
}

/// A patient row of `contacts`. Owns all row conversion.
class PatientModel extends PatientEntity {
  const PatientModel({
    required super.id,
    required super.code,
    required super.fullName,
    required super.phone,
    required super.createdAt,
    required super.updatedAt,
    super.phone2,
    super.gender,
    super.birthDate,
    super.isBirthDateEstimate,
    super.area,
    super.notes,
    super.familyId,
    super.nationalId,
    super.email,
    super.spokenName,
    super.familyRole,
    super.guardianContactId,
    super.guardianName,
    super.guardianPhone,
    super.guardianRelation,
    super.payerId,
    super.payerMemberNo,
    super.alertKinds,
    super.mergedIntoId,
    super.needsCompletion,
    super.isLead,
    super.stage,
    super.stageManual,
    super.stageReason,
    super.phoneRelation,
    super.phonePreferred,
    super.source,
  });

  //==========================================================================
  // FROM ROW
  //==========================================================================

  factory PatientModel.fromRow(DbRow row) {
    return PatientModel(
      id: row[CommonCols.id] as String? ?? '',
      code: row[ContactsCols.code] as String? ?? '',
      fullName: row[ContactsCols.fullName] as String? ?? '',
      phone: row[ContactsCols.phoneE164] as String? ?? '',
      phone2: _text(row[ContactsCols.phone2]),
      gender: PatientGender.fromValue(row[ContactsCols.gender] as String?),
      birthDate: AgeUtil.parseDateText(row[ContactsCols.birthDate] as String?),
      isBirthDateEstimate: (row[ContactsCols.birthDateIsEstimate] as int? ?? 0) == 1,
      area: _text(row[ContactsCols.area]),
      notes: _text(row[ContactsCols.notes]),
      familyId: _text(row[ContactsCols.familyId]),
      nationalId: _text(row[ContactsCols.nationalId]),
      email: _text(row[ContactsCols.email]),
      spokenName: _text(row[ContactsCols.spokenName]),
      familyRole: FamilyRole.fromValue(row[ContactsCols.familyRole] as String?),
      guardianContactId: _text(row[ContactsCols.guardianContactId]),
      guardianName: _text(row[ContactsCols.guardianName]),
      guardianPhone: _text(row[ContactsCols.guardianPhoneE164]),
      guardianRelation: _text(row[ContactsCols.guardianRelation]),
      payerId: _text(row[ContactsCols.payerId]),
      payerMemberNo: _text(row[ContactsCols.payerMemberNo]),
      alertKinds: parseAlertKinds(row[ContactsCols.alertKinds]),
      mergedIntoId: _text(row[ContactsCols.mergedIntoId]),
      needsCompletion: (row[ContactsCols.needsCompletion] as int? ?? 0) == 1,
      isLead: row[ContactsCols.lifecycle] == 'lead',
      stage: PersonStage.fromRow(
        stage: row[ContactsCols.stage],
        lifecycle: row[ContactsCols.lifecycle],
      ),
      stageManual: _text(row[ContactsCols.stageManual]),
      stageReason: _text(row[ContactsCols.stageReason]),
      phoneRelation: PhoneRelation.fromValue(row[ContactsCols.phoneRelation]),
      phonePreferred: _text(row[ContactsCols.phonePreferred]),
      source: _text(row[ContactsCols.source]),
      createdAt: _time(row[CommonCols.createdAt]),
      updatedAt: _time(row[CommonCols.updatedAt]),
    );
  }

  PatientEntity toEntity() => this;

  //==========================================================================
  // TO ROW (editable columns only; stamps are added by the database wrapper)
  //==========================================================================

  static DbRow detailsRow({
    required String fullName,
    required String phoneE164,
    required String? phone2,
    required PatientGender? gender,
    required DateTime? birthDate,
    required bool isBirthDateEstimate,
    required String? area,
    required String? notes,
    String? nationalId,
    String? email,
  }) {
    return <String, Object?>{
      ContactsCols.fullName: fullName,
      ContactsCols.phoneE164: phoneE164,
      ContactsCols.phone2: phone2,
      ContactsCols.gender: gender?.value,
      ContactsCols.birthDate: birthDate == null ? null : AgeUtil.toDateText(birthDate),
      ContactsCols.birthDateIsEstimate: birthDate != null && isBirthDateEstimate ? 1 : 0,
      ContactsCols.area: area,
      ContactsCols.notes: notes,
      ContactsCols.nationalId: nationalId,
      ContactsCols.email: email,
    };
  }
}

class PatientSummaryModel extends PatientSummaryEntity {
  const PatientSummaryModel({
    required super.id,
    required super.code,
    required super.fullName,
    required super.phone,
    required super.updatedAt,
    super.birthDate,
    super.alertKinds,
    super.temperature,
    super.isLead,
    super.stage,
    super.phoneRelation,
  });

  factory PatientSummaryModel.fromRow(DbRow row) {
    return PatientSummaryModel(
      id: row[CommonCols.id] as String? ?? '',
      code: row[ContactsCols.code] as String? ?? '',
      fullName: row[ContactsCols.fullName] as String? ?? '',
      phone: row[ContactsCols.phoneE164] as String? ?? '',
      birthDate: AgeUtil.parseDateText(row[ContactsCols.birthDate] as String?),
      updatedAt: _time(row[CommonCols.updatedAt]),
      alertKinds: parseAlertKinds(row[ContactsCols.alertKinds]),
      temperature: row[ContactsCols.temperature] as String?,
      isLead: row[ContactsCols.lifecycle] == 'lead',
      stage: PersonStage.fromRow(
        stage: row[ContactsCols.stage],
        lifecycle: row[ContactsCols.lifecycle],
      ),
      phoneRelation: PhoneRelation.fromValue(row[ContactsCols.phoneRelation]),
    );
  }
}

class FamilyMemberModel extends FamilyMember {
  const FamilyMemberModel({required super.patient, super.role, super.balanceMinor});

  factory FamilyMemberModel.fromRow(DbRow row) {
    final Object? owed = row['owed'];
    final int minor = owed is num ? owed.toInt() : 0;
    return FamilyMemberModel(
      patient: PatientSummaryModel.fromRow(row),
      role: FamilyRole.fromValue(row[ContactsCols.familyRole] as String?),
      balanceMinor: minor < 0 ? 0 : minor,
    );
  }
}
