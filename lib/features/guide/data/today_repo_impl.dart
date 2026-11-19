import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/guide/data/local_today_datasource.dart';
import 'package:synapse/features/guide/domain/today_entities.dart';
import 'package:synapse/features/guide/domain/today_repo.dart';

class TodayRepoImpl with RepoExecutor implements TodayRepo {
  const TodayRepoImpl({required this.datasource});

  final LocalTodayDatasource datasource;

  @override
  Stream<Either<Failure, TodayData>> watchToday() => executeStream(datasource.watch);
}
