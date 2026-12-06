import 'package:dartz/dartz.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/app_gate/domain/install_source.dart';
import 'package:synapse/core/failure/failure.dart';

/// Checks a lease's Ed25519 signature with the public keys built into the app, then reads it. Null when the
/// signature, the key id or the payload is wrong.
abstract interface class LeaseVerifier {
  Future<AppLease?> verify(String raw);
}

/// Where the gate keeps its notes (on this PC, in the encrypted database) and how it asks the server for a lease.
abstract interface class AppGateRepository {
  /// The last lease as received (signature not yet checked).
  Future<Either<Failure, String?>> readLease();
  Future<Either<Failure, Unit>> writeLease(String raw);

  Future<Either<Failure, BlockedBuild?>> readBlocked();
  Future<Either<Failure, Unit>> writeBlocked(BlockedBuild? blocked);

  /// A dismissed notice: `update` (value `<version>|<day>`) or `offline` (value `<day>`).
  Future<Either<Failure, String?>> readMark(String name);
  Future<Either<Failure, Unit>> writeMark(String name, String value);

  /// Emits when any gate note changes, in this window or in another copy of the app on this PC.
  Stream<Either<Failure, Unit>> watchChanges();

  /// A new lease from the server (needs the internet and a member's session on this PC).
  Future<Either<Failure, String>> fetchLease({
    required String deviceId,
    required String version,
    required String platform,
    InstallEvidence install = InstallEvidence.unknown,
  });
}
