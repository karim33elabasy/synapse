import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/setup/domain/branch_entities.dart';

/// The clinic's branches (setup page 2): read live from the PC, changed online through
/// `manage_branch`.
abstract class BranchRepo {
  /// Every branch (active first, then by name) with its PCs and the doctors who work there.
  Stream<Either<Failure, List<BranchInfo>>> watch();

  /// One `manage_branch` call with the working member's session. Returns the branch id.
  /// Offline or after 10 seconds: [NeedsInternetFailure].
  Future<Either<Failure, String>> manage(ManageBranchParams params);
}
