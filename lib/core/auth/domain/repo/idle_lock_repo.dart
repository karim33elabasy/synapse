import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';

abstract class IdleLockRepo {
  /// The clinic's idle lock time in minutes, live: the synced organization setting, or the
  /// default (5) while none has arrived. The last value received is kept while offline.
  Stream<Either<Failure, int>> watchIdleLockMinutes();
}
