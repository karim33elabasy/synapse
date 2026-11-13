import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/repo/queue_repo.dart';

bool _canQueue(CurrentMember? m) => m != null && m.can(Permission.queueManage);

typedef BranchDay = ({String branchId, DateTime day});

Future<Either<Failure, T>> _guard<T>(CurrentMember? m, Future<Either<Failure, T>> Function() f) =>
    _canQueue(m)
    ? f()
    : Future<Either<Failure, T>>.value(Left<Failure, T>(const NotAllowedFailure()));

class WatchArrivalsUsecase extends StreamUsecase<List<AppointmentEntity>, BranchDay> {
  const WatchArrivalsUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Stream<Either<Failure, List<AppointmentEntity>>> call({required BranchDay params}) =>
      repo.watchArrivals(params.branchId, params.day);
}

class WatchQueueUsecase extends StreamUsecase<List<TicketEntity>, BranchDay> {
  const WatchQueueUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Stream<Either<Failure, List<TicketEntity>>> call({required BranchDay params}) =>
      repo.watchQueue(params.branchId, params.day);
}

class WatchQueueMovesUsecase extends StreamUsecase<List<QueueMoveEntity>, BranchDay> {
  const WatchQueueMovesUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Stream<Either<Failure, List<QueueMoveEntity>>> call({required BranchDay params}) =>
      repo.watchMoves(params.branchId, params.day);
}

class ReconcileTicketsUsecase extends MainUsecase<Unit, NoParams> {
  const ReconcileTicketsUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required NoParams params}) => repo.reconcile();
}

class ArriveUsecase extends MainUsecase<TicketEntity, ArriveParams> {
  const ArriveUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, TicketEntity>> call({required ArriveParams params}) =>
      _guard(params.member, () => repo.arrive(params));
}

class AddWalkInUsecase extends MainUsecase<TicketEntity, WalkInParams> {
  const AddWalkInUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, TicketEntity>> call({required WalkInParams params}) =>
      _guard(params.member, () => repo.addWalkIn(params));
}

/// Only before the call (`NotCallableFailure` after), with a reason.
class UndoArrivalUsecase extends MainUsecase<Unit, TicketActionParams> {
  const UndoArrivalUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required TicketActionParams params}) => _guard(
    params.member,
    () {
      if (params.ticket.status != TicketStatus.waiting) {
        return Future<Either<Failure, Unit>>.value(const Left<Failure, Unit>(NotCallableFailure()));
      }
      if ((params.reasonCode ?? '').isEmpty) {
        return Future<Either<Failure, Unit>>.value(
          const Left<Failure, Unit>(ReasonRequiredFailure()),
        );
      }
      return repo.undoArrival(params);
    },
  );
}

class CallNextUsecase extends MainUsecase<TicketEntity, CallNextParams> {
  const CallNextUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, TicketEntity>> call({required CallNextParams params}) =>
      _guard(params.member, () => repo.callNext(params));
}

class SetTicketStageUsecase extends MainUsecase<Unit, StageParams> {
  const SetTicketStageUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required StageParams params}) =>
      _guard(params.member, () => repo.setStage(params));
}

class MoveTicketUsecase extends MainUsecase<Unit, MoveParams> {
  const MoveTicketUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required MoveParams params}) => _guard(params.member, () {
    if ((params.reasonCode ?? '').isEmpty) {
      return Future<Either<Failure, Unit>>.value(
        const Left<Failure, Unit>(ReasonRequiredFailure()),
      );
    }
    return repo.move(params);
  });
}

class SetUrgentUsecase extends MainUsecase<Unit, UrgentParams> {
  const SetUrgentUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required UrgentParams params}) => _guard(params.member, () {
    if (params.urgent && (params.reasonCode ?? '').isEmpty) {
      return Future<Either<Failure, Unit>>.value(
        const Left<Failure, Unit>(ReasonRequiredFailure()),
      );
    }
    return repo.setUrgent(params);
  });
}
