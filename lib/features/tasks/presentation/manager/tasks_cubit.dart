import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';
import 'package:synapse/features/tasks/domain/task_people.dart';
import 'package:synapse/features/tasks/domain/tasks_usecases.dart';

class TasksState extends Equatable {
  const TasksState({
    this.routines,
    this.tasks,
    this.people = const TaskPeople(),
    this.failure,
    this.overdue = 0,
  });

  /// Null until read.
  final List<TaskRoutine>? routines;
  final List<StaffTask>? tasks;
  final TaskPeople people;
  final Failure? failure;

  /// Conversations waiting past the reply limit.
  final int overdue;

  bool get loaded => routines != null && tasks != null;

  /// One-off tasks still to do, soonest first.
  List<StaffTask> get open =>
      <StaffTask>[
        for (final StaffTask t in tasks ?? const <StaffTask>[])
          if (t.routineId == null && t.status == TaskStatus.open) t,
      ]..sort((StaffTask a, StaffTask b) {
        final int d = a.dueDate.compareTo(b.dueDate);
        return d != 0 ? d : (a.dueMin ?? 9999).compareTo(b.dueMin ?? 9999);
      });

  /// Everything marked (done, problem, taken off), latest first.
  List<StaffTask> get history =>
      <StaffTask>[
        for (final StaffTask t in tasks ?? const <StaffTask>[])
          if (t.status != TaskStatus.open) t,
      ]..sort((StaffTask a, StaffTask b) {
        final int d = b.dueDate.compareTo(a.dueDate);
        if (d != 0) {
          return d;
        }
        final DateTime x = a.doneAt ?? DateTime(2000);
        final DateTime y = b.doneAt ?? DateTime(2000);
        return y.compareTo(x);
      });

  TasksState copyWith({
    List<TaskRoutine>? routines,
    List<StaffTask>? tasks,
    TaskPeople? people,
    Failure? Function()? failure,
    int? overdue,
  }) => TasksState(
    routines: routines ?? this.routines,
    tasks: tasks ?? this.tasks,
    people: people ?? this.people,
    failure: failure != null ? failure() : this.failure,
    overdue: overdue ?? this.overdue,
  );

  @override
  List<Object?> get props => <Object?>[routines, tasks, people, failure, overdue];
}

/// Settings → Tasks: one-off tasks, daily routines and what was marked (needs tasks.manage).
class TasksCubit extends Cubit<TasksState> {
  TasksCubit({
    required this.member,
    required this.since,
    required this.watchRoutines,
    required this.watchTasks,
    required this.watchPeople,
    required this.saveTaskUsecase,
    required this.saveRoutineUsecase,
    required this.setRoutineActiveUsecase,
    required this.cancelTaskUsecase,
    this.overdueReplies,
  }) : super(const TasksState());

  final CurrentMember? member;

  /// History starts at this day (yyyy-MM-dd).
  final String since;
  final WatchRoutinesUsecase watchRoutines;
  final WatchStaffTasksUsecase watchTasks;
  final WatchTaskPeopleUsecase watchPeople;
  final SaveStaffTaskUsecase saveTaskUsecase;
  final SaveRoutineUsecase saveRoutineUsecase;
  final SetRoutineActiveUsecase setRoutineActiveUsecase;
  final CancelStaffTaskUsecase cancelTaskUsecase;

  /// How many conversations wait past the reply limit (they are Reply lines in Do now); null hides it.
  final Stream<int>? overdueReplies;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void start() {
    void fail(Failure f) {
      if (!isClosed) {
        emit(state.copyWith(failure: () => f));
      }
    }

    _subs
      ..add(
        watchRoutines(params: const NoParams()).listen((Either<Failure, List<TaskRoutine>> r) {
          r.fold(fail, (List<TaskRoutine> l) {
            if (!isClosed) emit(state.copyWith(routines: l, failure: () => null));
          });
        }),
      )
      ..add(
        watchTasks(params: since).listen((Either<Failure, List<StaffTask>> r) {
          r.fold(fail, (List<StaffTask> l) {
            if (!isClosed) emit(state.copyWith(tasks: l, failure: () => null));
          });
        }),
      )
      ..addAll(<StreamSubscription<Object?>>[
        if (overdueReplies != null)
          overdueReplies!.listen((int n) {
            if (!isClosed) emit(state.copyWith(overdue: n));
          }),
      ])
      ..add(
        watchPeople(params: const NoParams()).listen((Either<Failure, TaskPeople> r) {
          r.fold(fail, (TaskPeople p) {
            if (!isClosed) emit(state.copyWith(people: p));
          });
        }),
      );
  }

  /// Null when saved, else why not.
  Future<Failure?> saveTask(StaffTask t) async => (await saveTaskUsecase(
    params: TaskEditParams<StaffTask>(member: member, item: t),
  )).fold((Failure f) => f, (_) => null);

  Future<Failure?> saveRoutine(TaskRoutine r) async => (await saveRoutineUsecase(
    params: TaskEditParams<TaskRoutine>(member: member, item: r),
  )).fold((Failure f) => f, (_) => null);

  Future<Failure?> setRoutineActive(String id, {required bool active}) async =>
      (await setRoutineActiveUsecase(
        params: RoutineActiveParams(member: member, id: id, active: active),
      )).fold((Failure f) => f, (_) => null);

  Future<Failure?> cancelTask(String id) async => (await cancelTaskUsecase(
    params: CancelTaskParams(member: member, id: id),
  )).fold((Failure f) => f, (_) => null);

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
