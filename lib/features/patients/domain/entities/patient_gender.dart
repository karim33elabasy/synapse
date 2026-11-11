enum PatientGender {
  male('male'),
  female('female');

  const PatientGender(this.value);

  /// Stored text code.
  final String value;

  /// Unknown or empty text means "not set".
  static PatientGender? fromValue(String? value) {
    for (final PatientGender g in PatientGender.values) {
      if (g.value == value) {
        return g;
      }
    }
    return null;
  }
}
