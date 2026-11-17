/// The kind of a medical alert on a patient.
enum AlertKind {
  allergy('allergy'),
  chronic('chronic'),
  medication('medication'),
  pregnancy('pregnancy'),
  other('other');

  const AlertKind(this.value);

  final String value;

  static AlertKind? fromValue(String? value) {
    for (final AlertKind k in AlertKind.values) {
      if (k.value == value) {
        return k;
      }
    }
    return null;
  }
}
