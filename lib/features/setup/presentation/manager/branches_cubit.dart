import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/features/setup/domain/branch_entities.dart';

/// The clinic's branches, live, and the online changes to them. A change returns its failure (or
/// null) to the sheet that asked, so the sheet keeps what was typed and shows the message there.
class BranchesCubit extends StreamCubit<List<BranchInfo>> {
  BranchesCubit({required this.watchBranches, required this.manageBranch});

  final StreamUsecase<List<BranchInfo>, NoParams> watchBranches;
  final MainUsecase<String, ManageBranchParams> manageBranch;

  void watch() => listenTo(watchBranches(params: const NoParams()));

  /// Adds, edits, turns off or turns on a branch. Null when the server took it.
  Future<Failure?> manage(ManageBranchParams params) async {
    final Either<Failure, String> result = await manageBranch(params: params);
    return result.fold((Failure f) => f, (_) => null);
  }
}
