import 'package:dartz/dartz.dart';
import 'package:synapse/core/app_gate/domain/app_gate_repository.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';
import 'package:synapse/core/app_gate/domain/install_source.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// This PC's clinic and device, when it is registered.
typedef GateRegistration = ({String deviceId, String orgId});

/// The lease was received but is not good for this PC (signature, device or clinic).
class LeaseRefusedFailure extends Failure {
  const LeaseRefusedFailure()
    : super(errorMessage: 'lease_refused', messageKey: 'app_gate.errors.lease');
}

/// Asks the server for a new signed lease and keeps it when its signature, PC and clinic are right. Called on every
/// connection and by "Try again" on the lock screen.
class RefreshAppLeaseUsecase extends MainUsecase<AppLease, NoParams> {
  const RefreshAppLeaseUsecase({
    required this.repo,
    required this.verifier,
    required this.registration,
    required this.version,
    required this.platform,
    this.probe,
    this.lastLease,
    this.now = DateTime.now,
    this.nonceOf,
  });

  final AppGateRepository repo;
  final LeaseVerifier verifier;

  /// Reads where this copy came from (sent with the request; null in tests that do not care).
  final InstallSourceProbe? probe;

  /// The lease held now: whether the server asked for a Play Integrity token.
  final AppLease? Function()? lastLease;
  final DateTime Function() now;

  /// The Play Integrity nonce of a PC (see `InstallSourceProbeImpl.integrityNonce`).
  final String Function(String deviceId, DateTime at)? nonceOf;
  final GateRegistration? Function() registration;
  final String version;
  final String platform;

  @override
  Future<Either<Failure, AppLease>> call({required NoParams params}) async {
    final GateRegistration? reg = registration();
    if (reg == null) {
      return const Left<Failure, AppLease>(NotFoundFailure());
    }
    final bool integrity = lastLease?.call()?.playIntegrity ?? false;
    final InstallEvidence install =
        await probe?.read(nonce: integrity ? nonceOf?.call(reg.deviceId, now()) : null) ??
        InstallEvidence.unknown;
    final Either<Failure, String> fetched = await repo.fetchLease(
      deviceId: reg.deviceId,
      version: version,
      platform: platform,
      install: install,
    );
    return fetched.fold(Left<Failure, AppLease>.new, (String raw) async {
      final AppLease? lease = await verifier.verify(raw);
      if (lease == null || lease.deviceId != reg.deviceId || lease.orgId != reg.orgId) {
        return const Left<Failure, AppLease>(LeaseRefusedFailure());
      }
      final Either<Failure, Unit> saved = await repo.writeLease(raw);
      return saved.map((Unit _) => lease);
    });
  }
}

/// Hides a notice: the update notice for one version for the rest of the day, the offline notice for the day.
class DismissGateNoticeUsecase extends MainUsecase<Unit, ({String name, String value})> {
  const DismissGateNoticeUsecase({required this.repo});

  final AppGateRepository repo;

  @override
  Future<Either<Failure, Unit>> call({required ({String name, String value}) params}) =>
      repo.writeMark(params.name, params.value);
}
