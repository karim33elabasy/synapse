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

  /// The Help switch (specs/013): null = automatic (on for the first 10 sign-in days), `on` or `off`.
  static const String helpMode = 'help_mode';

  /// Sign-in days counted for the automatic Help switch, and the last one counted.
  static const String helpDays = 'help_days';
  static const String helpLastDay = 'help_last_day';

  /// The hidden "Synapse team" member of the clinic (specs/016 US7): never listed with the staff,
  /// never saved for quick sign-in, shown as "Synapse team" in history.
  static const String isSystem = 'is_system';
}
