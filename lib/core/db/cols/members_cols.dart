abstract class MembersCols {
  static const String roleId = 'role_id';
  static const String displayName = 'display_name';
  static const String signInName = 'sign_in_name';
  static const String pinHash = 'pin_hash';
  static const String mustChangePassword = 'must_change_password';
  static const String isActive = 'is_active';
  static const String gender = 'gender';

  /// The member's own interface language (`ar-EG`, `ar-EG-male`, `ar-SA`, `ar`, `en`), kept with
  /// their account so it follows them to every PC; null when never chosen.
  static const String locale = 'locale';

  /// The doctor this member is (slice 010); null for non-doctors.
  static const String doctorId = 'doctor_id';
}
