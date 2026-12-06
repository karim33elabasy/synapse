import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/support/domain/support_info.dart';

/// The Synapse team's support and contact details, read from the last synced copy (works offline).
abstract class SupportRepo {
  /// The support details, live; [SupportInfo.empty] while nothing is set or synced yet.
  Stream<Either<Failure, SupportInfo>> watchSupport();
}
