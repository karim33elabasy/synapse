import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';

class RegisterPatientParams {
  const RegisterPatientParams({
    required this.fullName,
    required this.phoneInput,
    this.familyOfPatientId,
    this.linkLeadId,
    this.gender,
    this.phoneRelation,
    this.takeNumber = false,
    this.source = 'walk_in',
    this.nationalId,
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

  /// With [familyOfPatientId]: how the new person is related to the owner of the number (specs/031).
  final PhoneRelation? phoneRelation;

  /// The number changed hands: it is the new person's; the people on it lose it.
  final bool takeNumber;

  /// How they first reached the clinic (`contacts.source`): `walk_in` at the desk, `call` when registered while
  /// booking a phone call, `whatsapp`. The person card shows it as "First came from".
  final String source;

  /// The ID number as typed (quick registration shows the field when the clinic's ID policy is Required).
  final String? nationalId;
}
