import 'package:equatable/equatable.dart';

/// What went wrong, in a form the UI can show safely.
///
/// [errorMessage] is for logs only: exception type and ids, never patient data.
/// [messageKey] is a translation key resolved in the UI with `.tr()`.
class Failure extends Equatable {
  const Failure({
    required this.errorMessage,
    required this.messageKey,
    this.errorTrace = '',
  });

  final String errorMessage;
  final String messageKey;
  final String errorTrace;

  @override
  List<Object?> get props => <Object?>[errorMessage, messageKey];
}

/// A domain rule failed; nothing was written. The UI focuses [field].
class ValidationFailure extends Failure {
  const ValidationFailure({required this.field, required super.messageKey})
    : super(errorMessage: 'validation');

  final String field;

  @override
  List<Object?> get props => <Object?>[field, messageKey];
}

class NotFoundFailure extends Failure {
  const NotFoundFailure()
    : super(errorMessage: 'not_found', messageKey: 'errors.not_found');
}

class StorageFailure extends Failure {
  const StorageFailure({super.errorMessage = 'storage', super.errorTrace})
    : super(messageKey: 'errors.storage');
}

/// The database file exists but its key is missing or wrong. Never recreate the file.
class StorageLockedFailure extends Failure {
  const StorageLockedFailure()
    : super(
        errorMessage: 'storage_locked',
        messageKey: 'errors.storage_locked',
      );
}

/// Exceptions thrown by data sources. Repositories turn them into [Failure]s.
class AppException implements Exception {
  const AppException(this.type);

  /// Exception type only. Never put patient data here.
  final String type;

  @override
  String toString() => 'AppException($type)';
}

class StorageException extends AppException {
  const StorageException(super.type);
}

class StorageLockedException extends AppException {
  const StorageLockedException() : super('StorageLocked');
}

class NotFoundException extends AppException {
  const NotFoundException() : super('NotFound');
}
