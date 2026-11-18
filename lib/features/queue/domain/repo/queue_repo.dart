import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';
import 'package:synapse/features/queue/domain/rules/step_history.dart';

abstract class QueueRepo {
  Stream<Either<Failure, List<AppointmentEntity>>> watchArrivals(String branchId, DateTime day);

  Stream<Either<Failure, List<TicketEntity>>> watchQueue(String branchId, DateTime day);

  Stream<Either<Failure, List<QueueMoveEntity>>> watchMoves(String branchId, DateTime day);

  Future<Either<Failure, Unit>> reconcile();

  /// Closes tickets left open on past days; how many were closed.
  Future<Either<Failure, int>> closePastDays();

  Future<Either<Failure, TicketEntity>> arrive(ArriveParams params);

  Future<Either<Failure, TicketEntity>> addWalkIn(WalkInParams params);

  Future<Either<Failure, Unit>> undoArrival(TicketActionParams params);

  Future<Either<Failure, TicketEntity>> callNext(CallNextParams params);

  Future<Either<Failure, Unit>> setStage(StageParams params);

  Future<Either<Failure, Unit>> move(MoveParams params);

  Future<Either<Failure, Unit>> setUrgent(UrgentParams params);

  /// "Next in" / "Send in" / "Out" as one plan, through the room writer the Desk uses too.
  Future<Either<Failure, NextInResult>> applyRoomPlan(NextInPlan plan);

  Future<Either<Failure, NextInResult>> markOut(String doctorId, String ticketId);

  Future<Either<Failure, NextInResult>> markLeft(String ticketId);

  /// Reverses a room change within 5 seconds; false when it is too late or it changed again.
  Future<Either<Failure, bool>> undoRoom(String token);

  /// "Not here ✗": the called patient goes back in the line (or is marked left) and the next one
  /// is called, in one transaction. [Changed] when the patient is no longer called.
  Future<Either<Failure, NextInResult>> notHere(NotHereParams params);

  /// The last step done on [ticketId] today; Right(null) when there is none.
  Future<Either<Failure, LastStep?>> lastStep(String ticketId);

  /// "Undo last step", any time today: the ticket goes back as it was before the step, in its
  /// original place. Audited. [StepChangedFailure] when the step is no longer the last one.
  Future<Either<Failure, LastStep>> undoLastStep(UndoStepParams params);
}
