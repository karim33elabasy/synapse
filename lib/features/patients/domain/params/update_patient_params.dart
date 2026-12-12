import 'package:synapse/features/patients/domain/entities/patient_gender.dart';

class UpdatePatientParams {
  const UpdatePatientParams({
    required this.id,
    required this.fullName,
    required this.phoneInput,
    this.phone2Input,
    this.gender,
    this.birthDate,
    this.ageYears,
    this.area,
    this.notes,
    this.familyOfPatientId,
    this.nationalId,
    this.email,
    this.spokenName,
    this.source,
  });

  final String id;
  final String fullName;
  final String phoneInput;
  final String? phone2Input;
  final PatientGender? gender;

  /// Exactly one of [birthDate] and [ageYears] may be set.
  final DateTime? birthDate;
  final int? ageYears;
  final String? area;
  final String? notes;

  /// Set when the phone changed to a shared one and "family member" was chosen.
  final String? familyOfPatientId;

  /// As typed; stored normalised. Empty clears it.
  final String? nationalId;
  final String? email;

  /// How the caller voice says the name; empty = the name itself (stored as null).
  final String? spokenName;

  /// "How did you hear about us?" (`contacts.source`); null leaves it as it is.
  final String? source;
}
