abstract class MembersCols {
  static const String roleId = 'role_id';
  static const String displayName = 'display_name';
  static const String signInName = 'sign_in_name';

  /// When the member's PIN was last set (server trigger); null while they have none. The PIN hash
  /// itself never leaves the server except to its owner (`my_pin_hash`, review D item 9), so a PC
  /// learns "reset" (null) and "changed on another PC" (a new time) from this.
  static const String pinSetAt = 'pin_set_at';
  static const String mustChangePassword = 'must_change_password';
  static const String isActive = 'is_active';
  static const String gender = 'gender';

  /// The member's own interface language (`ar-EG`, `ar-EG-male`, `ar-SA`, `ar`, `en`), kept with
  /// their account so it follows them to every PC; null when never chosen.
  static const String locale = 'locale';

  /// The doctor this member is (slice 010); null for non-doctors.
  static const String doctorId = 'doctor_id';

  /// The doctor this member assists (specs/031 W-06): several assistants may assist one doctor.
  static const String assistsDoctorId = 'assists_doctor_id';

  /// The Help switch (specs/013): null = automatic (on for the first 10 sign-in days), `on` or `off`.
  static const String helpMode = 'help_mode';

  /// Sign-in days counted for the automatic Help switch, and the last one counted.
  static const String helpDays = 'help_days';
  static const String helpLastDay = 'help_last_day';

  /// The hidden "Synapse team" member of the clinic (specs/016 US7): never listed with the staff,
  /// never saved for quick sign-in, shown as "Synapse team" in history.
  static const String isSystem = 'is_system';

  /// The member's own permissions on top of the role (specs/031 A): JSON `{key: "allow" | "deny"}`; a key not in it
  /// follows the role. Written only by the server (`set_member_permissions`).
  static const String permissionOverrides = 'permission_overrides';
}
