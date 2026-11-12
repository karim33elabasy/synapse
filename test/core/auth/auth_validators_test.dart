import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/data/auth_constants.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';

String? _key(Object? failure) => failure == null ? null : (failure as dynamic).messageKey as String;

void main() {
  group('sign-in name', () {
    final Map<String, String?> cases = <String, String?>{
      'karim': null,
      'KARIM': null,
      '  mona.sa-1 ': null,
      'abc': null,
      'ab': 'auth.validation.sign_in_name_invalid',
      '1abc': 'auth.validation.sign_in_name_invalid',
      'a b c': 'auth.validation.sign_in_name_invalid',
      'a_b_c': 'auth.validation.sign_in_name_invalid',
      '': 'auth.validation.sign_in_name_invalid',
      'a' * 33: 'auth.validation.sign_in_name_invalid',
      'a' * 32: null,
      'كريم': 'auth.validation.keyboard_language',
      'mona٢': 'auth.validation.keyboard_language',
    };
    cases.forEach((String input, String? expected) {
      test('"$input" -> ${expected ?? 'ok'}', () {
        expect(_key(AuthValidators.signInName(input)), expected);
      });
    });
    test('typed upper case is lowered and trimmed', () {
      expect(AuthValidators.tidySignInName('  KariM '), 'karim');
      expect(AuthConstants.emailForSignInName('  KariM '), 'karim@staff.synapse.invalid');
    });
  });

  group('password', () {
    test('too short, too long, same as the name, fine', () {
      expect(
        _key(AuthValidators.newPassword('1234567', signInName: 'mona')),
        'auth.validation.password_too_short',
      );
      expect(
        _key(AuthValidators.newPassword('a' * 73, signInName: 'mona')),
        'auth.validation.password_too_long',
      );
      expect(
        _key(AuthValidators.newPassword('monamona', signInName: 'MonaMona')),
        'auth.validation.password_same_as_name',
      );
      expect(AuthValidators.newPassword('a' * 72, signInName: 'mona'), isNull);
      expect(AuthValidators.newPassword('correct horse', signInName: 'mona'), isNull);
    });
  });

  group('PIN', () {
    final Map<String, String?> refused = <String, String?>{
      '0000': 'auth.validation.pin_too_simple',
      '1234': 'auth.validation.pin_too_simple',
      '9876': 'auth.validation.pin_too_simple',
      '111111': 'auth.validation.pin_too_simple',
      '123456': 'auth.validation.pin_too_simple',
      '654321': 'auth.validation.pin_too_simple',
      '123': 'auth.validation.pin_length',
      '1234567': 'auth.validation.pin_length',
      '12a4': 'auth.validation.pin_length',
      '': 'auth.validation.pin_length',
    };
    refused.forEach((String pin, String? key) {
      test('"$pin" -> $key', () => expect(_key(AuthValidators.pin(pin, pin)), key));
    });
    for (final String ok in <String>['2580', '1357', '102938', '7890', '3412']) {
      test('"$ok" is accepted', () => expect(AuthValidators.pin(ok, ok), isNull));
    }
    test('a mismatch is reported on the confirmation', () {
      expect(_key(AuthValidators.pin('2580', '2581')), 'auth.validation.pin_mismatch');
    });
  });

  test('PC name, display name, idle minutes and reasons', () {
    expect(AuthValidators.pcName('Reception 1'), isNull);
    expect(_key(AuthValidators.pcName('a')), 'devices.validation.name_length');
    expect(_key(AuthValidators.pcName('a' * 41)), 'devices.validation.name_length');
    expect(AuthValidators.displayName('Mona'), isNull);
    expect(_key(AuthValidators.displayName(' a ')), 'staff.validation.name_length');
    expect(AuthValidators.idleMinutes(1), isNull);
    expect(AuthValidators.idleMinutes(30), isNull);
    expect(_key(AuthValidators.idleMinutes(0)), 'settings.validation.idle_minutes_range');
    expect(_key(AuthValidators.idleMinutes(31)), 'settings.validation.idle_minutes_range');
    expect(_key(AuthValidators.idleMinutes(null)), 'settings.validation.idle_minutes_range');
    expect(AuthValidators.reason('left the clinic'), isNull);
    expect(_key(AuthValidators.reason('   ')), 'common.validation.reason_required');
    expect(_key(AuthValidators.reason('a' * 201)), 'common.validation.reason_required');
  });
}
