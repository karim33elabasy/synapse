import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/growth/data/growth_remote.dart';
import 'package:synapse/features/growth/data/local_growth_datasource.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/repo/growth_repo.dart';

class GrowthRepoImpl with RepoExecutor implements GrowthRepo {
  const GrowthRepoImpl({required this.local, required this.remote, required this.identity});

  final LocalGrowthDatasource local;
  final GrowthRemote remote;
  final CurrentIdentity identity;

  @override
  Stream<Either<Failure, GrowthSettings>> watchSettings() => executeStream(local.watchSettings);

  @override
  Future<Either<Failure, Map<String, dynamic>>> earnedOnline(
    GrowthPeriod period, {
    String? branchId,
    bool withPeople = false,
  }) => execute(
    () => remote.earned(
      memberId: identity.memberId,
      orgId: identity.orgId,
      from: period.from,
      to: period.to,
      branchId: branchId,
      withPeople: withPeople,
    ),
  );

  @override
  Future<Either<Failure, Map<String, dynamic>>> reportOnline(
    GrowthPeriod period, {
    required List<String> sections,
    String? branchId,
  }) => execute(
    () => remote.report(
      memberId: identity.memberId,
      orgId: identity.orgId,
      from: period.from,
      to: period.to,
      sections: sections,
      branchId: branchId,
    ),
  );
}
