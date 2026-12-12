import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/call_items/domain/call_items_usecases.dart';
import 'package:synapse/features/desk/domain/desk_repository.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/domain/duties.dart';
import 'package:synapse/features/desk/domain/duties_repository.dart';
import 'package:synapse/features/desk/domain/message_duties.dart';
import 'package:synapse/features/desk/domain/next_in.dart';
import 'package:synapse/features/desk/domain/to_pay.dart';
import 'package:synapse/features/desk/presentation/manager/desk_message_actions.dart';
import 'package:synapse/features/doctor_day/domain/entities/money_task.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';
import 'package:synapse/features/doctor_day/domain/usecases/money_task_usecases.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';
import 'package:synapse/features/inbox/domain/usecases/rating_usecases.dart';
import 'package:synapse/features/queue/domain/entities/patient_call.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/queue/domain/entities/undo_outcome.dart';
import 'package:synapse/features/queue/domain/params/queue_params.dart';
import 'package:synapse/features/queue/domain/rules/queue_flow.dart'
    show QueueLine, planNext, ticketLabel;
import 'package:synapse/features/queue/domain/rules/step_history.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';
import 'package:synapse/features/queue/presentation/widgets/undo_words.dart';
import 'package:synapse/features/tasks/domain/task_entities.dart';
import 'package:synapse/features/tasks/domain/tasks_usecases.dart';

/// What the page should tell the receptionist after an action.
enum DeskNotice {
  none,
  done,
  outDone,
  changed,
  queueEmpty,
  called,
  wentIn,
  pastClosed,

  /// Ctrl+Z with no room change to undo (the 5 seconds passed, or nothing was done).
  nothingToUndo,

  /// Ctrl+Z took back the last action ([DeskState.noticeSubject] names it).
  undone,

  /// Ctrl+Z: the last action is older than the window.
  undoTooOld,

  /// Ctrl+Z: a patient of the last action was changed since; nothing was undone.
  undoChanged,
}

/// Result of pressing [Arrived].
enum ArrivedOutcome { arrived, needsProfile, failed }

class DeskState extends Equatable {
  const DeskState({
    this.snapshot,
    this.doNow = const <DoNowItem>[],
    this.toPay = const <ToPayRow>[],
    this.branchSettings = const BookingSettings(),
    this.doctorSettings = const <String, BookingSettings>{},
    this.notice = DeskNotice.none,
    this.undoToken,
    this.noticeSeq = 0,
    this.failure,
    this.sentIn,
    this.sentInSeq = 0,
    this.duties,
    this.upcoming = const <DoNowItem>[],
    this.moneyTasks = const <MoneyTask>[],
    this.noticeSubject,
  });

  /// Who the last notice is about ("A-12 · Mona was called").
  final String? noticeSubject;

  /// `null` until the first read of local data (the page shows a skeleton).
  final DeskSnapshot? snapshot;
  final List<DoNowItem> doNow;
  final List<ToPayRow> toPay;
  final BookingSettings branchSettings;

  /// The settings in force per doctor (work mode, late limit…); the branch's until they arrive.
  final Map<String, BookingSettings> doctorSettings;
  final DeskNotice notice;

  /// Present only while the 5-second Undo is offered.
  final String? undoToken;

  /// Bumps on every notice so the page shows the same notice twice.
  final int noticeSeq;
  final Failure? failure;

  /// The patient "Next in" just sent in, for the call bar; [sentInSeq] bumps with each one.
  final SentIn? sentIn;
  final int sentInSeq;

  /// The member's tasks and the reminder calls; null until read (or when the app leaves them out).
  final DeskDuties? duties;

  /// Tasks with a later time today and calls not due yet today.
  final List<DoNowItem> upcoming;

  /// The branch's money steps waiting for (or approved by) a manager.
  final List<MoneyTask> moneyTasks;

  bool get loaded => snapshot != null;

  BookingSettings settingsOf(String doctorId) => doctorSettings[doctorId] ?? branchSettings;

  /// `reception_all` or `doctor_records`: who enters the diagnosis and the services.
  String workModeOf(String doctorId) => settingsOf(doctorId).workMode;

  DeskState copyWith({
    DeskSnapshot? snapshot,
    List<DoNowItem>? doNow,
    List<ToPayRow>? toPay,
    BookingSettings? branchSettings,
    Map<String, BookingSettings>? doctorSettings,
    DeskNotice? notice,
    String? Function()? undoToken,
    int? noticeSeq,
    Failure? Function()? failure,
    SentIn? sentIn,
    int? sentInSeq,
    DeskDuties? duties,
    List<DoNowItem>? upcoming,
    List<MoneyTask>? moneyTasks,
    String? Function()? noticeSubject,
  }) => DeskState(
    snapshot: snapshot ?? this.snapshot,
    doNow: doNow ?? this.doNow,
    toPay: toPay ?? this.toPay,
    branchSettings: branchSettings ?? this.branchSettings,
    doctorSettings: doctorSettings ?? this.doctorSettings,
    notice: notice ?? this.notice,
    undoToken: undoToken != null ? undoToken() : this.undoToken,
    noticeSeq: noticeSeq ?? this.noticeSeq,
    failure: failure != null ? failure() : this.failure,
    sentIn: sentIn ?? this.sentIn,
    sentInSeq: sentInSeq ?? this.sentInSeq,
    duties: duties ?? this.duties,
    upcoming: upcoming ?? this.upcoming,
    moneyTasks: moneyTasks ?? this.moneyTasks,
    noticeSubject: noticeSubject != null ? noticeSubject() : this.noticeSubject,
  );

  @override
  List<Object?> get props => <Object?>[
    snapshot,
    doNow,
    toPay,
    branchSettings,
    doctorSettings,
    notice,
    undoToken,
    noticeSeq,
    failure,
    sentIn,
    sentInSeq,
    duties,
    upcoming,
    moneyTasks,
    noticeSubject,
  ];
}

/// The Desk: one screen of doctor cards, what to do now and what to collect (specs/010 US4).
class DeskCubit extends Cubit<DeskState> {
  DeskCubit({
    required this.branchId,
    required this.member,
    required this.clock,
    required this.repo,
    required this.policy,
    required this.arriveUsecase,
    this.cancelUsecase,
    this.confirmCallUsecase,
    this.rescheduleUsecase,
    this.watchFreeTimesUsecase,
    this.setTicketStageUsecase,
    this.notHereUsecase,
    this.lastStepUsecase,
    this.undoLastStepUsecase,
    this.undoLast,
    this.memberId,
    this.watchDutiesUsecase,
    this.markTaskUsecase,
    this.recordReminderCallUsecase,
    this.recordCallTryUsecase,
    this.watchMoneyTasksUsecase,
    this.finishMoneyTaskUsecase,
    this.closePastDaysUsecase,
    this.messageActions,
    this.markArrivedUsecase,
  }) : super(const DeskState());

  /// «وصل» on the attendance card (phase 2); null hides nothing but does nothing.
  final MarkDoctorArrivedUsecase? markArrivedUsecase;

  final String branchId;
  final CurrentMember? member;
  final ClockService clock;
  final DeskRepository repo;
  final PolicyRepository policy;
  final ArriveUsecase arriveUsecase;

  /// The phone-call outcomes of the Desk. Null hides the matching button (tests of one part).
  final CancelAppointmentUsecase? cancelUsecase;
  final RecordConfirmCallUsecase? confirmCallUsecase;
  final RescheduleAppointmentUsecase? rescheduleUsecase;
  final WatchFreeTimesUsecase? watchFreeTimesUsecase;

  /// "Not here" on the call bar for a called patient (call later). Null: not offered.
  final SetTicketStageUsecase? setTicketStageUsecase;

  /// "Not here ✗" on the card and the call bar: back after N and the next one called. Null: the
  /// older "call later" is used.
  final NotHereUsecase? notHereUsecase;

  /// "Undo last step" on a ticket, any time today. Null: not offered.
  final LastStepUsecase? lastStepUsecase;
  final UndoLastStepUsecase? undoLastStepUsecase;

  /// Ctrl+Z: this member's last desk action on this PC, read from the step history (review E item 11).
  final Future<UndoOutcome> Function()? undoLast;

  bool get canUndoStep => lastStepUsecase != null && undoLastStepUsecase != null;

  /// The signed-in member (tasks for them, their role and their branch). Null leaves tasks out.
  final String? memberId;
  final WatchDeskDutiesUsecase? watchDutiesUsecase;
  final MarkTaskUsecase? markTaskUsecase;
  final RecordReminderCallUsecase? recordReminderCallUsecase;

  /// "Told" / "No answer" on a call about a change (a doctor not available).
  final RecordCallTryUsecase? recordCallTryUsecase;

  /// A moved patient's money a manager approved: "Finish" on the Desk. Null leaves them out.
  final WatchBranchMoneyTasksUsecase? watchMoneyTasksUsecase;
  final FinishMoneyTaskUsecase? finishMoneyTaskUsecase;

  /// Closes tickets left open on past days when the Desk opens. Null: not done.
  final ClosePastDaysUsecase? closePastDaysUsecase;

  /// The message lines' actions (specs/016 US5). Null: no message lines.
  final DeskMessageActions? messageActions;

  StreamSubscription<DeskSnapshot>? _snap;
  StreamSubscription<Either<Failure, List<MoneyTask>>>? _money;
  StreamSubscription<Either<Failure, DeskDuties>>? _duties;

  /// Time moves: an upcoming task or call becomes due without any data changing.
  Timer? _tick;
  StreamSubscription<BookingSettings>? _settings;
  final Map<String, StreamSubscription<BookingSettings>> _perDoctor =
      <String, StreamSubscription<BookingSettings>>{};
  Timer? _undoTimer;

  void start() {
    final DateTime day = ClinicTime.at(clock.now(), ClinicTime.clinicZone).date;
    unawaited(_closePastDays());
    _settings = policy.watchFor(branchId: branchId, doctorId: '').listen((BookingSettings s) {
      if (!isClosed) {
        emit(state.copyWith(branchSettings: s));
        _rebuild();
      }
    }, onError: (_) {});
    _snap = repo.watch(branchId, day).listen((DeskSnapshot s) {
      if (!isClosed) {
        emit(state.copyWith(snapshot: s));
        _watchDoctors(s);
        _rebuild();
      }
    }, onError: (_) {});
    final WatchBranchMoneyTasksUsecase? money = watchMoneyTasksUsecase;
    if (money != null) {
      _money = money(params: branchId).listen((Either<Failure, List<MoneyTask>> r) {
        r.fold((_) {}, (List<MoneyTask> l) {
          if (!isClosed) {
            emit(state.copyWith(moneyTasks: l));
            _rebuild();
          }
        });
      }, onError: (_) {});
    }
    final WatchDeskDutiesUsecase? duties = watchDutiesUsecase;
    final String? me = memberId ?? member?.memberId;
    if (duties != null && me != null) {
      _duties =
          duties(
            params: DutiesParams(branchId: branchId, memberId: me, day: day),
          ).listen((Either<Failure, DeskDuties> r) {
            r.fold((_) {}, (DeskDuties d) {
              if (!isClosed) {
                emit(state.copyWith(duties: d));
                _rebuild();
              }
            });
          }, onError: (_) {});
      _tick = Timer.periodic(const Duration(minutes: 1), (_) {
        if (!isClosed) {
          _rebuild();
        }
      });
    }
  }

  /// Each doctor may follow another rule (who records the services, how late is late).
  void _watchDoctors(DeskSnapshot s) {
    // Today's doctors, and tomorrow's (whether their bookings are confirmed the day before, phase 2).
    final Set<String> ids = <String>{
      for (final DoctorLite d in s.doctors) d.id,
      for (final AppointmentEntity a in s.tomorrowAppts) a.doctorId,
      for (final AppointmentEntity a in s.appts) a.doctorId,
    };
    for (final String id in ids) {
      _perDoctor.putIfAbsent(
        id,
        () => policy.watchFor(branchId: branchId, doctorId: id).listen((BookingSettings b) {
          if (isClosed || state.doctorSettings[id] == b) {
            return;
          }
          emit(
            state.copyWith(
              doctorSettings: <String, BookingSettings>{...state.doctorSettings, id: b},
            ),
          );
          _rebuild();
        }, onError: (_) {}),
      );
    }
  }

  void _rebuild() {
    final DeskSnapshot? s = state.snapshot;
    if (s != null) {
      List<DoNowItem> items = doNow(
        s,
        state.branchSettings,
        workModeOf: state.workModeOf,
        settingsOf: state.settingsOf,
      );
      List<DoNowItem> upcoming = const <DoNowItem>[];
      final DeskDuties? d = state.duties;
      final String? me = memberId ?? member?.memberId;
      if (d != null && me != null) {
        final ClinicNow now = ClinicTime.at(clock.now(), ClinicTime.clinicZone);
        final DutyLists lists = dutyItems(
          d,
          now: clock.now(),
          clinicMinute: now.minutes,
          today: _day(now.date),
          weekday: now.date.weekday,
          viewer: TaskViewer(memberId: me, branchId: branchId, roleId: d.myRoleId),
          phones: _phones,
          absences: _worksCalls,
          inbox: seesInbox,
          reply: _replies,
        );
        items = <DoNowItem>[
          // Calls before the booking, once set, replace "confirm tomorrow's bookings".
          for (final DoNowItem i in items)
            if (!d.hasBeforeCalls || i.kind != DoNowKind.confirmTomorrow) i,
          ...lists.now,
        ]..sort(doNowOrder);
        upcoming = lists.upcoming;
      }
      final List<DoNowItem> money = <DoNowItem>[
        ...moneyItems(state.moneyTasks, member),
        ...reviewItems(s, member, clock.now()),
      ];
      if (money.isNotEmpty) {
        items = <DoNowItem>[...items, ...money]..sort(doNowOrder);
      }
      emit(
        state.copyWith(
          doNow: items,
          upcoming: upcoming,
          toPay: toPay(s, workModeOf: state.workModeOf),
        ),
      );
    }
  }

  /// The nudge to decide the money entries that wait in "To review" (QA fix B, F31): only for a member who can
  /// decide them; urgent once the oldest has waited more than three days.
  static List<DoNowItem> reviewItems(DeskSnapshot s, CurrentMember? m, DateTime now) {
    if (m == null || !m.can(Permission.billingReview) || s.reviewOpen <= 0) {
      return const <DoNowItem>[];
    }
    final DateTime oldest = s.reviewOldest ?? now;
    return <DoNowItem>[
      DoNowItem(
        kind: DoNowKind.reviewWaiting,
        subjectId: 'review',
        action: DoNowAction.openReview,
        since: oldest,
        count: s.reviewOpen,
        urgent: now.difference(oldest).inDays >= 3,
      ),
    ];
  }

  /// The approved money steps [m] can finish: who asked, or a member with the permissions.
  static List<DoNowItem> moneyItems(List<MoneyTask> tasks, CurrentMember? m) => <DoNowItem>[
    for (final MoneyTask t in tasks)
      if (MoneyTaskRules.canFinish(m, t))
        DoNowItem(
          kind: MoneyTaskRules.collects(t) ? DoNowKind.collectDifference : DoNowKind.finishRefund,
          subjectId: t.id,
          action: DoNowAction.finishMoney,
          since: t.createdAt ?? DateTime.now(),
          label: t.patientName,
          amount: MoneyTaskRules.collects(t) ? t.differenceMinor : null,
        ),
  ];

  /// "Finish": runs the approved money step once (its rows have their own ids).
  Future<bool> finishMoney(DoNowItem item) async {
    final FinishMoneyTaskUsecase? u = finishMoneyTaskUsecase;
    if (u == null) {
      return false;
    }
    final bool ok = await _ok<Unit>(u(params: (member: member, taskId: item.subjectId)));
    if (ok && !isClosed) {
      _notice(DeskNotice.done);
    }
    return ok;
  }

  /// Calls to patients (reminders, changes) are for who can manage the bookings, as the bell; with
  /// no member lock every user of the PC is reception.
  bool get _phones => member?.can(Permission.appointmentsManage) ?? true;

  /// Who works an absence's decisions and calls at this branch sees their summaries (specs/011).
  bool get _worksCalls => member == null || CallListAccess.can(member);

  /// The message lines are for who sees the Inbox (specs/016 US5).
  bool get seesInbox => messageActions != null && (member?.can(Permission.inboxView) ?? true);

  /// Replying and sending by hand need `inbox.reply`.
  bool get _replies => member?.can(Permission.inboxReply) ?? true;

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  // ---- tasks and reminder calls -------------------------------------------------------------

  /// Marks a task of the list done, or a problem with [note] (what happened).
  Future<bool> markTask(DoNowItem item, TaskStatus status, {String? note}) async {
    final MarkTaskUsecase? u = markTaskUsecase;
    final DeskDuties? d = state.duties;
    if (u == null || d == null) {
      return false;
    }
    final String id = item.subjectId;
    final MarkTaskParams params;
    if (id.startsWith(kRoutinePrefix)) {
      final TaskRoutine? r = d.routine(id.substring(kRoutinePrefix.length));
      if (r == null) {
        return false;
      }
      final ClinicNow now = ClinicTime.at(clock.now(), ClinicTime.clinicZone);
      params = MarkTaskParams(status: status, routine: r, date: _day(now.date), note: note);
    } else {
      params = MarkTaskParams(status: status, taskId: id, note: note);
    }
    return _ok<Unit>(u(params: params));
  }

  /// The booking and the rule behind a reminder-call item.
  (AppointmentEntity, String)? reminderOf(DoNowItem item) {
    final List<String> parts = item.subjectId.split('|');
    final AppointmentEntity? a = parts.length == 2 ? state.duties?.appt(parts.first) : null;
    return a == null ? null : (a, parts.last);
  }

  /// Keeps what came of a reminder call (so no other PC phones again).
  Future<bool> recordReminderCall(DoNowItem item, String outcome, {String? note}) async {
    final RecordReminderCallUsecase? u = recordReminderCallUsecase;
    final (AppointmentEntity, String)? found = reminderOf(item);
    if (u == null || found == null) {
      return false;
    }
    return _ok<Unit>(
      u(
        params: ReminderCallParams(
          appointment: found.$1,
          ruleKey: found.$2,
          outcome: outcome,
          note: note,
        ),
      ),
    );
  }

  /// The call item behind a "tell the patient" row.
  CallItem? callItemOf(DoNowItem item) =>
      item.kind == DoNowKind.changeCall ? state.duties?.callItem(item.subjectId) : null;

  /// Keeps what came of the call on every PC: "Told" ends it, "No answer" brings it back in an hour.
  Future<bool> recordCallTry(DoNowItem item, CallTryOutcome outcome, {String? note}) async {
    final RecordCallTryUsecase? u = recordCallTryUsecase;
    final CallItem? c = callItemOf(item);
    if (u == null || c == null) {
      return false;
    }
    return _ok<Unit>(
      u(
        params: RecordCallTryParams(item: c, outcome: outcome, note: note),
      ),
    );
  }

  /// Tickets left open on past days are closed (seen / did not come) and reception is told.
  Future<void> _closePastDays() async {
    final ClosePastDaysUsecase? close = closePastDaysUsecase;
    if (close == null) {
      return;
    }
    final Either<Failure, int> r = await close(params: const NoParams());
    final int n = r.getOrElse(() => 0);
    if (n > 0 && !isClosed) {
      _notice(DeskNotice.pastClosed, subject: '$n');
    }
  }

  void _notice(DeskNotice n, {String? undo, String? subject}) {
    _undoTimer?.cancel();
    emit(
      state.copyWith(
        notice: n,
        undoToken: () => undo,
        noticeSeq: state.noticeSeq + 1,
        noticeSubject: () => subject,
      ),
    );
    if (undo != null) {
      _undoTimer = Timer(const Duration(seconds: 5), () {
        if (!isClosed && state.undoToken == undo) {
          emit(state.copyWith(undoToken: () => null));
        }
      });
    }
  }

  void _applyResult(NextInResult r, {DeskNotice done = DeskNotice.done, String? subject}) {
    switch (r) {
      case Done(:final String undo):
        _notice(done, undo: undo, subject: subject);
      case Changed():
        _notice(DeskNotice.changed);
      case QueueEmpty():
        _notice(DeskNotice.queueEmpty);
    }
  }

  /// "Next" for one doctor: the patient inside goes out (or the patient still called, with nobody
  /// confirming, is taken as gone in and done) and the head of the line is called aloud. Nobody is
  /// put in the room: "Went in ✓" (here or in the room) confirms it.
  Future<void> nextIn(String doctorId) async {
    final DeskSnapshot? s = state.snapshot;
    // A doctor marked away today, or closed when the clinic stops such a doctor completely, takes
    // no one in (the room and the Queue tab block it too).
    if (s == null || !s.canTakeNext(doctorId)) {
      return;
    }
    final String? shown = s.inRoomOf(doctorId)?.id;
    // The doctor's own queue_rule: the card shows this same next patient (and so does the Queue tab).
    final NextInPlan plan = planNextIn(
      s,
      doctorId,
      shown,
      rule: state.settingsOf(doctorId).queueRule,
    );
    final NextInResult r = await repo.applyNextIn(plan);
    if (isClosed) {
      return;
    }
    final TicketEntity? incoming = plan.incoming;
    if (r is Done && incoming != null) {
      emit(
        state.copyWith(
          sentIn: SentIn(incoming.copyWith(status: TicketStatus.called), undoToken: r.undo),
          sentInSeq: state.sentInSeq + 1,
        ),
      );
    }
    _applyResult(
      r,
      done: incoming == null ? DeskNotice.outDone : DeskNotice.called,
      subject: incoming == null ? null : ticketLabel(incoming),
    );
  }

  /// "Went in ✓" for a called patient: in the room now (the patient inside, if any, is out).
  Future<void> wentIn(String ticketId) async {
    final DeskSnapshot? s = state.snapshot;
    final TicketEntity? t = s?.tickets.where((TicketEntity x) => x.id == ticketId).firstOrNull;
    if (s == null || t == null) {
      _notice(DeskNotice.changed);
      return;
    }
    final NextInPlan plan = planWentIn(s, ticketId, rule: state.settingsOf(t.doctorId).queueRule);
    _applyResult(await repo.applyNextIn(plan), done: DeskNotice.wentIn, subject: ticketLabel(t));
  }

  /// "Out": the patient in the room is done and nobody goes in.
  Future<void> out(String doctorId) async {
    final String? shown = state.snapshot?.inRoomOf(doctorId)?.id;
    if (shown == null) {
      _notice(DeskNotice.changed);
      return;
    }
    _applyResult(await repo.out(doctorId, shown), done: DeskNotice.outDone);
  }

  /// Undo within the 5-second window. Returns whether the move was reversed. [token] undoes that
  /// room change (the call bar's "Not here"); by default the last one.
  Future<bool> undo({String? token}) async {
    token ??= state.undoToken;
    final Future<UndoOutcome> Function()? last = undoLast;
    if (token == null && last != null) {
      final UndoOutcome o = await last();
      if (!isClosed) {
        _notice(switch (o.kind) {
          UndoKind.done => DeskNotice.undone,
          UndoKind.nothing => DeskNotice.nothingToUndo,
          UndoKind.tooOld => DeskNotice.undoTooOld,
          UndoKind.changed => DeskNotice.undoChanged,
        }, subject: undoWhat(o));
      }
      return o.ok;
    }
    if (token == null) {
      // Never silent (review E, B7): say there is nothing to undo and where corrections live.
      _notice(DeskNotice.nothingToUndo);
      return false;
    }
    if (token == state.undoToken) {
      _undoTimer?.cancel();
      emit(state.copyWith(undoToken: () => null));
    }
    final bool ok = await repo.undo(token);
    if (!ok) {
      _notice(DeskNotice.changed);
    }
    return ok;
  }

  /// "Not here" for a called patient: back in the line after the next one (the queue's
  /// "call later"). False when not offered or the patient is no longer called.
  Future<bool> callLater(String ticketId) async {
    final DeskSnapshot? s = state.snapshot;
    final SetTicketStageUsecase? u = setTicketStageUsecase;
    final TicketEntity? t = s?.tickets.where((TicketEntity x) => x.id == ticketId).firstOrNull;
    if (s == null || u == null || t == null) {
      return false;
    }
    final QueueRule rule = state.settingsOf(t.doctorId).queueRule;
    return _ok(
      u(
        params: StageParams(
          member: member,
          ticket: t,
          stage: TicketStage.calledLater,
          ordered: QueueLine.waiting(s.tickets, t.doctorId, rule, s.clinicMinute),
          rule: rule,
          clinicMinute: s.clinicMinute,
        ),
      ),
    );
  }

  /// "Not here ✗" for the called patient [ticketId]: back in the line after the clinic's N patients
  /// (or as [choice] says on the second miss) and, when the doctor takes patients now, the next one
  /// is called in the same step. Returns the Undo token, or null when nothing was done.
  Future<String?> notHere(
    String ticketId, {
    NotHereChoice choice = NotHereChoice.backAfterN,
  }) async {
    final DeskSnapshot? s = state.snapshot;
    final NotHereUsecase? u = notHereUsecase;
    final TicketEntity? t = s?.tickets.where((TicketEntity x) => x.id == ticketId).firstOrNull;
    if (s == null || t == null) {
      return null;
    }
    if (u == null) {
      return await callLater(ticketId) ? '' : null;
    }
    final QueueRule rule = state.settingsOf(t.doctorId).queueRule;
    final NextInPlan? next = s.canTakeNext(t.doctorId)
        ? planNext(
            tickets: s.tickets,
            doctorId: t.doctorId,
            expectedInRoomTicketId: s.inRoomOf(t.doctorId)?.id,
            rule: rule,
            clinicMinute: s.clinicMinute,
            signalReady: s.signalOf(t.doctorId) != null,
            finishRoom: false,
            skip: t.id,
          )
        : null;
    final Either<Failure, NextInResult> r = await u(
      params: NotHereParams(
        member: member,
        ticket: t,
        ordered: QueueLine.waiting(s.tickets, t.doctorId, rule, s.clinicMinute),
        choice: choice,
        afterN: s.notHereAfter,
        rule: rule,
        clinicMinute: s.clinicMinute,
        callNext: next,
      ),
    );
    if (isClosed) {
      return null;
    }
    return r.fold(
      (Failure f) {
        emit(state.copyWith(failure: () => f));
        return null;
      },
      (NextInResult x) {
        if (x is! Done) {
          _notice(DeskNotice.changed);
          return null;
        }
        final TicketEntity? called = next?.incoming;
        if (called != null && called.id != t.id) {
          emit(
            state.copyWith(
              sentIn: SentIn(called.copyWith(status: TicketStatus.called), undoToken: x.undo),
              sentInSeq: state.sentInSeq + 1,
            ),
          );
        }
        return x.undo;
      },
    );
  }

  /// The last step done on [ticketId] today (null when none, or on a failure).
  Future<LastStep?> lastStepOf(String ticketId) async {
    final LastStepUsecase? u = lastStepUsecase;
    if (u == null) {
      return null;
    }
    return (await u(params: ticketId)).getOrElse(() => null);
  }

  /// "Undo last step" on [ticketId]: reverts [step] if it is still the last one. False on a
  /// failure (kept in the state for the page's toast).
  Future<bool> undoStep(String ticketId, LastStep step) => _ok<LastStep>(
    undoLastStepUsecase!(
      params: UndoStepParams(member: member, ticketId: ticketId, expectedKey: step.key),
    ),
  );

  /// [Arrived] for a booked patient. A phone-booked contact must complete their profile first.
  Future<ArrivedOutcome> arrived(String appointmentId) async {
    final DeskSnapshot? s = state.snapshot;
    if (s == null) {
      return ArrivedOutcome.failed;
    }
    AppointmentEntity? a;
    for (final AppointmentEntity x in s.appts) {
      if (x.id == appointmentId) {
        a = x;
      }
    }
    if (a == null) {
      return ArrivedOutcome.failed;
    }
    if (s.needsCompletion.contains(a.contactId)) {
      return ArrivedOutcome.needsProfile;
    }
    final Either<Failure, TicketEntity> r = await arriveUsecase(
      params: ArriveParams(member: member, appointment: a, settings: state.settingsOf(a.doctorId)),
    );
    return r.fold((Failure f) {
      emit(state.copyWith(failure: () => f));
      return ArrivedOutcome.failed;
    }, (_) => ArrivedOutcome.arrived);
  }

  /// Runs the one primary action of a list item. Returns the item when the page must open
  /// something (a profile form, the conflict, the approval, the cash drawer…); `null` when done here.
  Future<DoNowItem?> act(DoNowItem item) async {
    switch (item.action) {
      case DoNowAction.nextIn:
        await nextIn(
          item.kind == DoNowKind.doctorReady || item.kind == DoNowKind.roomEmpty
              ? item.subjectId
              : '',
        );
        return null;
      case DoNowAction.arrived:
        final ArrivedOutcome o = await arrived(item.subjectId);
        return o == ArrivedOutcome.needsProfile ? item : null;
      case DoNowAction.finishMoney:
        await finishMoney(item);
        return null;
      case DoNowAction.doctorArrived:
        await doctorArrived(item.subjectId);
        return null;
      case DoNowAction.collect:
      case DoNowAction.checkout:
      case DoNowAction.call:
      case DoNowAction.seeQueue:
      case DoNowAction.completeProfile:
      case DoNowAction.openConflict:
      case DoNowAction.openApproval:
      case DoNowAction.openReview:
      case DoNowAction.confirm:
      case DoNowAction.openCash:
      case DoNowAction.openAbsence:
      case DoNowAction.openCalls:
      case DoNowAction.taskDone:
      case DoNowAction.openConversation:
      case DoNowAction.callDone:
      case DoNowAction.confirmNumber:
      case DoNowAction.openProfile:
      case DoNowAction.sendByHand:
      case DoNowAction.flowCallDone:
      case DoNowAction.webRequestBook:
      case DoNowAction.webRequestConfirm:
        return item;
    }
  }

  /// «وصل» on the attendance card: today's arrival of [doctorId] at this branch (phase 2).
  Future<void> doctorArrived(String doctorId) async {
    final MarkDoctorArrivedUsecase? u = markArrivedUsecase;
    if (u == null) {
      return;
    }
    final ClinicNow now = ClinicTime.at(clock.now(), ClinicTime.clinicZone);
    final Either<Failure, Unit> r = await u(
      params: (member: member, doctorId: doctorId, branchId: branchId, date: _day(now.date)),
    );
    if (!isClosed) {
      r.fold((Failure f) => emit(state.copyWith(failure: () => f)), (_) {});
    }
  }

  // ---- message lines (specs/016 US5, US6) ---------------------------------------------------

  MessageDuties get _messages => state.duties?.messages ?? MessageDuties.none;

  /// The conversation a line opens: its own, or a hot lead's latest.
  String? conversationOf(DoNowItem item) => switch (item.kind) {
    DoNowKind.reply ||
    DoNowKind.windowClosing ||
    DoNowKind.confirmNumber ||
    DoNowKind.checkRating => item.subjectId,
    DoNowKind.hotLead => _messages.hotLead(item.subjectId)?.conversationId,
    _ => null,
  };

  /// The person of a flow's call (specs/017), for **Open profile**.
  String? flowCallContact(DoNowItem item) => _messages.flowCall(item.subjectId)?.contactId;

  /// The website request of a «طلب من الموقع» line (specs/024).
  WebRequestDuty? webRequestOf(DoNowItem item) => _messages.webRequest(item.subjectId);

  /// The manual message of a "Send by hand" line.
  ManualDuty? manualOf(DoNowItem item) => _messages.manualMessage(item.subjectId);

  static Failure? _failure(Either<Failure, Unit> r) => r.fold((Failure f) => f, (_) => null);

  /// The outcomes dialog of a hot lead: the event is kept first (offline too); "Not interested"
  /// then stops messages and "Wrong number" marks the number without WhatsApp, both online.
  /// [recorded] is false when nothing was kept; [effect] says why the online part did not happen.
  Future<({bool recorded, Failure? effect})> recordOutcome(
    DoNowItem item,
    MessageOutcome outcome, {
    String? note,
  }) async {
    final DeskMessageActions? a = messageActions;
    if (a == null) {
      return (recorded: false, effect: null);
    }
    // A flow's call (specs/017) is about its task: the person is the task's.
    // A website request (specs/024) is a task of the same table: its outcome goes on the task too.
    final bool webRequest = item.kind == DoNowKind.webRequest;
    final bool flowCall = item.kind == DoNowKind.flowCall || webRequest;
    final String contactId = webRequest
        ? (_messages.webRequest(item.subjectId)?.contactId ?? '')
        : item.kind == DoNowKind.flowCall
        ? (_messages.flowCall(item.subjectId)?.contactId ?? '')
        : item.subjectId;
    final Either<Failure, Unit> kept = await a.recordOutcome(
      params: MessageOutcomeParams(
        contactId: contactId,
        task: item.kind.value,
        outcome: outcome,
        note: note,
        conversationId: conversationOf(item),
        flowTaskId: flowCall ? item.subjectId : null,
      ),
    );
    if (kept.isLeft()) {
      return (recorded: false, effect: _failure(kept));
    }
    final String n = (note ?? '').trim();
    final Either<Failure, Unit>? effect = switch (outcome) {
      MessageOutcome.notInterested => await a.setDoNotMessage(
        params: DoNotMessageParams(
          contactId: contactId,
          value: true,
          reason: n.isEmpty ? MessageOutcome.notInterested.value : n,
        ),
      ),
      MessageOutcome.wrongNumber => await a.setWaState(
        params: WaStateParams(contactId: contactId, state: WaState.none),
      ),
      _ => null,
    };
    return (recorded: true, effect: effect == null ? null : _failure(effect));
  }

  /// "Is 0100… their number?" Yes / No (online).
  Future<Failure?> answerNumber(DoNowItem item, {required bool yes}) async {
    final DeskMessageActions? a = messageActions;
    if (a == null) {
      return const NotFoundFailure();
    }
    return _failure(
      await a.answerPendingPhone(
        params: PendingPhoneParams(conversationId: item.subjectId, yes: yes),
      ),
    );
  }

  /// "Looks right" on a "Check the rating" line (specs/017 T049): the low-confidence rating joins the temperature;
  /// the line leaves once the row says checked (works offline).
  Future<Failure?> ratingLooksRight(DoNowItem item) async {
    final MarkRatingCheckedUsecase? u = messageActions?.markRatingChecked;
    if (u == null) {
      return const NotFoundFailure();
    }
    return _failure(await u(params: item.subjectId));
  }

  /// "Has no WhatsApp" on an "Update number" line: reception confirms it (online); the line
  /// leaves once the clinic has it.
  Future<Failure?> confirmNoWhatsapp(DoNowItem item) async {
    final DeskMessageActions? a = messageActions;
    if (a == null) {
      return const NotFoundFailure();
    }
    return _failure(
      await a.setWaState(
        params: WaStateParams(contactId: item.subjectId, state: WaState.none),
      ),
    );
  }

  /// "Open in WhatsApp" for a message sent by hand (WhatsApp Web in the browser).
  Future<Failure?> openManual(DoNowItem item) async {
    final DeskMessageActions? a = messageActions;
    final ManualDuty? m = manualOf(item);
    if (a == null || m == null) {
      return const NotFoundFailure();
    }
    return _failure(await a.openWhatsapp(params: InboxRules.whatsappLinks(m.phone, m.text)));
  }

  /// "Sent" or "Has no WhatsApp" after WhatsApp opened (kept on this PC, sent when online).
  Future<Either<Failure, Unit>> finishManual(
    String messageId, {
    required bool sent,
    bool notSent = false,
  }) async {
    final DeskMessageActions? a = messageActions;
    if (a == null) {
      return const Left<Failure, Unit>(NotFoundFailure());
    }
    return a.finishManual(
      params: FinishManualParams(messageId: messageId, sent: sent, notSent: notSent),
    );
  }

  // ---- the phone call's outcomes ------------------------------------------------------------

  bool get canCancel => cancelUsecase != null;

  bool get canChangeTime => rescheduleUsecase != null && watchFreeTimesUsecase != null;

  Future<bool> _ok<T>(Future<Either<Failure, T>> f) async {
    final Either<Failure, T> r = await f;
    return r.fold((Failure e) {
      if (!isClosed) {
        emit(state.copyWith(failure: () => e));
      }
      return false;
    }, (_) => true);
  }

  /// The patient answered: the booking is confirmed. `noAnswer` is kept on the booking too.
  Future<bool> confirmCall(AppointmentEntity a, ConfirmOutcome outcome) async {
    final RecordConfirmCallUsecase? u = confirmCallUsecase;
    if (u == null) {
      return false;
    }
    return _ok<Unit>(
      u(
        params: ConfirmCallParams(member: member, appointment: a, outcome: outcome),
      ),
    );
  }

  /// Cancels a booking; the usecase refuses without a reason.
  Future<bool> cancel(AppointmentEntity a, ({String code, String text}) reason) async {
    final CancelAppointmentUsecase? u = cancelUsecase;
    if (u == null) {
      return false;
    }
    return _ok<Unit>(
      u(
        params: CancelParams(
          member: member,
          appointment: a,
          reasonCode: reason.code,
          reasonText: reason.text,
        ),
      ),
    );
  }

  /// The doctor's free times on [day] for moving [a].
  Stream<List<FreeTime>> freeTimes(AppointmentEntity a, DateTime day) {
    final WatchFreeTimesUsecase? u = watchFreeTimesUsecase;
    if (u == null) {
      return const Stream<List<FreeTime>>.empty();
    }
    final ClinicNow now = ClinicTime.at(clock.now(), ClinicTime.clinicZone);
    final int length = (a.startsMin != null && a.endsMin != null)
        ? (a.endsMin! - a.startsMin!) % (24 * 60)
        : 0;
    return u(
      params: FreeTimesParams(
        doctorId: a.doctorId,
        branchId: a.branchId,
        day: day,
        minutes: length,
        notBeforeMin: day == now.date ? now.minutes : null,
      ),
    ).map((Either<Failure, List<FreeTime>> r) => r.getOrElse(() => const <FreeTime>[]));
  }

  Future<bool> reschedule(AppointmentEntity a, DateTime day, int startsMin) async {
    final RescheduleAppointmentUsecase? u = rescheduleUsecase;
    if (u == null) {
      return false;
    }
    return _ok<Unit>(
      u(
        params: RescheduleParams(
          member: member,
          appointment: a,
          date: day,
          startsMin: startsMin,
          settings: state.settingsOf(a.doctorId),
        ),
      ),
    );
  }

  @override
  Future<void> close() async {
    _undoTimer?.cancel();
    _tick?.cancel();
    await _duties?.cancel();
    await _money?.cancel();
    for (final StreamSubscription<BookingSettings> s in _perDoctor.values) {
      await s.cancel();
    }
    await _snap?.cancel();
    await _settings?.cancel();
    return super.close();
  }
}
