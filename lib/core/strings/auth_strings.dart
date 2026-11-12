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
  static const String passwordRequired = 'auth.validation.password_required';
  static const String pinTooSimple = 'auth.validation.pin_too_simple';

  static const String welcomeTitle = 'auth.welcome.title';
  static const String welcomeIntro = 'auth.welcome.intro';
  static const String welcomeInternetOnce = 'auth.welcome.internet_once';
  static const String welcomeNameRequired = 'auth.welcome.name_required';
  static const String fieldsSignInName = 'auth.fields.sign_in_name';
  static const String fieldsSignInNameHint = 'auth.fields.sign_in_name_hint';
  static const String fieldsPassword = 'auth.fields.password';
  static const String fieldsShowPassword = 'auth.fields.show_password';
  static const String fieldsHidePassword = 'auth.fields.hide_password';
  static const String signIn = 'auth.sign_in';
}
