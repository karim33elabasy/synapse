import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/patients/data/datasources/main_merge_datasource.dart';
import 'package:synapse/features/patients/domain/entities/merge_preview.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';
import 'package:synapse/features/patients/domain/repo/merge_repo.dart';

class MergeRepoImpl with RepoExecutor implements MergeRepo {
  const MergeRepoImpl({required this.datasource});

  final MainMergeDatasource datasource;

  @override
  Future<Either<Failure, MergePreview>> preview({required String a, required String b}) =>
      execute(() => datasource.preview(a: a, b: b));

  @override
  Future<Either<Failure, Unit>> merge({required MergeRequest request}) => execute(() async {
    await datasource.merge(request: request);
    return unit;
  });
}
