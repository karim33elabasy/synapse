import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/repo/queue_repo.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';
import 'package:synapse/features/queue/domain/rules/step_history.dart';

class QueueRepoImpl with RepoExecutor implements QueueRepo {
  const QueueRepoImpl({required this.datasource});

  final LocalQueueDatasource datasource;

  Future<Either<Failure, Unit>> _unit(Future<void> Function() f) => execute(() async {
    await f();
    return unit;
  });

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> watchArrivals(String branchId, DateTime day) =>
      executeStream(() => datasource.watchArrivals(branchId, day));

  @override
  Stream<Either<Failure, List<TicketEntity>>> watchQueue(String branchId, DateTime day) =>
      executeStream(() => datasource.watchQueue(branchId, day));

  @override
  Stream<Either<Failure, List<QueueMoveEntity>>> watchMoves(String branchId, DateTime day) =>
      executeStream(() => datasource.watchMoves(branchId, day));

  @override
  Future<Either<Failure, Unit>> reconcile() => _unit(datasource.reconcile);

  @override
  Future<Either<Failure, int>> closePastDays() => execute(datasource.closePastDays);

  @override
  Future<Either<Failure, TicketEntity>> arrive(ArriveParams params) =>
      execute(() => datasource.arrive(params));

  @override
  Future<Either<Failure, TicketEntity>> addWalkIn(WalkInParams params) =>
      execute(() => datasource.addWalkIn(params));

  @override
  Future<Either<Failure, Unit>> undoArrival(TicketActionParams params) =>
      _unit(() => datasource.undoArrival(params));

  @override
  Future<Either<Failure, TicketEntity>> callNext(CallNextParams params) =>
      execute(() => datasource.callNext(params));

  @override
  Future<Either<Failure, Unit>> setStage(StageParams params) =>
      _unit(() => datasource.setStage(params));

  @override
  Future<Either<Failure, Unit>> move(MoveParams params) => _unit(() => datasource.move(params));

  @override
  Future<Either<Failure, Unit>> setUrgent(UrgentParams params) =>
      _unit(() => datasource.setUrgent(params));

  @override
  Future<Either<Failure, NextInResult>> applyRoomPlan(NextInPlan plan) =>
      execute(() => datasource.applyRoomPlan(plan));

  @override
  Future<Either<Failure, NextInResult>> markOut(String doctorId, String ticketId) =>
      execute(() => datasource.markOut(doctorId, ticketId));

  @override
  Future<Either<Failure, NextInResult>> markLeft(String ticketId) =>
      execute(() => datasource.markLeft(ticketId));

  @override
  Future<Either<Failure, bool>> undoRoom(String token) => execute(() => datasource.undoRoom(token));

  @override
  Future<Either<Failure, NextInResult>> notHere(NotHereParams params) =>
      execute(() => datasource.notHere(params));

  @override
  Future<Either<Failure, LastStep?>> lastStep(String ticketId) =>
      execute(() => datasource.lastStepOf(ticketId));

  @override
  Future<Either<Failure, LastStep>> undoLastStep(UndoStepParams params) =>
      execute(() => datasource.undoLastStep(params));
}
