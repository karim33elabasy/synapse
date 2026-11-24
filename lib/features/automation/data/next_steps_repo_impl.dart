import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/automation/data/local_next_steps_datasource.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';
import 'package:synapse/features/automation/domain/repo/next_steps_repo.dart';

class NextStepsRepoImpl with RepoExecutor implements NextStepsRepo {
  const NextStepsRepoImpl({required this.local});

  final LocalNextStepsDatasource local;

  @override
  Stream<Either<Failure, List<NextStepRow>>> watch({required int days}) =>
      executeStream(() => local.watch(days));
}
