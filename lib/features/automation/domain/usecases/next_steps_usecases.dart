import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';
import 'package:synapse/features/automation/domain/repo/next_steps_repo.dart';

/// Automation › Next steps (specs/017 US5): the report for a period of days ([NextStepsPeriod]).
class WatchNextStepsUsecase extends StreamUsecase<List<NextStepRow>, int> {
  const WatchNextStepsUsecase({required this.repo});

  final NextStepsRepo repo;

  @override
  Stream<Either<Failure, List<NextStepRow>>> call({required int params}) =>
      NextStepsPeriod.days.contains(params)
      ? repo.watch(days: params)
      : Stream<Either<Failure, List<NextStepRow>>>.value(
          const Left<Failure, List<NextStepRow>>(
            ValidationFailure(field: 'days', messageKey: AutomationStrings.nextError),
          ),
        );
}
