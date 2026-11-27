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

  /// The server's `pin_set_at` for [pinHash] (from `my_pin_hash`). A synced `members.pin_set_at` that
  /// differs means the PIN changed on another PC; null on the server means it was reset.
  static const String pinSetAt = 'pin_set_at';

  /// The clinic of the member (slice 006 fix): the quick sign-in list shows only the clinic this PC is
  /// registered to, and signing in for one clinic removes the people of any other clinic from this PC.
  static const String orgId = 'org_id';

  /// The member's gender, so the Egyptian Arabic wording is right before the first sync.
  static const String gender = 'gender';

  /// The member's account language at sign-in, so a new PC speaks it before the first sync.
  static const String locale = 'locale';

  /// 1 when the server ended this member's saved sign-in on this PC (password changed or reset,
  /// account signed out everywhere). Their PIN alone no longer opens the app: without a session
  /// nothing they do can reach the clinic, so they sign in with their password once.
  static const String sessionEnded = 'session_ended';
}
