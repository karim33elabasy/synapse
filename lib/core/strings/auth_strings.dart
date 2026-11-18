/// Keys for sign-in, PIN and lock (`auth.*`). More are added by each story.
abstract class AuthStrings {
  // Errors
  static const String wrongCredentials = 'auth.errors.wrong_credentials';
  static const String accountDisabled = 'auth.errors.account_disabled';
  static const String wrongPin = 'auth.errors.wrong_pin';
  static const String pinBlocked = 'auth.errors.pin_blocked';
  static const String pinNotSet = 'auth.errors.pin_not_set';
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
  static const String passwordMismatch = 'auth.validation.password_mismatch';
  static const String passwordRequired = 'auth.validation.password_required';
  static const String pinTooSimple = 'auth.validation.pin_too_simple';

  static const String brandTagline = 'auth.brand.tagline';
  static const String brandOffline = 'auth.brand.offline';
  static const String brandPrivate = 'auth.brand.private';
  static const String brandPin = 'auth.brand.pin';

  static const String welcomeTitle = 'auth.welcome.title';
  static const String welcomeIntro = 'auth.welcome.intro';
  static const String welcomeInternetOnce = 'auth.welcome.internet_once';
  static const String welcomeNameRequired = 'auth.welcome.name_required';
  static const String clinicClosed = 'auth.welcome.clinic_closed';
  static const String clinicClosedNamed = 'auth.welcome.clinic_closed_named';
  static const String fieldsSignInName = 'auth.fields.sign_in_name';
  static const String fieldsSignInNameHint = 'auth.fields.sign_in_name_hint';
  static const String fieldsPassword = 'auth.fields.password';
  static const String fieldsShowPassword = 'auth.fields.show_password';
  static const String fieldsHidePassword = 'auth.fields.hide_password';
  static const String signIn = 'auth.sign_in';

  static const String rolesOwner = 'auth.roles.owner';
  static const String rolesReceptionist = 'auth.roles.receptionist';
  static const String lockTitle = 'auth.lock.title';
  static const String lockIntro = 'auth.lock.intro';
  static const String lockPinIntro = 'auth.lock.pin_intro';
  static const String lockSignInNew = 'auth.lock.sign_in_new';
  static const String lockForgot = 'auth.lock.forgot';
  static const String lockForgotBody = 'auth.lock.forgot_body';
  static const String lockSignInAgain = 'auth.lock.sign_in_again';
  static const String lockBlockedBody = 'auth.lock.blocked_body';
  static const String lockNoPinBody = 'auth.lock.no_pin_body';
  static const String lockUnlock = 'auth.lock.unlock';
  static const String lockSwitchUserTitle = 'auth.lock.switch_user_title';
  static const String lockSignInIntro = 'auth.lock.sign_in_intro';
  static const String pinLabel = 'auth.pin.label';
  static const String pinBackspace = 'auth.pin.backspace';
  static const String pinChooseTitle = 'auth.pin.choose_title';
  static const String pinChooseIntro = 'auth.pin.choose_intro';
  static const String pinConfirmLabel = 'auth.pin.confirm_label';
  static const String pinSave = 'auth.pin.save';
  static const String pinSaved = 'auth.pin.saved';
  static const String passwordChangeTitle = 'auth.password.change_title';
  static const String passwordChangeIntro = 'auth.password.change_intro';
  static const String passwordNew = 'auth.password.new';
  static const String passwordConfirm = 'auth.password.confirm';
  static const String passwordSave = 'auth.password.save';
  static const String menuLock = 'auth.menu.lock';
  static const String menuChangePin = 'auth.menu.change_pin';
  static const String menuUserMenu = 'auth.menu.user_menu';

  static const String menuSwitchUser = 'auth.menu.switch_user';
  static const String lockRemoveTooltip = 'auth.lock.remove_tooltip';
  static const String lockRemoveTitle = 'auth.lock.remove_title';
  static const String lockRemoveBody = 'auth.lock.remove_body';
  static const String lockRemoveConfirm = 'auth.lock.remove_confirm';
  static const String lockRemoveMe = 'auth.lock.remove_me';
  static const String sessionEnded = 'auth.errors.session_ended';
  static const String lockSessionEndedBody = 'auth.lock.session_ended_body';
  static const String panelTitle = 'auth.panel.title';
  static const String panelIntro = 'auth.panel.intro';
  static const String panelAboutTitle = 'auth.panel.about_title';
  static const String panelName = 'auth.panel.name';
  static const String panelLanguageTitle = 'auth.panel.language_title';
  static const String panelLanguageLabel = 'auth.panel.language_label';
  static const String panelLanguageHelp = 'auth.panel.language_help';
  static const String panelAddressLabel = 'auth.panel.address_label';
  static const String panelAddressHelp = 'auth.panel.address_help';
  static const String panelAddressFemale = 'auth.panel.address_female';
  static const String panelAddressMale = 'auth.panel.address_male';
  static const String panelGenderSaved = 'auth.panel.gender_saved';
  static const String panelSignInTitle = 'auth.panel.sign_in_title';
  static const String panelChangePassword = 'auth.panel.change_password';
  static const String panelPasswordHelp = 'auth.panel.password_help';
  static const String panelPasswordSaved = 'auth.panel.password_saved';
  static const String panelLeaveTitle = 'auth.panel.leave_title';
  static const String panelLeaveHelp = 'auth.panel.leave_help';
}
