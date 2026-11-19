import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/desk/domain/desk_snapshot.dart';
import 'package:synapse/features/guide/domain/today_entities.dart';
import 'package:synapse/features/guide/domain/today_usecases.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';
import 'package:synapse/features/guide/domain/flow_def.dart';
import 'package:synapse/features/guide/domain/guide_card.dart';
import 'package:synapse/features/guide/domain/guide_engine.dart';
import 'package:synapse/features/guide/domain/guide_facts.dart';
import 'package:synapse/features/guide/domain/guide_repo.dart';
import 'package:synapse/features/guide/domain/guide_settings.dart';
import 'package:synapse/features/guide/domain/guide_usecases.dart';
import 'package:synapse/features/guide/domain/late_doctors.dart';
import 'package:synapse/features/queue/domain/entities/ticket_entity.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';

/// A card that went away before it was finished (the booking was cancelled, the patient left).
class ClosedNote extends Equatable {
  const ClosedNote({required this.id, required this.name, required this.at});

  final String id;
  final String name;
  final DateTime at;

  @override
  List<Object?> get props => <Object?>[id, name, at];
}

class NextStepsState extends Equatable {
  const NextStepsState({
    this.loaded = false,
    this.cards = const <GuideCard>[],
    this.notes = const <ClosedNote>[],
    this.failure,
  });

  final bool loaded;
  final List<GuideCard> cards;
  final List<ClosedNote> notes;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[loaded, cards, notes, failure];
}

/// "Next steps" (specs/013): joins the desk's live data with the guide's own (ticks, settings, who
/// else is on duty) and runs the engine on every change, at most every [debounce].
class NextStepsCubit extends Cubit<NextStepsState> {
  NextStepsCubit({
    required this.loadFlows,
    required this.watchMarks,
    required this.watchSettings,
    required this.watchOthers,
    required this.markUsecase,
    required this.watchToday,
    required this.now,
    this.watchMoney,
    this.watchPractice,
    this.practising = false,
    this.debounce = const Duration(milliseconds: 150),
  }) : super(const NextStepsState());

  final LoadFlowsUsecase loadFlows;
  final WatchGuideMarksUsecase watchMarks;
  final WatchGuideSettingsUsecase watchSettings;
  final WatchOthersPermissionsUsecase watchOthers;
  final MarkStepUsecase markUsecase;
  final WatchTodayScreenUsecase watchToday;
  final WatchMoneySettingsUsecase? watchMoney;
  final WatchPracticeCountsUsecase? watchPractice;
  final bool practising;
  final DateTime Function() now;
  final Duration debounce;

  /// How long a "card closed" note stays.
  static const Duration noteFor = Duration(minutes: 10);

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];
  Timer? _timer;
  FlowDefs? _defs;
  Map<String, GuideMark> _marks = const <String, GuideMark>{};
  GuideSettings _settings = const GuideSettings();
  Set<String> _others = const <String>{};
  TodayData _today = const TodayData();
  bool _feeOnArrival = true;
  PracticeCounts? _practiceStart;
  PracticeCounts _practiceNow = const PracticeCounts();
  DeskState? _desk;
  GuideCashFacts _cash = const GuideCashFacts();
  GuideAccess _access = const GuideAccess();
  DateTime? _lastContact;
  int _issues = 0;
  int? _licenceDays;
  String Function(int minor) _money = (int m) => '${m / 100}';
  String? _branchId;

  /// The required steps of the shipped flows (a skip on them is refused).
  Set<String> get requiredSteps => _defs?.requiredSteps ?? const <String>{};

  Future<void> start() async {
    final Either<Failure, FlowDefs> r = await loadFlows(params: const NoParams());
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(NextStepsState(loaded: true, failure: f)),
      (FlowDefs d) => _defs = d,
    );
    void on<T>(Stream<Either<Failure, T>> s, void Function(T) set) {
      _subs.add(
        s.listen(
          (Either<Failure, T> e) => e.fold((_) {}, (T v) {
            set(v);
            _schedule();
          }),
        ),
      );
    }

    on<Map<String, GuideMark>>(
      watchMarks(params: const NoParams()),
      (Map<String, GuideMark> v) => _marks = v,
    );
    on<GuideSettings>(watchSettings(params: const NoParams()), (GuideSettings v) => _settings = v);
    on<Set<String>>(watchOthers(params: const NoParams()), (Set<String> v) => _others = v);
    on<TodayData>(watchToday(params: const NoParams()), (TodayData v) => _today = v);
    if (watchMoney != null) {
      on<MoneySettings>(
        watchMoney!(params: const NoParams()),
        (MoneySettings v) => _feeOnArrival = v.feeDueOnArrival,
      );
    }
    if (practising && watchPractice != null) {
      on<PracticeCounts>(watchPractice!(params: const NoParams()), (PracticeCounts v) {
        _practiceStart ??= v;
        _practiceNow = v;
      });
    }
    _schedule();
  }

  /// The desk's state (attention items, snapshot, per-doctor settings), from the desk cubit.
  void desk(DeskState s) {
    _desk = s;
    _schedule();
  }

  void cash(GuideCashFacts c) {
    if (c != _cash) {
      _cash = c;
      _schedule();
    }
  }

  void access(GuideAccess a, {String? branchId}) {
    _access = a;
    _branchId = branchId;
    _schedule();
  }

  void sync({DateTime? lastContact, int issues = 0}) {
    _lastContact = lastContact;
    _issues = issues;
    _schedule();
  }

  void licence(int? daysLeft) {
    _licenceDays = daysLeft;
    _schedule();
  }

  void money(String Function(int minor) f) {
    _money = f;
    _schedule();
  }

  /// Ticks (or skips, or un-ticks) a step of [card].
  Future<Either<Failure, dynamic>> mark(
    GuideCard card,
    GuideStep step, {
    bool skipped = false,
    bool undo = false,
  }) {
    final FlowDef? f = _defs?.byKey(card.flow);
    return markUsecase(
      params: MarkStepParams(
        flow: card.flow,
        step: step.key,
        subjectKind: f?.subjectKind ?? 'member_day',
        subjectId: card.subject.id,
        skipped: skipped,
        undo: undo,
      ),
    );
  }

  /// The practice run ended (start for real): its card goes.
  bool _practiceEnded = false;
  void practiceEnded() {
    _practiceEnded = true;
    _schedule();
  }

  void _schedule() {
    if (isClosed) {
      return;
    }
    _timer?.cancel();
    _timer = Timer(debounce, _rebuild);
  }

  /// Runs at once (tests, and the first build).
  void rebuildNow() => _rebuild();

  void _rebuild() {
    final FlowDefs? defs = _defs;
    if (isClosed || defs == null) {
      return;
    }
    final DeskState? d = _desk;
    final DeskSnapshot? snap = d?.snapshot;
    final DateTime t = now();
    final GuideFacts facts = GuideFacts(
      now: t,
      money: _money,
      branchId: _branchId,
      today: _today,
      attention: d?.doNow ?? const [],
      urgentTickets: <String>{
        for (final TicketEntity x in snap?.tickets ?? const <TicketEntity>[])
          if (x.urgent) x.id,
      },
      needsCompletion: snap?.needsCompletion ?? const <String>{},
      feeOnArrival: _feeOnArrival,
      workModes: <String, String>{
        if (d != null && snap != null)
          for (final DoctorLite doc in snap.doctors) doc.id: d.workModeOf(doc.id),
      },
      followUps: <String, bool>{
        if (d != null && snap != null)
          for (final DoctorLite doc in snap.doctors)
            doc.id:
                d.settingsOf(doc.id).followUpMode != 'none' &&
                d.settingsOf(doc.id).followUpDays > 0,
      },
      cash: _cash,
      lastContactAt: _lastContact,
      licenceDaysLeft: _licenceDays,
      openSyncIssues: _issues,
      lateDoctors: snap == null
          ? const <GuideLateDoctor>[]
          : lateDoctorsOf(snap, lateAfterMin: _settings.doctorLateMin),
      practice: practising && _practiceStart != null
          ? GuidePracticeFacts(start: _practiceStart!, now: _practiceNow, ended: _practiceEnded)
          : null,
      settings: _settings,
      marks: _marks,
      access: GuideAccess(
        memberId: _access.memberId,
        permissions: _access.permissions,
        all: _access.all,
        othersOnDuty: _others,
      ),
    );
    final List<GuideCard> cards = GuideEngine.build(defs, facts);
    emit(NextStepsState(loaded: true, cards: cards, notes: _notes(state.cards, cards, t)));
  }

  /// A visit card that vanished with a required step still open leaves a note for [noteFor].
  List<ClosedNote> _notes(List<GuideCard> before, List<GuideCard> after, DateTime t) {
    final Set<String> still = <String>{for (final GuideCard c in after) c.id};
    final List<ClosedNote> out = <ClosedNote>[
      for (final ClosedNote n in state.notes)
        if (t.difference(n.at) < noteFor && !still.contains(n.id)) n,
    ];
    for (final GuideCard c in before) {
      final bool visit = c.flow == 'patient_arrived' || c.flow == 'patient_left';
      final bool open = c.steps.any((GuideStep s) => s.required && s.open);
      if (visit && open && !still.contains(c.id) && !out.any((ClosedNote n) => n.id == c.id)) {
        // A paid fee closes the card normally; only a card whose subject vanished leaves a note.
        final bool gone = !_today.tickets.any(
          (TodayTicket x) => x.id == c.subject.ticketId && x.owedMinor <= 0,
        );
        if (gone) {
          out.add(ClosedNote(id: c.id, name: c.subject.values['patient'] ?? '', at: t));
        }
      }
    }
    return out;
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
