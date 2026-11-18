/// A staff member's gender. Only chooses the Egyptian Arabic wording (male or female forms);
/// null when not set, which reads as the female forms (the clinic's usual wording).
enum MemberGender {
  male('male'),
  female('female');

  const MemberGender(this.value);

  /// Stored text code. Never store the enum name or index.
  final String value;

  static MemberGender? fromValue(String? value) {
    for (final MemberGender g in MemberGender.values) {
      if (g.value == value) {
        return g;
      }
    }
    return null;
  }
}
