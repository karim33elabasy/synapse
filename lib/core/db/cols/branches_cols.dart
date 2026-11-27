abstract class BranchesCols {
  static const String name = 'name';
  static const String code = 'code';
  static const String isActive = 'is_active';
  static const String address = 'address';
  static const String phone = 'phone';

  /// Set once a numbered document was issued in the branch; the code can no longer change.
  static const String codeLockedAt = 'code_locked_at';

  /// ISO country of the branch (phase 3): the phone field's default country; null = the clinic's country.
  static const String country = 'country';
}
