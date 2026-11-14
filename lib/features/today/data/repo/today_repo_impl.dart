import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/today/data/datasources/local_today_datasource.dart';
import 'package:synapse/features/today/domain/entities/today_entities.dart';
import 'package:synapse/features/today/domain/repo/today_repo.dart';

class TodayRepoImpl with RepoExecutor implements TodayRepo {
  const TodayRepoImpl({required this.datasource});

  final LocalTodayDatasource datasource;

  @override
  Stream<Either<Failure, TodayData>> watchToday() => executeStream(datasource.watch);

  @override
  Stream<Either<Failure, Set<String>>> watchSteps() => executeStream(datasource.watchSteps);

  @override
  Future<Either<Failure, void>> markStep(String id, String state) =>
      execute(() => datasource.markStep(id, state));
}
