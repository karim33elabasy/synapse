import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/today/domain/entities/today_entities.dart';
import 'package:synapse/features/today/domain/repo/today_repo.dart';

class WatchTodayScreenUsecase extends StreamUsecase<TodayData, NoParams> {
  const WatchTodayScreenUsecase({required this.repo});
  final TodayRepo repo;

  @override
  Stream<Either<Failure, TodayData>> call({required NoParams params}) => repo.watchToday();
}

/// The colleague's steps already done or skipped on this PC.
class WatchTickedStepsUsecase extends StreamUsecase<Set<String>, NoParams> {
  const WatchTickedStepsUsecase({required this.repo});
  final TodayRepo repo;

  @override
  Stream<Either<Failure, Set<String>>> call({required NoParams params}) => repo.watchSteps();
}

class TickStepUsecase extends MainUsecase<void, ({String id, bool skipped})> {
  const TickStepUsecase({required this.repo});
  final TodayRepo repo;

  @override
  Future<Either<Failure, void>> call({required ({String id, bool skipped}) params}) =>
      repo.markStep(params.id, params.skipped ? 'skipped' : 'done');
}
