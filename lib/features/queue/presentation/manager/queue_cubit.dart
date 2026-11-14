import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_rules.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';

/// The last arrival, shown in display size with its next-step line.
class ArrivalResult extends Equatable {
  const ArrivalResult({required this.ticket, required this.doctorName, required this.before});

  final TicketEntity ticket;
  final String doctorName;
  final int before;

  @override
  List<Object?> get props => <Object?>[ticket, doctorName, before];
}

class QueueState extends Equatable {
  const QueueState({
    this.loaded = false,
    this.today,
    this.nowMin = 0,
    this.arrivals = const <AppointmentEntity>[],
    this.tickets = const <TicketEntity>[],
    this.moves = const <QueueMoveEntity>[],
    this.doctors = const <DoctorEntity>[],
    this.doctorId,
    this.settings = const <String, BookingSettings>{},
    this.rules = const ClinicRules(),
    this.lastArrival,
    this.failure,
    this.busy = false,
  });

  final bool loaded;
  final DateTime? today;
  final int nowMin;
  final List<AppointmentEntity> arrivals;
  final List<TicketEntity> tickets;
  final List<QueueMoveEntity> moves;
  final List<DoctorEntity> doctors;

  /// The doctor whose queue is shown.
  final String? doctorId;
  final Map<String, BookingSettings> settings;
  final ClinicRules rules;
  final ArrivalResult? lastArrival;
  final Failure? failure;
  final bool busy;

  BookingSettings settingsOf(String doctorId) => settings[doctorId] ?? rules.booking;

  /// Doctors with a ticket today first, then the other working doctors.
  List<DoctorEntity> get queueDoctors {
    final Set<String> withTickets = <String>{for (final TicketEntity t in tickets) t.doctorId};
    final List<DoctorEntity> active = doctors.where((DoctorEntity d) => d.isActive).toList();
    return <DoctorEntity>[
      ...active.where((DoctorEntity d) => withTickets.contains(d.id)),
      ...active.where((DoctorEntity d) => !withTickets.contains(d.id)),
    ];
  }

  String doctorName(String id) {
    for (final DoctorEntity d in doctors) {
      if (d.id == id) {
        return d.displayName;
      }
    }
    return '';
  }

  List<TicketEntity> _of(String doctorId, TicketStatus s) =>
      tickets.where((TicketEntity t) => t.doctorId == doctorId && t.status == s).toList();

  List<TicketEntity> waiting(String doctorId) =>
      QueueOrder.of(_of(doctorId, TicketStatus.waiting), settingsOf(doctorId).queueRule, nowMin);

  List<TicketEntity> called(String doctorId) => _of(doctorId, TicketStatus.called);

  /// Patients still to be seen by the doctor: waiting, called or in the room.
  int liveCount(String doctorId) => tickets
      .where(
        (TicketEntity t) =>
            t.doctorId == doctorId &&
            (t.status == TicketStatus.waiting ||
                t.status == TicketStatus.called ||
                t.status == TicketStatus.inRoom),
      )
      .length;

  List<TicketEntity> inRoom(String doctorId) => _of(doctorId, TicketStatus.inRoom);

  /// Done and left today, every doctor, newest first.
  List<TicketEntity> get finished =>
      tickets
          .where((TicketEntity t) => t.status == TicketStatus.done || t.status == TicketStatus.left)
          .toList()
        ..sort(
          (TicketEntity a, TicketEntity b) =>
              (b.doneAt ?? DateTime(0)).compareTo(a.doneAt ?? DateTime(0)),
        );

  QueueState copyWith({
    bool? loaded,
    DateTime? today,
    int? nowMin,
    List<AppointmentEntity>? arrivals,
    List<TicketEntity>? tickets,
    List<QueueMoveEntity>? moves,
    List<DoctorEntity>? doctors,
    String? Function()? doctorId,
    Map<String, BookingSettings>? settings,
    ClinicRules? rules,
    ArrivalResult? Function()? lastArrival,
    Failure? Function()? failure,
    bool? busy,
  }) => QueueState(
    loaded: loaded ?? this.loaded,
    today: today ?? this.today,
    nowMin: nowMin ?? this.nowMin,
    arrivals: arrivals ?? this.arrivals,
    tickets: tickets ?? this.tickets,
    moves: moves ?? this.moves,
    doctors: doctors ?? this.doctors,
    doctorId: doctorId != null ? doctorId() : this.doctorId,
    settings: settings ?? this.settings,
    rules: rules ?? this.rules,
    lastArrival: lastArrival != null ? lastArrival() : this.lastArrival,
    failure: failure != null ? failure() : this.failure,
    busy: busy ?? this.busy,
  );

  @override
  List<Object?> get props => <Object?>[
    loaded,
    today,
    nowMin,
    arrivals,
    tickets,
    moves,
    doctors,
    doctorId,
    settings,
    rules,
    lastArrival,
    failure,
    busy,
  ];
}

/// The queue screen: arrivals, each doctor's queue, today's done list and moves (specs/004 T042).
class QueueCubit extends Cubit<QueueState> {
  QueueCubit({
    required this.branchId,
    required this.member,
    required this.clock,
    required this.watchClinicRulesUsecase,
    required this.watchArrivalsUsecase,
    required this.watchQueueUsecase,
    required this.watchQueueMovesUsecase,
    required this.watchDoctorsUsecase,
    required this.watchBookingSettingsUsecase,
    required this.reconcileTicketsUsecase,
    required this.arriveUsecase,
    required this.undoArrivalUsecase,
    required this.callNextUsecase,
    required this.setTicketStageUsecase,
    required this.moveTicketUsecase,
    required this.setUrgentUsecase,
  }) : super(const QueueState());

  final String branchId;
  final CurrentMember? member;
  final ClockService clock;
  final WatchClinicRulesUsecase watchClinicRulesUsecase;
  final WatchArrivalsUsecase watchArrivalsUsecase;
  final WatchQueueUsecase watchQueueUsecase;
  final WatchQueueMovesUsecase watchQueueMovesUsecase;
  final WatchDoctorsUsecase watchDoctorsUsecase;
  final WatchBookingSettingsUsecase watchBookingSettingsUsecase;
  final ReconcileTicketsUsecase reconcileTicketsUsecase;
  final ArriveUsecase arriveUsecase;
  final UndoArrivalUsecase undoArrivalUsecase;
  final CallNextUsecase callNextUsecase;
  final SetTicketStageUsecase setTicketStageUsecase;
  final MoveTicketUsecase moveTicketUsecase;
  final SetUrgentUsecase setUrgentUsecase;

  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];
  final List<StreamSubscription<dynamic>> _daySubs = <StreamSubscription<dynamic>>[];
  final Map<String, StreamSubscription<dynamic>> _settingsSubs =
      <String, StreamSubscription<dynamic>>{};

  void _on<T>(
    List<StreamSubscription<dynamic>> into,
    Stream<Either<Failure, T>> s,
    void Function(T v) f,
  ) {
    into.add(
      s.listen((Either<Failure, T> r) {
        if (!isClosed) {
          r.fold((Failure e) => emit(state.copyWith(failure: () => e)), f);
        }
      }),
    );
  }

  void start() {
    unawaited(reconcileTicketsUsecase(params: const NoParams()));
    _on(_subs, watchClinicRulesUsecase(params: const NoParams()), (ClinicRules r) {
      emit(state.copyWith(rules: r));
      _tick();
    });
    _on(_subs, watchDoctorsUsecase(params: const WatchDoctorsParams()), (List<DoctorEntity> d) {
      emit(state.copyWith(doctors: d.where((DoctorEntity x) => x.worksIn(branchId)).toList()));
      _ensureDoctor();
    });
    _subs.add(minuteTicker(clock).listen((_) => _tick()));
  }

  /// Follows the clinic clock: a new day re-subscribes the day's lists.
  void _tick() {
    if (isClosed) {
      return;
    }
    final ClinicNow now = ClinicTime.at(clock.now(), state.rules.timezone);
    final bool newDay = state.today != now.date;
    emit(state.copyWith(today: now.date, nowMin: now.minutes));
    if (newDay) {
      _watchDay(now.date);
    }
  }

  void _watchDay(DateTime day) {
    for (final StreamSubscription<dynamic> s in _daySubs) {
      unawaited(s.cancel());
    }
    _daySubs.clear();
    final BranchDay p = (branchId: branchId, day: day);
    _on(_daySubs, watchArrivalsUsecase(params: p), (List<AppointmentEntity> a) {
      emit(state.copyWith(arrivals: a, loaded: true));
    });
    _on(_daySubs, watchQueueUsecase(params: p), (List<TicketEntity> t) {
      emit(state.copyWith(tickets: t, loaded: true));
      for (final TicketEntity x in t) {
        _watchSettings(x.doctorId);
      }
      _ensureDoctor();
    });
    _on(_daySubs, watchQueueMovesUsecase(params: p), (List<QueueMoveEntity> m) {
      emit(state.copyWith(moves: m));
    });
  }

  void _watchSettings(String doctorId) {
    if (_settingsSubs.containsKey(doctorId)) {
      return;
    }
    _settingsSubs[doctorId] = watchBookingSettingsUsecase(params: doctorId).listen((
      Either<Failure, BookingSettings> r,
    ) {
      if (!isClosed) {
        r.fold((_) {}, (BookingSettings s) {
          emit(state.copyWith(settings: <String, BookingSettings>{...state.settings, doctorId: s}));
        });
      }
    });
  }

  void _ensureDoctor() {
    if (state.doctorId != null) {
      return;
    }
    final List<DoctorEntity> d = state.queueDoctors;
    if (d.isNotEmpty) {
      chooseDoctor(d.first.id);
    }
  }

  void chooseDoctor(String id) {
    _watchSettings(id);
    emit(state.copyWith(doctorId: () => id));
  }

  void clearLastArrival() => emit(state.copyWith(lastArrival: () => null));

  Future<bool> _run<T>(Future<Either<Failure, T>> Function() f, [void Function(T v)? onOk]) async {
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, T> r = await f();
    if (isClosed) {
      return false;
    }
    return r.fold(
      (Failure e) {
        emit(state.copyWith(busy: false, failure: () => e));
        return false;
      },
      (T v) {
        emit(state.copyWith(busy: false));
        onOk?.call(v);
        return true;
      },
    );
  }

  Future<bool> arrive(AppointmentEntity a) {
    _watchSettings(a.doctorId);
    return _run<TicketEntity>(
      () => arriveUsecase(
        params: ArriveParams(
          member: member,
          appointment: a,
          settings: state.settingsOf(a.doctorId),
        ),
      ),
      (TicketEntity t) {
        final List<TicketEntity> waiting = state.waiting(a.doctorId);
        final List<TicketEntity> withNew = QueueOrder.of(
          <TicketEntity>[...waiting.where((TicketEntity x) => x.id != t.id), t],
          state.settingsOf(a.doctorId).queueRule,
          state.nowMin,
        );
        final int before = withNew.indexWhere((TicketEntity x) => x.id == t.id);
        // The queue follows the patient who just came: their doctor's list is the one shown, so
        // the next arrival for another doctor is not hidden behind the first doctor's queue.
        emit(
          state.copyWith(
            doctorId: () => a.doctorId,
            lastArrival: () => ArrivalResult(
              ticket: t,
              doctorName: a.doctorName ?? state.doctorName(a.doctorId),
              before: before < 0 ? 0 : before,
            ),
          ),
        );
      },
    );
  }

  /// Shows a ticket just added elsewhere (the walk-in dialog) as the last arrival.
  void showArrival(TicketEntity t) {
    final int before = state.waiting(t.doctorId).where((TicketEntity x) => x.id != t.id).length;
    emit(
      state.copyWith(
        doctorId: () => t.doctorId,
        lastArrival: () =>
            ArrivalResult(ticket: t, doctorName: state.doctorName(t.doctorId), before: before),
      ),
    );
  }

  Future<bool> callNext(String doctorId) => _run<TicketEntity>(
    () => callNextUsecase(
      params: CallNextParams(member: member, ordered: state.waiting(doctorId)),
    ),
  );

  Future<bool> stage(TicketEntity t, TicketStage s) => _run<Unit>(
    () => setTicketStageUsecase(
      params: StageParams(
        member: member,
        ticket: t,
        stage: s,
        ordered: state.waiting(t.doctorId),
        rule: state.settingsOf(t.doctorId).queueRule,
        clinicMinute: state.nowMin,
      ),
    ),
  );

  /// Moves [t] one place up or down in its doctor's waiting list.
  Future<bool> moveBy(TicketEntity t, int delta, ({String code, String text}) reason) {
    final List<TicketEntity> list = state.waiting(t.doctorId);
    final int i = list.indexWhere((TicketEntity x) => x.id == t.id);
    final int target = i + delta;
    if (i < 0 || target < 0 || target >= list.length) {
      return Future<bool>.value(false);
    }
    final List<TicketEntity> others = <TicketEntity>[...list]..removeAt(i);
    final TicketEntity? before = target > 0 ? others[target - 1] : null;
    final TicketEntity? after = target < others.length ? others[target] : null;
    return _run<Unit>(
      () => moveTicketUsecase(
        params: MoveParams(
          member: member,
          ticket: t,
          before: before,
          after: after,
          reasonCode: reason.code,
          reasonText: reason.text,
          rule: state.settingsOf(t.doctorId).queueRule,
          clinicMinute: state.nowMin,
        ),
      ),
    );
  }

  Future<bool> setUrgent(TicketEntity t, bool urgent, ({String code, String text})? reason) =>
      _run<Unit>(
        () => setUrgentUsecase(
          params: UrgentParams(
            member: member,
            ticket: t,
            urgent: urgent,
            reasonCode: reason?.code,
            reasonText: reason?.text,
          ),
        ),
      );

  Future<bool> undo(TicketEntity t, ({String code, String text}) reason) => _run<Unit>(
    () => undoArrivalUsecase(
      params: TicketActionParams(
        member: member,
        ticket: t,
        reasonCode: reason.code,
        reasonText: reason.text,
      ),
    ),
  );

  @override
  Future<void> close() async {
    // Start every cancel at once, so the minute ticker stops at the same time as the lists.
    await Future.wait(<Future<void>>[
      for (final StreamSubscription<dynamic> s in <StreamSubscription<dynamic>>[
        ..._subs,
        ..._daySubs,
        ..._settingsSubs.values,
      ])
        s.cancel(),
    ]);
    return super.close();
  }
}
