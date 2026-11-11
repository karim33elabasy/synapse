import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// The single table from exceptions to [Failure]s.
abstract class FailureMapper {
  static Failure map(Object error, StackTrace trace) {
    if (error is Failure) {
      return error;
    }
    if (error is StorageLockedException) {
      return const StorageLockedFailure();
    }
    if (error is NotFoundException) {
      return const NotFoundFailure();
    }
    // Only the type is kept: an exception message could contain patient data.
    final String type = error is AppException
        ? error.type
        : error.runtimeType.toString();
    AppLogger.error('failure: $type');
    if (error is StorageException) {
      return StorageFailure(errorMessage: type);
    }
    return Failure(errorMessage: type, messageKey: 'errors.generic');
  }
}
