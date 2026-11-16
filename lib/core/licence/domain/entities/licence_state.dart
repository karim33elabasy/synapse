/// The five licence states. Worked out from `subscriptions` rows, never stored.
enum LicenceState {
  trial('trial'),
  active('active'),
  grace('grace'),
  expired('expired'),
  suspended('suspended');

  const LicenceState(this.value);

  final String value;

  /// Null for a word this version does not know.
  static LicenceState? tryParse(String? value) {
    for (final LicenceState s in LicenceState.values) {
      if (s.value == value) {
        return s;
      }
    }
    return null;
  }

  /// An unknown word counts as [active]: a bad row never locks a clinic by accident.
  static LicenceState fromValue(String? value) => tryParse(value) ?? LicenceState.active;
}
