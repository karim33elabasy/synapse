import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';

abstract class QueueRepo {
  Stream<Either<Failure, List<AppointmentEntity>>> watchArrivals(String branchId, DateTime day);

  Stream<Either<Failure, List<TicketEntity>>> watchQueue(String branchId, DateTime day);

  Stream<Either<Failure, List<QueueMoveEntity>>> watchMoves(String branchId, DateTime day);

  Future<Either<Failure, Unit>> reconcile();

  Future<Either<Failure, TicketEntity>> arrive(ArriveParams params);

  Future<Either<Failure, TicketEntity>> addWalkIn(WalkInParams params);

  Future<Either<Failure, Unit>> undoArrival(TicketActionParams params);

  Future<Either<Failure, TicketEntity>> callNext(CallNextParams params);

  Future<Either<Failure, Unit>> setStage(StageParams params);

  Future<Either<Failure, Unit>> move(MoveParams params);

  Future<Either<Failure, Unit>> setUrgent(UrgentParams params);
}
