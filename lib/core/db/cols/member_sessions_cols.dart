/// Members signed in on this PC. The row id equals [memberId].
abstract class MemberSessionsCols {
  static const String memberId = 'member_id';
  static const String displayName = 'display_name';
  static const String signedInAt = 'signed_in_at';
  static const String lastUnlockAt = 'last_unlock_at';
  static const String failedPinAttempts = 'failed_pin_attempts';
  static const String pinBlocked = 'pin_blocked';
  static const String needsPasswordChange = 'needs_password_change';

  /// Kept on the PC so unlock works offline and before the first sync (added in US2). The synced
  /// `members` and `roles` rows override them when they exist (PIN changed elsewhere, role
  /// changed, account disabled).
  static const String signInName = 'sign_in_name';
  static const String roleKey = 'role_key';
  static const String permissions = 'permissions';
  static const String pinHash = 'pin_hash';
}
