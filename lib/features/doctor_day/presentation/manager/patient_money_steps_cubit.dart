import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctor_day/domain/entities/money_task.dart';
import 'package:synapse/features/doctor_day/domain/usecases/money_task_usecases.dart';

class PatientMoneyStepsState extends Equatable {
  const PatientMoneyStepsState({
    this.tasks = const <MoneyTask>[],
    this.busyId,
    this.failure,
    this.doneSeq = 0,
  });

  /// The patient's money steps still waiting (for a manager, or for someone to finish them).
  final List<MoneyTask> tasks;
  final String? busyId;
  final Failure? failure;

  /// Bumps each time one is finished, for the "Done" toast.
  final int doneSeq;

  PatientMoneyStepsState copyWith({
    List<MoneyTask>? tasks,
    String? Function()? busyId,
    Failure? Function()? failure,
    int? doneSeq,
  }) => PatientMoneyStepsState(
    tasks: tasks ?? this.tasks,
    busyId: busyId != null ? busyId() : this.busyId,
    failure: failure != null ? failure() : this.failure,
    doneSeq: doneSeq ?? this.doneSeq,
  );

  @override
  List<Object?> get props => <Object?>[tasks, busyId, failure, doneSeq];
}

/// The money of a moved or sent-home patient kept for a manager, on the patient's money screen:
/// "Finish now" once approved, "Leave it" when a manager said no.
class PatientMoneyStepsCubit extends Cubit<PatientMoneyStepsState> {
  PatientMoneyStepsCubit({
    required this.contactId,
    required this.member,
    required this.watch,
    required this.finish,
    required this.drop,
  }) : super(const PatientMoneyStepsState());

  final String contactId;
  final CurrentMember? member;
  final WatchPatientMoneyTasksUsecase watch;
  final FinishMoneyTaskUsecase finish;
  final DropMoneyTaskUsecase drop;

  StreamSubscription<Either<Failure, List<MoneyTask>>>? _sub;

  void start() {
    _sub = watch(params: contactId).listen((Either<Failure, List<MoneyTask>> r) {
      if (!isClosed) {
        r.fold((_) {}, (List<MoneyTask> l) => emit(state.copyWith(tasks: l)));
      }
    }, onError: (_) {});
  }

  bool canFinish(MoneyTask t) => MoneyTaskRules.canFinish(member, t);

  /// Who asked, or a member who may move the money, may leave a refused step.
  bool canDrop(MoneyTask t) =>
      t.answer == MoneyAnswer.refused &&
      member != null &&
      (member!.memberId == t.requestedBy || MoneyTaskRules.needs(t).every(member!.can));

  Future<void> finishOne(MoneyTask t) => _run(
    t,
    () => finish(params: (member: member, taskId: t.id)),
    done: true,
  );

  Future<void> dropOne(MoneyTask t) => _run(t, () => drop(params: t.id));

  Future<void> _run(
    MoneyTask t,
    Future<Either<Failure, Unit>> Function() action, {
    bool done = false,
  }) async {
    if (state.busyId != null) {
      return;
    }
    emit(state.copyWith(busyId: () => t.id, failure: () => null));
    final Either<Failure, Unit> r = await action();
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(busyId: () => null, failure: () => f)),
      (_) => emit(
        state.copyWith(busyId: () => null, doneSeq: done ? state.doneSeq + 1 : state.doneSeq),
      ),
    );
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
