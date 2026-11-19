import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/setup_branches_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/setup/domain/branch_entities.dart';
import 'package:synapse/features/setup/domain/branch_repo.dart';
import 'package:synapse/features/setup/domain/rules/branch_rules.dart';

/// The branches with their PCs and doctors, live from the PC.
class WatchBranchesWithDevicesUsecase extends StreamUsecase<List<BranchInfo>, NoParams> {
  const WatchBranchesWithDevicesUsecase({required this.repo});

  final BranchRepo repo;

  @override
  Stream<Either<Failure, List<BranchInfo>>> call({required NoParams params}) => repo.watch();
}

/// Adds, edits, turns off or turns on a branch (online). A new or edited branch is checked first
/// with [BranchRules]; nothing is sent when it breaks a rule.
class ManageBranchUsecase extends MainUsecase<String, ManageBranchParams> {
  const ManageBranchUsecase({required this.repo});

  final BranchRepo repo;

  @override
  Future<Either<Failure, String>> call({required ManageBranchParams params}) {
    if (params.action != BranchAction.setActive) {
      final ValidationFailure? invalid = BranchRules.validate(
        name: params.name,
        code: params.code,
        phone: params.phone,
        address: params.address,
      );
      if (invalid != null) {
        return Future<Either<Failure, String>>.value(Left<Failure, String>(invalid));
      }
    } else if (params.branchId == null || params.active == null) {
      return Future<Either<Failure, String>>.value(
        const Left<Failure, String>(
          Failure(errorMessage: 'invalid_input', messageKey: SetupBranchesStrings.errGeneric),
        ),
      );
    }
    return repo.manage(params);
  }
}
