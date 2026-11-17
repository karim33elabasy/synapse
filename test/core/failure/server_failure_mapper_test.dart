import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, AuthRetryableFetchException, FunctionException, PostgrestException;
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';
import 'package:synapse/core/strings/error_strings.dart';

Failure _map(Object e) => FailureMapper.map(e, StackTrace.empty);

void main() {
  group('connection problems become NeedsInternetFailure', () {
    test('timeout', () => expect(_map(TimeoutException('x')), isA<NeedsInternetFailure>()));
    test('socket', () => expect(_map(const SocketException('x')), isA<NeedsInternetFailure>()));
    test(
      'retryable auth fetch',
      () => expect(_map(AuthRetryableFetchException(message: 'x')), isA<NeedsInternetFailure>()),
    );
    test(
      'explicit',
      () => expect(_map(const NeedsInternetException()), isA<NeedsInternetFailure>()),
    );
  });

  group('auth errors', () {
    test('invalid credentials', () {
      expect(
        _map(const AuthException('Invalid login credentials', code: 'invalid_credentials')),
        isA<WrongCredentialsFailure>(),
      );
    });
    test('banned user is a disabled account', () {
      expect(
        _map(const AuthException('User is banned', code: 'user_banned')),
        isA<AccountDisabledFailure>(),
      );
    });
    test('anything else is generic', () {
      final Failure f = _map(const AuthException('weird', code: 'something_else'));
      expect(f.messageKey, 'errors.generic');
    });
  });

  group('server codes', () {
    final Map<String, Type> table = <String, Type>{
      'not_allowed': NotAllowedFailure,
      'last_owner': LastOwnerFailure,
      'sign_in_name_taken': SignInNameTakenFailure,
      'sign_in_name_invalid': ValidationFailure,
      'password_invalid': ValidationFailure,
      'reason_required': ValidationFailure,
      'name_invalid': ValidationFailure,
      'out_of_range': ValidationFailure,
      'branch_not_found': NotFoundFailure,
      'member_not_found': NotFoundFailure,
      'role_not_found': NotFoundFailure,
    };
    table.forEach((String code, Type type) {
      test('$code through a Postgres error', () {
        expect(_map(PostgrestException(message: code, code: 'P0001')).runtimeType, type);
      });
      test('$code through the Edge Function body', () {
        expect(
          _map(
            FunctionException(status: 400, details: <String, Object?>{'code': code}),
          ).runtimeType,
          type,
        );
      });
    });

    test('booking policy codes keep their own message', () {
      const Map<String, String> keys = <String, String>{
        'out_of_scope': ErrorStrings.errorOutOfScope,
        'bad_scope': ErrorStrings.errorBadScope,
        'overbook_forbidden': ErrorStrings.errorOverbookForbidden,
      };
      keys.forEach((String code, String key) {
        expect(_map(PostgrestException(message: code, code: 'P0001')).messageKey, key);
      });
    });

    test('a function 401 or 403 without a code is not allowed', () {
      expect(_map(const FunctionException(status: 401)), isA<NotAllowedFailure>());
      expect(_map(const FunctionException(status: 403)), isA<NotAllowedFailure>());
    });

    test('an unknown code never shows the server message', () {
      final Failure f = _map(
        const PostgrestException(message: 'secret table name leaked', code: '42P01'),
      );
      expect(f.messageKey, 'errors.generic');
      expect(f.errorMessage, isNot(contains('secret')));
      expect(f.toString(), isNot(contains('secret')));
    });
  });

  test('NoActiveMemberException is not allowed', () {
    expect(_map(const NoActiveMemberException()), isA<NotAllowedFailure>());
  });

  test('new failures carry their counts in equality', () {
    expect(const WrongPinFailure(triesLeft: 3), isNot(const WrongPinFailure(triesLeft: 2)));
    expect(const WaitingChangesFailure(count: 4), const WaitingChangesFailure(count: 4));
  });
}
