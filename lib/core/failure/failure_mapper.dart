import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, AuthRetryableFetchException, FunctionException, PostgrestException;
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/files/clinic_storage.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/safe_code.dart';

/// The single table from exceptions to [Failure]s.
///
/// No server message ever reaches a screen: only a short code is read, and each code maps
/// to a translated key. Patient data and credentials never reach logs.
abstract class FailureMapper {
  static Failure map(Object error, StackTrace trace) {
    if (error is Failure) {
      return error;
    }
    if (error is StorageLockedException) {
      return const StorageLockedFailure();
    }
    if (error is LicenceReadOnlyException) {
      return const LicenceReadOnlyFailure();
    }
    if (error is ClockWrongException) {
      return const ClockWrongFailure();
    }
    if (error is NotFoundException) {
      return const NotFoundFailure();
    }
    if (error is AccountDisabledException) {
      return const AccountDisabledFailure();
    }
    if (error is NoActiveMemberException) {
      return const NotAllowedFailure();
    }
    if (error is NeedsInternetException ||
        error is TimeoutException ||
        error is SocketException ||
        error is HttpException) {
      return const NeedsInternetFailure();
    }
    if (error is ServerCodeException) {
      return fromServerCode(error.code);
    }
    if (error is ClinicStorageException) {
      // The clinic's files on R2: a full storage has its own message; the rest are the usual codes.
      if (error.isQuota) {
        return const Failure(errorMessage: 'quota', messageKey: 'settings.storage.full');
      }
      return error.isOffline ? const NeedsInternetFailure() : fromServerCode(error.code);
    }
    if (error is AuthException) {
      return _fromAuth(error);
    }
    if (error is FunctionException) {
      return _fromFunction(error);
    }
    if (error is PostgrestException) {
      return fromServerCode(error.message.trim());
    }
    // Only the type is kept: an exception message could contain patient data.
    final String type = error is AppException ? error.type : error.runtimeType.toString();
    AppLogger.error('failure: $type');
    if (error is StorageException) {
      return StorageFailure(errorMessage: type);
    }
    return Failure(errorMessage: type, messageKey: 'errors.generic');
  }

  /// Maps a short server code (from `P0001` messages or the `staff-admin` body).
  static Failure fromServerCode(String code) {
    switch (code) {
      case 'not_allowed':
        return const NotAllowedFailure();
      // Readiness D2: deciding a "To review" entry.
      case 'own_operation':
        return const Failure(
          errorMessage: 'own_operation',
          messageKey: BillingStrings.reviewOwnOperation,
        );
      case 'hold_pending':
        return const Failure(
          errorMessage: 'hold_pending',
          messageKey: BillingStrings.reviewHoldPending,
        );
      case 'depends_on_held':
        return const Failure(
          errorMessage: 'depends_on_held',
          messageKey: BillingStrings.reviewDependsOnHeld,
        );
      case 'release_failed':
        return const Failure(
          errorMessage: 'release_failed',
          messageKey: BillingStrings.reviewReleaseFailed,
        );
      case 'licence_read_only':
        return const LicenceReadOnlyFailure();
      case 'currency_locked':
        return const CurrencyLockedFailure();
      case 'last_owner':
        return const LastOwnerFailure();
      case 'this_device':
        return const Failure(errorMessage: 'this_device', messageKey: 'devices.manage.not_this_pc');
      case 'wrong_credentials':
        return const WrongCredentialsFailure();
      case 'account_disabled':
        return const AccountDisabledFailure();
      case 'doctor_already_linked':
        return const Failure(
          errorMessage: 'doctor_already_linked',
          messageKey: 'staff.errors.doctor_linked',
        );
      case 'name_taken':
        return const ValidationFailure(field: 'name', messageKey: 'roles.err_name_taken');
      case 'limits_invalid':
        return const ValidationFailure(field: 'limits', messageKey: 'roles.err_approve_limit');
      case 'unknown_permission':
      case 'missing_dependency':
        return const ValidationFailure(field: 'permissions', messageKey: 'roles.err_generic');
      case 'owner_role_locked':
        return const Failure(
          errorMessage: 'owner_role_locked',
          messageKey: 'roles.err_owner_locked',
        );
      case 'role_in_use':
        return const Failure(errorMessage: 'role_in_use', messageKey: 'roles.err_role_in_use');
      case 'sign_in_name_taken':
        return const SignInNameTakenFailure();
      case 'sign_in_name_invalid':
        return const ValidationFailure(
          field: 'signInName',
          messageKey: 'auth.validation.sign_in_name_invalid',
        );
      case 'password_invalid':
        return const ValidationFailure(
          field: 'password',
          messageKey: 'auth.validation.password_invalid',
        );
      case 'visit_has_invoice':
        return const Failure(
          errorMessage: 'visit_has_invoice',
          messageKey: BillingStrings.errorsVisitHasInvoice,
        );
      case 'unlink_unavailable':
        return const Failure(
          errorMessage: 'unlink_unavailable',
          messageKey: PatientsStrings.leadFoldUnavailable,
        );
      case 'password_leaked':
        return const ValidationFailure(
          field: 'password',
          messageKey: AuthStrings.validationPasswordLeaked,
        );
      case 'reason_required':
        return const ValidationFailure(
          field: 'reason',
          messageKey: 'common.validation.reason_required',
        );
      case 'name_invalid':
        return const ValidationFailure(field: 'name', messageKey: 'devices.validation.name_length');
      case 'idle_minutes_range':
      case 'out_of_range':
        return const ValidationFailure(
          field: 'minutes',
          messageKey: 'settings.validation.idle_minutes_range',
        );
      case 'forbidden':
        return const Failure(errorMessage: 'forbidden', messageKey: ErrorStrings.errorForbidden);
      case 'out_of_scope':
        return const Failure(
          errorMessage: 'out_of_scope',
          messageKey: ErrorStrings.errorOutOfScope,
        );
      case 'bad_key':
        return const Failure(errorMessage: 'bad_key', messageKey: ErrorStrings.errorBadKey);
      case 'bad_value':
        return const Failure(errorMessage: 'bad_value', messageKey: ErrorStrings.errorBadValue);
      case 'bad_scope':
        return const Failure(errorMessage: 'bad_scope', messageKey: ErrorStrings.errorBadScope);
      case 'overbook_forbidden':
        return const Failure(
          errorMessage: 'overbook_forbidden',
          messageKey: ErrorStrings.errorOverbookForbidden,
        );
      case 'overbook_off':
        return const Failure(
          errorMessage: 'overbook_off',
          messageKey: ErrorStrings.errorOverbookOff,
        );
      case 'immutable_field':
        return const Failure(
          errorMessage: 'immutable_field',
          messageKey: ErrorStrings.errorImmutableField,
        );
      case 'stale_transition':
        return const Failure(
          errorMessage: 'stale_transition',
          messageKey: ErrorStrings.errorStaleTransition,
        );
      case 'not_your_room':
        return const Failure(
          errorMessage: 'not_your_room',
          messageKey: ErrorStrings.errorNotYourRoom,
        );
      case 'branch_not_found':
      case 'member_not_found':
      case 'role_not_found':
        return const NotFoundFailure();
    }
    AppLogger.error('failure: server code ${safeServerCode(code)}');
    return const Failure(errorMessage: 'server_code', messageKey: 'errors.generic');
  }

  static Failure _fromAuth(AuthException e) {
    final String code = (e.code ?? '').toLowerCase();
    if (e is AuthRetryableFetchException) {
      return const NeedsInternetFailure();
    }
    if (code == 'user_banned') {
      return const AccountDisabledFailure();
    }
    if (code == 'invalid_credentials' || code == 'user_not_found' || e.statusCode == '400') {
      return const WrongCredentialsFailure();
    }
    AppLogger.error('failure: AuthException ${e.statusCode} $code');
    return const Failure(errorMessage: 'auth_exception', messageKey: 'errors.generic');
  }

  static Failure _fromFunction(FunctionException e) {
    final Object? details = e.details;
    if (details is Map && details['code'] == 'sign_in_throttled') {
      return SignInThrottledFailure(
        seconds: (details['retry_after_s'] as num?)?.toInt() ?? 60,
        locked: details['locked'] == true,
      );
    }
    if (details is Map && details['code'] is String) {
      return fromServerCode(details['code'] as String);
    }
    if (e.status == 401 || e.status == 403) {
      return const NotAllowedFailure();
    }
    AppLogger.error('failure: FunctionException ${e.status}');
    return const Failure(errorMessage: 'function_exception', messageKey: 'errors.generic');
  }
}
