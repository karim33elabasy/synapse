/// "What kind of clinic is this?" (specs/012 R3). The answer only picks the recommended answers on
/// later pages of the setup guide; it never overwrites a saved setting.
enum ClinicKind {
  /// One doctor, often with an assistant at the front (عيادة خاصة).
  solo('solo'),

  /// Several specialties under one roof, central reception (مجمع عيادات / مركز طبي).
  polyclinic('polyclinic'),

  /// Dentists: fixed-time appointments, pay after the visit (مركز أسنان).
  dental('dental'),

  /// Sessions by therapist or room: physiotherapy, laser, beauty (علاج طبيعي / ليزر).
  sessions('sessions'),

  /// A big centre where a separate cashier window takes the money (خزنة).
  withCashier('with_cashier'),

  /// A charity, mosque or church clinic: walk-ins, small fixed fee (مستوصف خيري).
  charity('charity'),

  /// None of the above: general defaults.
  other('other');

  const ClinicKind(this.wire);

  /// The value stored in `organizations.settings.setup.kind`.
  final String wire;

  static ClinicKind? fromWire(Object? v) {
    for (final ClinicKind k in values) {
      if (k.wire == v) {
        return k;
      }
    }
    return null;
  }
}
