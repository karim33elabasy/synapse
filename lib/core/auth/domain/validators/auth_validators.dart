import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/validators/common_passwords.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/auth_strings.dart';

/// Field names used in [ValidationFailure.field] by the sign-in, PC and staff forms.
abstract class AuthFields {
  static const String signInName = 'signInName';
  static const String password = 'password';
  static const String pin = 'pin';
  static const String pinConfirm = 'pinConfirm';
  static const String pcName = 'pcName';
  static const String displayName = 'displayName';
  static const String idleMinutes = 'idleMinutes';
  static const String reason = 'reason';
}

/// The rules of data-model.md "Validation rules", mirrored by SQL checks. Each returns null
/// when the input is valid.
abstract class AuthValidators {
  static const int signInNameMin = 3;
  static const int signInNameMax = 32;
  static const int passwordMin = 8;
  static const int passwordMax = 72;
  static const int pinMin = 4;
  static const int pinMax = 6;
  static const int pcNameMin = 2;
  static const int pcNameMax = 40;
  static const int displayNameMin = 2;
  static const int displayNameMax = 60;
  static const int idleMinutesMin = 1;
  static const int idleMinutesMax = 30;
  static const int reasonMax = 200;

  static final RegExp _signInName = RegExp(r'^[a-z][a-z0-9.-]{2,31}$');
  static final RegExp _arabicLetters = RegExp(r'[؀-ۿݐ-ݿ]');
  static final RegExp _digitsOnly = RegExp(r'^[0-9]+$');

  /// The name as it is stored and sent: trimmed and lower-cased.
  static String tidySignInName(String input) => input.trim().toLowerCase();

  static ValidationFailure? signInName(String input) {
    if (_arabicLetters.hasMatch(input)) {
      return _f(AuthFields.signInName, 'auth.validation.keyboard_language');
    }
    if (!_signInName.hasMatch(tidySignInName(input))) {
      return _f(AuthFields.signInName, 'auth.validation.sign_in_name_invalid');
    }
    return null;
  }

  /// A new password chosen by an Owner or by the member.
  static ValidationFailure? newPassword(String input, {required String signInName}) {
    if (input.length < passwordMin) {
      return _f(AuthFields.password, 'auth.validation.password_too_short');
    }
    if (input.length > passwordMax) {
      return _f(AuthFields.password, 'auth.validation.password_too_long');
    }
    if (input.toLowerCase() == tidySignInName(signInName)) {
      return _f(AuthFields.password, 'auth.validation.password_same_as_name');
    }
    if (commonPasswords.contains(input.toLowerCase())) {
      return _f(AuthFields.password, AuthStrings.validationPasswordLeaked);
    }
    return null;
  }

  /// The shortest new PIN for [m]: 6 digits for whoever approves requests (review D item 9), else 4.
  static int pinMinFor(CurrentMember m) => m.can(Permission.adminApproveRequests) ? pinMax : pinMin;

  /// Whether [m] unlocked with a PIN shorter than the one they would choose today (ask them to change it).
  static bool pinTooShortFor(CurrentMember m, String typed) => typed.length < pinMinFor(m);

  /// A PIN typed twice: 4 (or [minLength]) to 6 digits, equal, and not trivially simple.
  static ValidationFailure? pin(String pin, String confirm, {int minLength = pinMin}) {
    if (pin.length > pinMax || !_digitsOnly.hasMatch(pin)) {
      return _f(AuthFields.pin, 'auth.validation.pin_length');
    }
    if (pin.length < minLength) {
      return _f(
        AuthFields.pin,
        minLength >= pinMax ? 'auth.validation.pin_six' : 'auth.validation.pin_length',
      );
    }
    if (pin != confirm) {
      return _f(AuthFields.pinConfirm, 'auth.validation.pin_mismatch');
    }
    if (isTrivialPin(pin)) {
      return _f(AuthFields.pin, 'auth.validation.pin_too_simple');
    }
    return null;
  }

  /// All digits the same, or each digit one more (or one less) than the one before.
  static bool isTrivialPin(String pin) {
    final List<int> d = pin.codeUnits.map((int c) => c - 0x30).toList();
    final bool same = d.every((int x) => x == d.first);
    bool up = true;
    bool down = true;
    for (int i = 1; i < d.length; i++) {
      up = up && d[i] == d[i - 1] + 1;
      down = down && d[i] == d[i - 1] - 1;
    }
    return same || up || down;
  }

  static ValidationFailure? pcName(String input) {
    final int n = input.trim().length;
    if (n < pcNameMin || n > pcNameMax) {
      return _f(AuthFields.pcName, 'devices.validation.name_length');
    }
    return null;
  }

  static ValidationFailure? displayName(String input) {
    final int n = input.trim().length;
    if (n < displayNameMin || n > displayNameMax) {
      return _f(AuthFields.displayName, 'staff.validation.name_length');
    }
    return null;
  }

  static ValidationFailure? idleMinutes(int? minutes) {
    if (minutes == null || minutes < idleMinutesMin || minutes > idleMinutesMax) {
      return _f(AuthFields.idleMinutes, 'settings.validation.idle_minutes_range');
    }
    return null;
  }

  /// A reason for disabling an account or discarding a change.
  static ValidationFailure? reason(String input) {
    final int n = input.trim().length;
    if (n == 0 || n > reasonMax) {
      return _f(AuthFields.reason, 'common.validation.reason_required');
    }
    return null;
  }

  static ValidationFailure _f(String field, String key) =>
      ValidationFailure(field: field, messageKey: key);
}
