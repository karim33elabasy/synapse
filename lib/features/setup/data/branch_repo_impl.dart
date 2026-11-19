import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/setup/data/branch_local.dart';
import 'package:synapse/features/setup/data/branch_remote.dart';
import 'package:synapse/features/setup/domain/branch_entities.dart';
import 'package:synapse/features/setup/domain/branch_repo.dart';

class BranchRepoImpl with RepoExecutor implements BranchRepo {
  const BranchRepoImpl({required this.local, required this.remote, required this.identity});

  final LocalBranchDatasource local;
  final BranchRemote remote;
  final CurrentIdentity identity;

  @override
  Stream<Either<Failure, List<BranchInfo>>> watch() => executeStream<List<BranchInfo>>(local.watch);

  @override
  Future<Either<Failure, String>> manage(ManageBranchParams params) =>
      execute<String>(() => remote.manage(memberId: identity.memberId, params: params));
}
