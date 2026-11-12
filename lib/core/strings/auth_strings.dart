/// Keys for sign-in, PIN and lock (`auth.*`). More are added by each story.
abstract class AuthStrings {
  // Errors
  static const String wrongCredentials = 'auth.errors.wrong_credentials';
  static const String accountDisabled = 'auth.errors.account_disabled';
  static const String wrongPin = 'auth.errors.wrong_pin';
  static const String pinBlocked = 'auth.errors.pin_blocked';
  static const String waitingChanges = 'auth.errors.waiting_changes';
  // Validation
  static const String signInNameInvalid = 'auth.validation.sign_in_name_invalid';
  static const String keyboardLanguage = 'auth.validation.keyboard_language';
  static const String passwordTooShort = 'auth.validation.password_too_short';
  static const String passwordTooLong = 'auth.validation.password_too_long';
  static const String passwordSameAsName = 'auth.validation.password_same_as_name';
  static const String passwordInvalid = 'auth.validation.password_invalid';
  static const String pinLength = 'auth.validation.pin_length';
  static const String pinMismatch = 'auth.validation.pin_mismatch';
  static const String pinTooSimple = 'auth.validation.pin_too_simple';
}
