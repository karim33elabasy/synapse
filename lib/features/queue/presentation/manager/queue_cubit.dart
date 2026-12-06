import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/rules/day_status_rules.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/queue_move_entity.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/entities/undo_outcome.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart';
import 'package:synapse/features/queue/domain/rules/step_history.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';
import 'package:synapse/features/queue/presentation/widgets/undo_words.dart';

/// The last arrival, shown in display size with its next-step line.
class ArrivalResult extends Equatable {
  const ArrivalResult({required this.ticket, required this.doctorName, required this.before});

  final TicketEntity ticket;
  final String doctorName;
  final int before;

  @override
  List<Object?> get props => <Object?>[ticket, doctorName, before];
}

/// What the screen should say after a room change; the same words as the Desk.
enum QueueNotice {
  none,
  nextIn,
  wentIn,
  notHere,
  out,
  left,
  changed,
  queueEmpty,

  /// Ctrl+Z with no room change to undo.
  nothingToUndo,

  /// Ctrl+Z took back the last action ([QueueCubit.lastUndoText] names it).
  undone,
  undoTooOld,
  undoChanged,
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
    this.notice = QueueNotice.none,
    this.undoToken,
    this.noticeSeq = 0,
    this.sentIn,
    this.sentInSeq = 0,
    this.dayStatuses = const <String, DoctorDayStatus>{},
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
  final QueueNotice notice;

  /// Present only while the 5-second Undo of a room change is offered.
  final String? undoToken;

  /// Bumps on every notice so the same notice shows twice.
  final int noticeSeq;

  /// The patient just called or sent in, for the call bar; [sentInSeq] bumps with each one.
  final SentIn? sentIn;
  final int sentInSeq;

  /// Today's override per doctor id (`doctor_day_status`).
  final Map<String, DoctorDayStatus> dayStatuses;

  /// [doctorId] takes nobody in today: marked "Not available today", or the bookings are closed and
  /// the clinic's rule is to stop completely. Nobody is called or sent in.
  bool isAway(String doctorId) =>
      !DayStatusRules.canTakeNext(dayStatuses[doctorId], rules.whenClosed, nowMin: nowMin);

  /// [isAway] because the bookings are closed and the clinic stops such a doctor completely.
  bool isClosedStopped(String doctorId) =>
      DayStatusRules.closedAndStopped(dayStatuses[doctorId], rules.whenClosed);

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

  /// The waiting patients in the doctor's order (the list moves work on).
  List<TicketEntity> waiting(String doctorId) =>
      QueueLine.waiting(tickets, doctorId, settingsOf(doctorId).queueRule, nowMin);

  /// Called patients, earliest call first: they go in before anyone still waiting.
  List<TicketEntity> called(String doctorId) => QueueLine.of(
    tickets,
    doctorId,
    settingsOf(doctorId).queueRule,
    nowMin,
  ).where((TicketEntity t) => t.status == TicketStatus.called).toList();

  /// Everyone still to go in, in the order "Next in" takes them (the same line as the Desk card).
  List<TicketEntity> line(String doctorId) =>
      QueueLine.of(tickets, doctorId, settingsOf(doctorId).queueRule, nowMin);

  /// "Waiting N" (called or waiting), the same count as the Desk card.
  int lineCount(String doctorId) => QueueLine.count(tickets, doctorId);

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
    QueueNotice? notice,
    String? Function()? undoToken,
    int? noticeSeq,
    SentIn? sentIn,
    int? sentInSeq,
    Map<String, DoctorDayStatus>? dayStatuses,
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
    notice: notice ?? this.notice,
    undoToken: undoToken != null ? undoToken() : this.undoToken,
    noticeSeq: noticeSeq ?? this.noticeSeq,
    sentIn: sentIn ?? this.sentIn,
    sentInSeq: sentInSeq ?? this.sentInSeq,
    dayStatuses: dayStatuses ?? this.dayStatuses,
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
    notice,
    undoToken,
    noticeSeq,
    sentIn,
    sentInSeq,
    dayStatuses,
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
    required this.policy,
    required this.reconcileTicketsUsecase,
    required this.arriveUsecase,
    required this.undoArrivalUsecase,
    required this.callNextUsecase,
    required this.setTicketStageUsecase,
    required this.moveTicketUsecase,
    required this.setUrgentUsecase,
    required this.roomStepUsecase,
    required this.undoRoomUsecase,
    this.watchDayBoardUsecase,
    this.notHereUsecase,
    this.lastStepUsecase,
    this.undoLastStepUsecase,
    this.undoLast,
  }) : super(const QueueState());

  /// Ctrl+Z: this member's last desk action on this PC (review E item 11); null keeps the 5-second token.
  final Future<UndoOutcome> Function()? undoLast;

  /// What the last Ctrl+Z took back ("Out · K-1"), for its toast.
  String lastUndoText = '';

  /// "Not here ✗": back after N and the next one called. Null: the older "call later".
  final NotHereUsecase? notHereUsecase;

  /// "Undo last step" on a ticket, any time today. Null: not offered.
  final LastStepUsecase? lastStepUsecase;
  final UndoLastStepUsecase? undoLastStepUsecase;

  bool get canUndoStep => lastStepUsecase != null && undoLastStepUsecase != null;

  /// The last step done on [ticketId] today (null when none, or on a failure).
  Future<LastStep?> lastStepOf(String ticketId) async {
    final LastStepUsecase? u = lastStepUsecase;
    if (u == null) {
      return null;
    }
    return (await u(params: ticketId)).getOrElse(() => null);
  }

  /// "Undo last step" on [t]: reverts [step] if it is still the last one (any time today).
  Future<bool> undoStep(TicketEntity t, LastStep step) => _run<LastStep>(
    () => undoLastStepUsecase!(
      params: UndoStepParams(member: member, ticketId: t.id, expectedKey: step.key),
    ),
  );

  final String branchId;
  final CurrentMember? member;
  final ClockService clock;
  final WatchClinicRulesUsecase watchClinicRulesUsecase;
  final WatchArrivalsUsecase watchArrivalsUsecase;
  final WatchQueueUsecase watchQueueUsecase;
  final WatchQueueMovesUsecase watchQueueMovesUsecase;
  final WatchDoctorsUsecase watchDoctorsUsecase;

  /// The booking policy in force per doctor at this branch: the same source as the Desk, so both
  /// order a doctor's line by the same `queue_rule`.
  final PolicyRepository policy;
  final ReconcileTicketsUsecase reconcileTicketsUsecase;
  final ArriveUsecase arriveUsecase;
  final UndoArrivalUsecase undoArrivalUsecase;
  final CallNextUsecase callNextUsecase;
  final SetTicketStageUsecase setTicketStageUsecase;
  final MoveTicketUsecase moveTicketUsecase;
  final SetUrgentUsecase setUrgentUsecase;
  final RoomStepUsecase roomStepUsecase;
  final UndoRoomUsecase undoRoomUsecase;

  /// Today's doctor overrides (an absent doctor gets no "Call next" or "Next in"); null in tests.
  final WatchDayBoardUsecase? watchDayBoardUsecase;

  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];
  final List<StreamSubscription<dynamic>> _daySubs = <StreamSubscription<dynamic>>[];
  final Map<String, StreamSubscription<dynamic>> _settingsSubs =
      <String, StreamSubscription<dynamic>>{};
  Timer? _undoTimer;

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
    final WatchDayBoardUsecase? board = watchDayBoardUsecase;
    if (board != null) {
      _on(
        _daySubs,
        board(params: (branchId: branchId, date: _isoDay(day))),
        (DayBoard b) => emit(state.copyWith(dayStatuses: b.statuses)),
      );
    }
  }

  static String _isoDay(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  void _watchSettings(String doctorId) {
    if (_settingsSubs.containsKey(doctorId)) {
      return;
    }
    _settingsSubs[doctorId] = policy.watchFor(branchId: branchId, doctorId: doctorId).listen((
      BookingSettings s,
    ) {
      if (!isClosed && state.settings[doctorId] != s) {
        emit(state.copyWith(settings: <String, BookingSettings>{...state.settings, doctorId: s}));
      }
    }, onError: (_) {});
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
        // The place in the same line the Desk shows (called patients go first).
        final List<TicketEntity> withNew = QueueLine.of(
          <TicketEntity>[...state.tickets.where((TicketEntity x) => x.id != t.id), t],
          a.doctorId,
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
    final int before = state.line(t.doctorId).where((TicketEntity x) => x.id != t.id).length;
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
    (TicketEntity t) => _sentIn(SentIn(t)),
  );

  void _sentIn(SentIn s) => emit(state.copyWith(sentIn: s, sentInSeq: state.sentInSeq + 1));

  /// "Call later" (the room changes go through [nextIn], [sendIn], [out] and [left]).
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

  // ---- the room: the same plan, writer and Undo as the Desk ---------------------------------

  void _notice(QueueNotice n, {String? undo}) {
    _undoTimer?.cancel();
    emit(state.copyWith(notice: n, undoToken: () => undo, noticeSeq: state.noticeSeq + 1));
    if (undo != null) {
      _undoTimer = Timer(QueueSteps.undoWindow, () {
        if (!isClosed && state.undoToken == undo) {
          emit(state.copyWith(undoToken: () => null));
        }
      });
    }
  }

  Future<bool> _room(RoomStepParams p, QueueNotice done, {TicketEntity? incoming}) =>
      _step(() => roomStepUsecase(params: p), done, incoming: incoming);

  Future<bool> _step(
    Future<Either<Failure, NextInResult>> Function() f,
    QueueNotice done, {
    TicketEntity? incoming,
  }) => _run<NextInResult>(f, (NextInResult r) {
    switch (r) {
      case Done(:final String undo):
        _notice(done, undo: undo);
        if (incoming != null) {
          _sentIn(SentIn(incoming, undoToken: undo));
        }
      case Changed():
        _notice(QueueNotice.changed);
      case QueueEmpty():
        _notice(QueueNotice.queueEmpty);
    }
  });

  NextInPlan _plan(String doctorId, {String? sendIn}) => planRoom(
    tickets: state.tickets,
    doctorId: doctorId,
    expectedInRoomTicketId: QueueLine.inRoom(state.tickets, doctorId)?.id,
    rule: state.settingsOf(doctorId).queueRule,
    clinicMinute: state.nowMin,
    sendIn: sendIn,
  );

  /// "Next", exactly as on the Desk: the patient inside goes out (to "To pay"), or the patient
  /// still called with nobody confirming is taken as gone in and done; the head of the line is
  /// called aloud. Nobody goes in until "Went in ✓".
  Future<bool> nextIn(String doctorId) {
    if (state.isAway(doctorId)) {
      return Future<bool>.value(false);
    }
    final NextInPlan plan = planNext(
      tickets: state.tickets,
      doctorId: doctorId,
      expectedInRoomTicketId: QueueLine.inRoom(state.tickets, doctorId)?.id,
      rule: state.settingsOf(doctorId).queueRule,
      clinicMinute: state.nowMin,
    );
    return _room(
      RoomStepParams.plan(member: member, plan: plan),
      QueueNotice.nextIn,
      incoming: plan.incoming?.copyWith(status: TicketStatus.called),
    );
  }

  /// "Went in ✓" for one patient (called, or waiting and taken in by the doctor): in the room now;
  /// the patient inside, if any, is out.
  Future<bool> sendIn(TicketEntity t) {
    final NextInPlan plan = _plan(t.doctorId, sendIn: t.id);
    return _room(RoomStepParams.plan(member: member, plan: plan), QueueNotice.wentIn);
  }

  /// "Not here ✗" for the called patient [t], as on the Desk: back after the clinic's N patients
  /// (or as [choice] says on the second miss) and the next one is called in the same step.
  Future<bool> notHere(TicketEntity t, NotHereChoice choice) {
    final NotHereUsecase? u = notHereUsecase;
    if (u == null) {
      return stage(t, TicketStage.calledLater);
    }
    final QueueRule rule = state.settingsOf(t.doctorId).queueRule;
    final NextInPlan? next = state.isAway(t.doctorId)
        ? null
        : planNext(
            tickets: state.tickets,
            doctorId: t.doctorId,
            expectedInRoomTicketId: QueueLine.inRoom(state.tickets, t.doctorId)?.id,
            rule: rule,
            clinicMinute: state.nowMin,
            finishRoom: false,
            skip: t.id,
          );
    return _step(
      () => u(
        params: NotHereParams(
          member: member,
          ticket: t,
          ordered: state.waiting(t.doctorId),
          choice: choice,
          afterN: state.rules.notHereAfter,
          rule: rule,
          clinicMinute: state.nowMin,
          callNext: next,
        ),
      ),
      choice == NotHereChoice.left ? QueueNotice.left : QueueNotice.notHere,
      incoming: next?.incoming?.copyWith(status: TicketStatus.called),
    );
  }

  /// "Out", exactly as on the Desk: done, and listed in "To pay".
  Future<bool> out(TicketEntity t) =>
      _room(RoomStepParams.out(member: member, ticket: t), QueueNotice.out);

  /// "Left": went home before going in; the booking counts as "did not come".
  Future<bool> left(TicketEntity t) =>
      _room(RoomStepParams.left(member: member, ticket: t), QueueNotice.left);

  /// Undo of the last room change (or of the one [token] names: the call bar's "Not here"),
  /// within 5 seconds.
  Future<bool> undoRoom({String? token}) async {
    token ??= state.undoToken;
    final Future<UndoOutcome> Function()? last = undoLast;
    if (token == null && last != null) {
      final UndoOutcome o = await last();
      if (!isClosed) {
        lastUndoText = undoWhat(o);
        _notice(switch (o.kind) {
          UndoKind.done => QueueNotice.undone,
          UndoKind.nothing => QueueNotice.nothingToUndo,
          UndoKind.tooOld => QueueNotice.undoTooOld,
          UndoKind.changed => QueueNotice.undoChanged,
        });
      }
      return o.ok;
    }
    if (token == null) {
      _notice(QueueNotice.nothingToUndo);
      return false;
    }
    if (token == state.undoToken) {
      _undoTimer?.cancel();
      emit(state.copyWith(undoToken: () => null));
    }
    final Either<Failure, bool> r = await undoRoomUsecase(params: (member: member, token: token));
    if (isClosed) {
      return false;
    }
    final bool ok = r.getOrElse(() => false);
    if (!ok) {
      _notice(QueueNotice.changed);
    }
    return ok;
  }

  @override
  Future<void> close() async {
    _undoTimer?.cancel();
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
