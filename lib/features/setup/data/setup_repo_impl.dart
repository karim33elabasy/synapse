import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/setup/data/setup_datasource.dart';
import 'package:synapse/features/setup/domain/setup_repo.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

class SetupRepoImpl with RepoExecutor implements SetupRepo {
  const SetupRepoImpl({required this.datasource});

  final LocalSetupDatasource datasource;

  @override
  Stream<Either<Failure, SetupStatus>> watch() => executeStream(datasource.watch);

  @override
  Future<Either<Failure, Unit>> setDismissed(bool dismissed) => execute(() async {
    await datasource.setDismissed(dismissed);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> setPage(SetupPage page) => execute(() async {
    await datasource.setPage(page);
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> confirm(SetupStep step) => execute(() async {
    await datasource.confirm(step);
    return unit;
  });
}
