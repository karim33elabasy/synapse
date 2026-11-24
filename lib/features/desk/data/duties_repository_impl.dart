import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/data/local_duties_datasource.dart';
import 'package:synapse/features/desk/domain/duties.dart';
import 'package:synapse/features/desk/domain/duties_repository.dart';

class DutiesRepositoryImpl with RepoExecutor implements DutiesRepository {
  const DutiesRepositoryImpl(this.local);

  final LocalDutiesDatasource local;

  @override
  Stream<Either<Failure, DeskDuties>> watch({
    required String branchId,
    required String memberId,
    required DateTime day,
  }) => executeStream<DeskDuties>(
    () => local.watch(branchId: branchId, memberId: memberId, day: day),
  );

  @override
  Future<Either<Failure, Unit>> recordCall({
    required AppointmentEntity appointment,
    required String ruleKey,
    required String outcome,
    String? note,
  }) => execute<Unit>(() async {
    await local.recordCall(
      appointment: appointment,
      ruleKey: ruleKey,
      outcome: outcome,
      note: note,
    );
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> recordMessageOutcome({required MessageOutcomeParams params}) =>
      execute<Unit>(() async {
        await local.recordMessageOutcome(
          contactId: params.contactId,
          task: params.task,
          outcome: params.outcome.value,
          note: params.note,
          conversationId: params.conversationId,
          flowTaskId: params.flowTaskId,
        );
        return unit;
      });
}
