import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/usecases/combine_latest.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/repo/booking_repo.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/repo/queue_repo.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';
import 'package:synapse/features/queue/domain/rules/step_history.dart';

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

/// How many patients wait for each doctor now (doctor id → waiting or called), live.
class WatchWaitingCountsUsecase extends StreamUsecase<Map<String, int>, BranchDay> {
  const WatchWaitingCountsUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Stream<Either<Failure, Map<String, int>>> call({required BranchDay params}) => repo
      .watchQueue(params.branchId, params.day)
      .map(
        (Either<Failure, List<TicketEntity>> r) => r.map((List<TicketEntity> l) {
          final Map<String, int> out = <String, int>{};
          for (final TicketEntity t in l) {
            if (t.status == TicketStatus.waiting || t.status == TicketStatus.called) {
              out[t.doctorId] = (out[t.doctorId] ?? 0) + 1;
            }
          }
          return out;
        }),
      );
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

/// Closes tickets left open on past days (start of the Desk); how many were closed.
class ClosePastDaysUsecase extends MainUsecase<int, NoParams> {
  const ClosePastDaysUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, int>> call({required NoParams params}) => repo.closePastDays();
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

/// Only before the patient goes in (`NotCallableFailure` after), with a reason.
class UndoArrivalUsecase extends MainUsecase<Unit, TicketActionParams> {
  const UndoArrivalUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required TicketActionParams params}) => _guard(
    params.member,
    () {
      if (!QueueSteps.allowed(params.ticket.status, QueueStep.undoArrival)) {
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

/// A room change from the Queue tab: "Next in", "Send in", "Out" or "Left". The same writer and
/// the same 5-second Undo as the Desk.
class RoomStepParams {
  const RoomStepParams.plan({required this.member, required NextInPlan this.plan})
    : step = QueueStep.sendIn,
      ticket = null;

  const RoomStepParams.out({required this.member, required TicketEntity this.ticket})
    : step = QueueStep.out,
      plan = null;

  const RoomStepParams.left({required this.member, required TicketEntity this.ticket})
    : step = QueueStep.left,
      plan = null;

  final CurrentMember? member;
  final QueueStep step;
  final NextInPlan? plan;
  final TicketEntity? ticket;
}

class RoomStepUsecase extends MainUsecase<NextInResult, RoomStepParams> {
  const RoomStepUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, NextInResult>> call({required RoomStepParams params}) =>
      _guard(params.member, () {
        final TicketEntity? t = params.ticket;
        return switch (params.step) {
          QueueStep.out => repo.markOut(t!.doctorId, t.id),
          QueueStep.left => repo.markLeft(t!.id),
          _ => repo.applyRoomPlan(params.plan!),
        };
      });
}

class UndoRoomUsecase extends MainUsecase<bool, ({CurrentMember? member, String token})> {
  const UndoRoomUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, bool>> call({required ({CurrentMember? member, String token}) params}) =>
      _guard(params.member, () => repo.undoRoom(params.token));
}

/// "Not here ✗" (back after N, at the end, or left) and the next call, in one step.
class NotHereUsecase extends MainUsecase<NextInResult, NotHereParams> {
  const NotHereUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, NextInResult>> call({required NotHereParams params}) =>
      _guard(params.member, () => repo.notHere(params));
}

/// The last step done on a ticket today, for the "Undo last step" question.
class LastStepUsecase extends MainUsecase<LastStep?, String> {
  const LastStepUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, LastStep?>> call({required String params}) => repo.lastStep(params);
}

/// "Undo last step" (any time today, audited).
class UndoLastStepUsecase extends MainUsecase<LastStep, UndoStepParams> {
  const UndoLastStepUsecase({required this.repo});

  final QueueRepo repo;

  @override
  Future<Either<Failure, LastStep>> call({required UndoStepParams params}) =>
      _guard(params.member, () => repo.undoLastStep(params));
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

class DoctorBusyParams {
  const DoctorBusyParams({
    required this.doctorId,
    required this.branchId,
    required this.day,
    required this.nowMin,
  });

  final String doctorId;
  final String branchId;
  final DateTime day;
  final int nowMin;
}

/// The "how busy" line of the walk-in step (research R16): waiting, next free time, still booked.
class WatchDoctorBusyUsecase extends StreamUsecase<DoctorBusy, DoctorBusyParams> {
  const WatchDoctorBusyUsecase({
    required this.repo,
    required this.booking,
    required this.freeTimes,
    required this.settings,
  });

  final QueueRepo repo;
  final BookingRepo booking;
  final WatchFreeTimesUsecase freeTimes;
  final WatchBookingSettingsUsecase settings;

  @override
  Stream<Either<Failure, DoctorBusy>> call({required DoctorBusyParams params}) {
    return combineLatest4(
      booking.watchDoctorDay(params.doctorId, params.day),
      repo.watchQueue(params.branchId, params.day),
      freeTimes(
        params: FreeTimesParams(
          doctorId: params.doctorId,
          branchId: params.branchId,
          day: params.day,
          minutes: 0,
          notBeforeMin: params.nowMin,
        ),
      ),
      settings(params: params.doctorId),
      (
        Either<Failure, List<AppointmentEntity>> day,
        Either<Failure, List<TicketEntity>> tickets,
        Either<Failure, List<FreeTime>> free,
        Either<Failure, BookingSettings> s,
      ) => day.flatMap(
        (List<AppointmentEntity> d) => tickets.flatMap(
          (List<TicketEntity> t) => free.flatMap(
            (List<FreeTime> f) => s.map(
              (BookingSettings bs) => DoctorBusy.of(
                today: d,
                tickets: t.where((TicketEntity x) => x.doctorId == params.doctorId).toList(),
                clinicMinute: params.nowMin,
                settings: bs,
                nextFreeMin: f.isEmpty ? null : f.first.startsMin,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
