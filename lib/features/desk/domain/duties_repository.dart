import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/desk/domain/duties.dart';

/// The member's tasks and the reminder calls on the Desk (local data only).
abstract class DutiesRepository {
  Stream<Either<Failure, DeskDuties>> watch({
    required String branchId,
    required String memberId,
    required DateTime day,
  });

  Future<Either<Failure, Unit>> recordCall({
    required AppointmentEntity appointment,
    required String ruleKey,
    required String outcome,
    String? note,
  });

  /// Keeps what came of a message task as an event on the person (specs/016 T045).
  Future<Either<Failure, Unit>> recordMessageOutcome({required MessageOutcomeParams params});
}

class DutiesParams {
  const DutiesParams({required this.branchId, required this.memberId, required this.day});

  final String branchId;
  final String memberId;
  final DateTime day;
}

class WatchDeskDutiesUsecase extends StreamUsecase<DeskDuties, DutiesParams> {
  const WatchDeskDutiesUsecase({required this.repo});

  final DutiesRepository repo;

  @override
  Stream<Either<Failure, DeskDuties>> call({required DutiesParams params}) =>
      repo.watch(branchId: params.branchId, memberId: params.memberId, day: params.day);
}

/// What came of a reminder call: `reached`, `no_answer`, `changed` or `cancelled`.
class ReminderCallParams {
  const ReminderCallParams({
    required this.appointment,
    required this.ruleKey,
    required this.outcome,
    this.note,
  });

  final AppointmentEntity appointment;
  final String ruleKey;
  final String outcome;
  final String? note;
}

class RecordReminderCallUsecase extends MainUsecase<Unit, ReminderCallParams> {
  const RecordReminderCallUsecase({required this.repo});

  final DutiesRepository repo;

  static const Set<String> outcomes = <String>{'reached', 'no_answer', 'changed', 'cancelled'};

  @override
  Future<Either<Failure, Unit>> call({required ReminderCallParams params}) async {
    if (!outcomes.contains(params.outcome) || (params.note ?? '').length > 500) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'outcome', messageKey: 'errors.invalid_value'),
      );
    }
    return repo.recordCall(
      appointment: params.appointment,
      ruleKey: params.ruleKey,
      outcome: params.outcome,
      note: params.note,
    );
  }
}

/// What came of a message task (specs/016 ui-contract "Outcomes sheet").
enum MessageOutcome {
  booked('booked'),
  reached('reached'),
  noAnswer('no_answer'),
  notInterested('not_interested'),
  wrongNumber('wrong_number'),

  /// A website request the clinic turned down (specs/024): needs a reason of at least 3 characters.
  declined('declined');

  const MessageOutcome(this.value);

  final String value;
}

class MessageOutcomeParams {
  const MessageOutcomeParams({
    required this.contactId,
    required this.task,
    required this.outcome,
    this.note,
    this.conversationId,
    this.flowTaskId,
  });

  final String contactId;

  /// The line's kind (`hot_lead`...).
  final String task;
  final MessageOutcome outcome;
  final String? note;
  final String? conversationId;

  /// A flow's call (specs/017 `flow_tasks`): the outcome is written on the task, which moves the flow on.
  final String? flowTaskId;
}

class RecordMessageOutcomeUsecase extends MainUsecase<Unit, MessageOutcomeParams> {
  const RecordMessageOutcomeUsecase({required this.repo});

  final DutiesRepository repo;

  @override
  Future<Either<Failure, Unit>> call({required MessageOutcomeParams params}) async {
    final String note = (params.note ?? '').trim();
    if (params.contactId.isEmpty ||
        note.length > 500 ||
        (params.outcome == MessageOutcome.declined && note.length < 3)) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'outcome', messageKey: 'errors.invalid_value'),
      );
    }
    return repo.recordMessageOutcome(params: params);
  }
}
