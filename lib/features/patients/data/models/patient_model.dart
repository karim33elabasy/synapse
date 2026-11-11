import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/utils/age_util.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';

DateTime _time(Object? v) =>
    DateTime.tryParse(v as String? ?? '')?.toUtc() ?? DateTime.utc(1970);

String? _text(Object? v) {
  final String? s = v as String?;
  return s == null || s.isEmpty ? null : s;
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
      isBirthDateEstimate:
          (row[ContactsCols.birthDateIsEstimate] as int? ?? 0) == 1,
      area: _text(row[ContactsCols.area]),
      notes: _text(row[ContactsCols.notes]),
      familyId: _text(row[ContactsCols.familyId]),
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
  }) {
    return <String, Object?>{
      ContactsCols.fullName: fullName,
      ContactsCols.phoneE164: phoneE164,
      ContactsCols.phone2: phone2,
      ContactsCols.gender: gender?.value,
      ContactsCols.birthDate: birthDate == null
          ? null
          : AgeUtil.toDateText(birthDate),
      ContactsCols.birthDateIsEstimate: birthDate != null && isBirthDateEstimate
          ? 1
          : 0,
      ContactsCols.area: area,
      ContactsCols.notes: notes,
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
  });

  factory PatientSummaryModel.fromRow(DbRow row) {
    return PatientSummaryModel(
      id: row[CommonCols.id] as String? ?? '',
      code: row[ContactsCols.code] as String? ?? '',
      fullName: row[ContactsCols.fullName] as String? ?? '',
      phone: row[ContactsCols.phoneE164] as String? ?? '',
      birthDate: AgeUtil.parseDateText(row[ContactsCols.birthDate] as String?),
      updatedAt: _time(row[CommonCols.updatedAt]),
    );
  }
}
