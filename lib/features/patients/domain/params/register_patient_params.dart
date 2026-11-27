import 'package:synapse/features/patients/domain/entities/patient_gender.dart';

class RegisterPatientParams {
  const RegisterPatientParams({
    required this.fullName,
    required this.phoneInput,
    this.familyOfPatientId,
    this.linkLeadId,
    this.gender,
  });

  final String fullName;

  /// The phone exactly as typed.
  final String phoneInput;

  /// Set when "family member" was chosen: the new patient joins this patient's family.
  final String? familyOfPatientId;

  /// The lead (someone who wrote on WhatsApp) this new patient is: linked in the same save
  /// (specs/016 US2), sent to the clinic as `link_lead` once online.
  final String? linkLeadId;

  /// «أستاذ / أستاذة» picked in quick register (pre-selected from the first name); null = not known.
  final PatientGender? gender;
}
