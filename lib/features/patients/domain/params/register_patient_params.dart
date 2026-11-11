class RegisterPatientParams {
  const RegisterPatientParams({
    required this.fullName,
    required this.phoneInput,
    this.familyOfPatientId,
  });

  final String fullName;

  /// The phone exactly as typed.
  final String phoneInput;

  /// Set when "family member" was chosen: the new patient joins this patient's family.
  final String? familyOfPatientId;
}
