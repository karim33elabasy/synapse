import 'package:equatable/equatable.dart';
import 'package:synapse/core/utils/age_util.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/family_role.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';

/// A person the clinic serves. Stored in the generic `contacts` table.
class PatientEntity extends Equatable {
  const PatientEntity({
    required this.id,
    required this.code,
    required this.fullName,
    required this.phone,
    required this.createdAt,
    required this.updatedAt,
    this.phone2,
    this.gender,
    this.birthDate,
    this.isBirthDateEstimate = false,
    this.area,
    this.notes,
    this.familyId,
    this.nationalId,
    this.email,
    this.spokenName,
    this.familyRole,
    this.guardianContactId,
    this.guardianName,
    this.guardianPhone,
    this.guardianRelation,
    this.payerId,
    this.payerMemberNo,
    this.alertKinds = const <AlertKind>[],
    this.mergedIntoId,
    this.needsCompletion = false,
    this.isLead = false,
    this.stage = PersonStage.patient,
    this.stageManual,
    this.stageReason,
    this.phoneRelation,
    this.phonePreferred,
    this.source,
  });

  final String id;

  /// Patient number made on the device: branch code, device code, serial (LOC-A-000001).
  /// Never changes.
  final String code;
  final String fullName;

  /// E.164, for example +201012345678. Not unique: a family can share one number.
  final String phone;

  /// Optional second phone, E.164.
  final String? phone2;
  final PatientGender? gender;

  /// Date only (UTC midnight).
  final DateTime? birthDate;

  /// True when [birthDate] was derived from an age in years.
  final bool isBirthDateEstimate;
  final String? area;
  final String? notes;

  /// Shared by patients of one family.
  final String? familyId;

  /// Normalised: digits and A to Z only, upper case.
  final String? nationalId;
  final String? email;

  /// How the caller voice says the name (review A item 10); null = the name itself.
  final String? spokenName;
  final FamilyRole? familyRole;

  /// A patient who is the guardian, or the name and phone of one who is not.
  final String? guardianContactId;
  final String? guardianName;
  final String? guardianPhone;
  final String? guardianRelation;

  /// Null means the patient pays for themself.
  final String? payerId;
  final String? payerMemberNo;

  /// Which alert kinds exist. The text needs `patients.alerts.view`.
  final List<AlertKind> alertKinds;

  /// Set when this record was merged into another. Open that one instead.
  final String? mergedIntoId;

  /// Walk-in registered with the minimum details; the profile still needs completing (slice 010).
  final bool needsCompletion;

  /// Contacted the clinic but no booking or visit yet (`lifecycle = 'lead'`); the server makes them a
  /// patient at the first one.
  final bool isLead;

  /// The lifecycle stage (specs/031), worked out by the server.
  final PersonStage stage;

  /// `lost` or `contacted` when staff set it by hand, with [stageReason] (a lost reason code).
  final String? stageManual;
  final String? stageReason;

  /// How this person is related to the primary owner of their main number; null when they own it.
  final PhoneRelation? phoneRelation;

  /// `phone2` when the second number is the one to call first.
  final String? phonePreferred;

  /// How the person first reached or heard of the clinic (`contacts.source`): walk_in, referral, ad, website,
  /// other, whatsapp, ... Null when unknown.
  final String? source;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get hasFamily => familyId != null;

  bool get isMerged => mergedIntoId != null;

  bool get hasGuardian =>
      guardianContactId != null ||
      (guardianName ?? '').isNotEmpty ||
      (guardianPhone ?? '').isNotEmpty;

  int? ageYears(DateTime now) => birthDate == null ? null : AgeUtil.ageFrom(birthDate!, now);

  /// Sample data for tests and the gallery.
  static final PatientEntity fake = PatientEntity(
    id: '11111111-1111-4111-8111-111111111111',
    code: 'LOC-A-000001',
    fullName: 'أحمد مصطفى',
    phone: '+201012345678',
    createdAt: DateTime.utc(2026, 11, 11, 9),
    updatedAt: DateTime.utc(2026, 11, 11, 9),
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    code,
    fullName,
    phone,
    phone2,
    gender,
    birthDate,
    isBirthDateEstimate,
    area,
    notes,
    familyId,
    nationalId,
    email,
    spokenName,
    familyRole,
    guardianContactId,
    guardianName,
    guardianPhone,
    guardianRelation,
    payerId,
    payerMemberNo,
    alertKinds,
    source,
    mergedIntoId,
    needsCompletion,
    isLead,
    stage,
    stageManual,
    stageReason,
    phoneRelation,
    phonePreferred,
    updatedAt,
  ];
}
