import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/core/support/domain/support_info.dart';
import 'package:synapse/features/support/data/datasources/local_support_datasource.dart';
import 'package:synapse/features/support/domain/repo/support_repo.dart';

class SupportRepoImpl with RepoExecutor implements SupportRepo {
  const SupportRepoImpl({required this.local});

  final LocalSupportDatasource local;

  @override
  Stream<Either<Failure, SupportInfo>> watchSupport() => executeStream(local.watchSupport);
}
