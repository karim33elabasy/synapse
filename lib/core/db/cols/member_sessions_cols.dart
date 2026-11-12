/// Members signed in on this PC. The row id equals [memberId].
abstract class MemberSessionsCols {
  static const String memberId = 'member_id';
  static const String displayName = 'display_name';
  static const String signedInAt = 'signed_in_at';
  static const String lastUnlockAt = 'last_unlock_at';
  static const String failedPinAttempts = 'failed_pin_attempts';
  static const String pinBlocked = 'pin_blocked';
  static const String needsPasswordChange = 'needs_password_change';
}
