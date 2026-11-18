import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/booking/domain/rules/doctor_choice.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/call_items/domain/call_items_usecases.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_planner.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';
import 'package:synapse/features/doctor_day/presentation/doctor_day_actions.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

/// Which part of "Dr X today" is open.
enum TodaySheetMode { menu, stopBookings, absence, done }

/// What reception said on the phone call to a patient of the call list.
enum CallMark { told, noAnswer }

class DoctorTodayState {
  const DoctorTodayState({
    this.mode = TodaySheetMode.menu,
    this.emergency = false,
    this.affected = const <AffectedPatient>[],
    this.candidates = const <DoctorOption>[],
    this.places = const <FreePlace>[],
    this.placesLoaded = false,
    this.reason = DayAbsenceReason.emergency,
    this.reasonText = '',
    this.all = const PatientDecision(kind: DecisionKind.otherDoctor),
    this.allWaiting = const PatientDecision(kind: DecisionKind.otherDoctor),
    this.overrides = const <String, PatientDecision>{},
    this.busy = false,
    this.results = const <AppliedChange>[],
    this.calls = const <String, CallMark>{},
    this.callItems = const <String, CallItem>{},
    this.failure,
    this.saved = 0,
    this.board = const DayBoard(),
  });

  /// The branch's day, live: the doctor's override and every doctor's queue.
  final DayBoard board;

  final TodaySheetMode mode;

  /// "Leaving now (emergency)" rather than "Not available today".
  final bool emergency;
  final List<AffectedPatient> affected;

  /// Doctors who can take the patients today, best first (same specialty first).
  final List<DoctorOption> candidates;

  /// The same doctor's next free times or periods, from tomorrow.
  final List<FreePlace> places;
  final bool placesLoaded;
  final DayAbsenceReason reason;
  final String reasonText;

  /// The one decision for every booking still to come, and for every patient already waiting.
  final PatientDecision all;
  final PatientDecision allWaiting;

  /// Per-patient changes, by [AffectedPatient.id].
  final Map<String, PatientDecision> overrides;
  final bool busy;

  /// What Apply did, one row per patient: the call list.
  final List<AppliedChange> results;
  final Map<String, CallMark> calls;

  /// The synced call items of the list, by booking id.
  final Map<String, CallItem> callItems;

  /// The last failure to show (a toast), with [saved] counting successful saves.
  final Failure? failure;
  final int saved;

  /// One decision per patient, as Apply will do it.
  List<(AffectedPatient, PatientDecision?)> get plan => AbsencePlanner.plan(
    patients: affected,
    all: all,
    allWaiting: allWaiting,
    overrides: overrides,
    places: places,
  );

  DoctorTodayState copyWith({
    TodaySheetMode? mode,
    bool? emergency,
    List<AffectedPatient>? affected,
    List<DoctorOption>? candidates,
    List<FreePlace>? places,
    bool? placesLoaded,
    DayAbsenceReason? reason,
    String? reasonText,
    PatientDecision? all,
    PatientDecision? allWaiting,
    Map<String, PatientDecision>? overrides,
    bool? busy,
    List<AppliedChange>? results,
    Map<String, CallMark>? calls,
    Map<String, CallItem>? callItems,
    Failure? failure,
    bool clearFailure = false,
    int? saved,
    DayBoard? board,
  }) => DoctorTodayState(
    board: board ?? this.board,
    mode: mode ?? this.mode,
    emergency: emergency ?? this.emergency,
    affected: affected ?? this.affected,
    candidates: candidates ?? this.candidates,
    places: places ?? this.places,
    placesLoaded: placesLoaded ?? this.placesLoaded,
    reason: reason ?? this.reason,
    reasonText: reasonText ?? this.reasonText,
    all: all ?? this.all,
    allWaiting: allWaiting ?? this.allWaiting,
    overrides: overrides ?? this.overrides,
    busy: busy ?? this.busy,
    results: results ?? this.results,
    calls: calls ?? this.calls,
    callItems: callItems ?? this.callItems,
    failure: clearFailure ? null : (failure ?? this.failure),
    saved: saved ?? this.saved,
  );
}

/// "Dr X today" (specs/011, first slice): stop new bookings, mark the doctor not available and
/// decide for every patient still to be seen, then the call list.
class DoctorTodayCubit extends Cubit<DoctorTodayState> {
  DoctorTodayCubit({
    required this.actions,
    required this.doctor,
    required this.branchId,
    required this.others,
    required DayBoard board,
  }) : super(DoctorTodayState(board: board));

  final DoctorDayActions actions;
  final DoctorEntity doctor;
  final String branchId;

  /// The other doctors working today at the branch.
  final List<DoctorEntity> others;

  StreamSubscription<Either<Failure, List<AffectedPatient>>>? _affected;
  StreamSubscription<Either<Failure, DayBoard>>? _board;
  StreamSubscription<Either<Failure, List<CallItem>>>? _items;

  DayBoard get board => state.board;

  ClinicNow get now => ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone);

  String get today {
    final DateTime d = now.date;
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  void start() {
    _board = actions.watchBoard(params: (branchId: branchId, date: today)).listen((
      Either<Failure, DayBoard> r,
    ) {
      if (!isClosed) {
        r.fold((_) {}, (DayBoard b) => emit(state.copyWith(board: b)));
      }
    });
    _affected = actions
        .watchAffected(params: (doctorId: doctor.id, branchId: branchId, date: today))
        .listen((Either<Failure, List<AffectedPatient>> r) {
          if (isClosed) {
            return;
          }
          r.fold(
            (Failure f) => emit(state.copyWith(failure: f)),
            (List<AffectedPatient> l) => emit(state.copyWith(affected: l)),
          );
        });
  }

  void back() => emit(state.copyWith(mode: TodaySheetMode.menu, clearFailure: true));

  void openStopBookings() =>
      emit(state.copyWith(mode: TodaySheetMode.stopBookings, clearFailure: true));

  /// Opens the absence flow and loads who can take the patients and the doctor's next free places.
  Future<void> openAbsence({required bool emergency}) async {
    emit(
      state.copyWith(
        mode: TodaySheetMode.absence,
        emergency: emergency,
        reason: emergency ? DayAbsenceReason.emergency : DayAbsenceReason.sick,
        clearFailure: true,
      ),
    );
    await Future.wait(<Future<void>>[_loadCandidates(), _loadPlaces()]);
  }

  Future<void> _loadCandidates() async {
    final ClinicNow n = now;
    final List<DoctorEntity> open = <DoctorEntity>[
      for (final DoctorEntity d in others)
        if (d.id != doctor.id && _takesPatients(board.statusOf(d.id))) d,
    ];
    final Map<String, List<DayChoice>> days = <String, List<DayChoice>>{};
    for (final DoctorEntity d in open) {
      final Either<Failure, List<DayChoice>> r = await actions
          .dayChoices(
            params: DayChoicesParams(
              doctorId: d.id,
              branchId: branchId,
              from: n.date,
              minutes: 0,
              nowMin: n.minutes,
              days: 1,
            ),
          )
          .first;
      days[d.id] = r.getOrElse(() => const <DayChoice>[]);
    }
    final Map<String, int> waiting = <String, int>{
      for (final DoctorEntity d in open) d.id: board.loadOf(d.id).waiting,
    };
    final bool onlyWaiting =
        state.affected.isNotEmpty && state.affected.every((AffectedPatient a) => a.isWaiting);
    // Specialty first: the absent doctor's specialty, then every other doctor on shift today.
    final DoctorPicker same = DoctorPicker(
      doctors: open,
      today: n.date,
      departmentId: doctor.departmentId,
      days: days,
      waiting: waiting,
      walkIn: onlyWaiting,
    );
    final DoctorPicker rest = DoctorPicker(
      doctors: open,
      today: n.date,
      todayOnly: true,
      days: days,
      waiting: waiting,
      walkIn: onlyWaiting,
    );
    final List<DoctorOption> first = same.rows;
    final Set<String> seen = <String>{for (final DoctorOption o in first) o.doctor.id};
    final List<DoctorOption> list = <DoctorOption>[
      ...first.where((DoctorOption o) => o.worksToday),
      for (final DoctorOption o in rest.rows)
        if (!seen.contains(o.doctor.id)) o,
    ];
    if (isClosed) {
      return;
    }
    final String? best = list.isEmpty ? null : list.first.doctor.id;
    emit(
      state.copyWith(
        candidates: list,
        all: state.all.kind == DecisionKind.otherDoctor && state.all.doctorId == null
            ? PatientDecision(kind: DecisionKind.otherDoctor, doctorId: best)
            : null,
        allWaiting:
            state.allWaiting.kind == DecisionKind.otherDoctor && state.allWaiting.doctorId == null
            ? PatientDecision(kind: DecisionKind.otherDoctor, doctorId: best)
            : null,
      ),
    );
  }

  static bool _takesPatients(DoctorDayStatus? s) =>
      s == null || (s.kind != DayStatusKind.absent && s.kind != DayStatusKind.closed);

  Future<void> _loadPlaces() async {
    final DateTime t = now.date;
    final Either<Failure, List<FreePlace>> r = await actions.nextPlaces(
      params: NextPlacesParams(
        doctorId: doctor.id,
        branchId: branchId,
        from: DateTime(t.year, t.month, t.day + 1),
      ),
    );
    if (isClosed) {
      return;
    }
    emit(state.copyWith(places: r.getOrElse(() => const <FreePlace>[]), placesLoaded: true));
  }

  void setReason(DayAbsenceReason r) => emit(state.copyWith(reason: r));

  void setReasonText(String t) => emit(state.copyWith(reasonText: t));

  void setAll(PatientDecision d) => emit(state.copyWith(all: d));

  void setAllWaiting(PatientDecision d) => emit(state.copyWith(allWaiting: d));

  /// A per-patient change; null goes back to the decision for all.
  void setOverride(String patientId, PatientDecision? d) {
    final Map<String, PatientDecision> o = Map<String, PatientDecision>.of(state.overrides);
    if (d == null) {
      o.remove(patientId);
    } else {
      o[patientId] = d;
    }
    emit(state.copyWith(overrides: o));
  }

  /// Saves "Stop new bookings today", "Back today" and the like. True when saved.
  Future<bool> saveStatus(DoctorDayStatus s) async {
    emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> r = await actions.setStatus(
      params: (member: actions.member, status: s),
    );
    if (isClosed) {
      return false;
    }
    return r.fold(
      (Failure f) {
        emit(state.copyWith(busy: false, failure: f));
        return false;
      },
      (_) {
        emit(state.copyWith(busy: false, mode: TodaySheetMode.menu, saved: state.saved + 1));
        return true;
      },
    );
  }

  /// The override for today with the doctor and branch filled in.
  DoctorDayStatus statusOf(
    DayStatusKind kind, {
    int? max,
    int? leavesAtMin,
    DayAbsenceReason? reason,
    String? text,
  }) => DoctorDayStatus(
    doctorId: doctor.id,
    branchId: branchId,
    date: today,
    kind: kind,
    maxBookings: max,
    leavesAtMin: leavesAtMin,
    reason: reason,
    reasonText: text,
  );

  /// Marks the doctor not available today, then applies every patient's decision. [writtenReason]
  /// is the text written on each change ("Doctor absent – emergency").
  Future<void> apply(String writtenReason) async {
    emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> marked = await actions.setStatus(
      params: (
        member: actions.member,
        status: statusOf(
          DayStatusKind.absent,
          reason: state.reason,
          text: state.reasonText.trim().isEmpty ? null : state.reasonText.trim(),
        ),
      ),
    );
    if (isClosed) {
      return;
    }
    if (marked.isLeft()) {
      emit(state.copyWith(busy: false, failure: marked.fold((Failure f) => f, (_) => null)));
      return;
    }
    final ClinicNow n = now;
    final List<(AffectedPatient, PatientDecision)> decided = <(AffectedPatient, PatientDecision)>[
      for (final (AffectedPatient a, PatientDecision? d) in state.plan)
        if (d != null) (a, d),
    ];
    final Either<Failure, List<AppliedChange>> r = await actions.apply(
      params: ApplyAbsenceParams(
        member: actions.member,
        branchId: branchId,
        today: n.date,
        nowMin: n.minutes,
        reasonText: writtenReason,
        decisions: decided,
      ),
    );
    if (isClosed) {
      return;
    }
    final List<AppliedChange>? done = r.fold((Failure f) {
      emit(state.copyWith(busy: false, failure: f));
      return null;
    }, (List<AppliedChange> d) => d);
    if (done == null) {
      return;
    }
    emit(
      state.copyWith(busy: false, mode: TodaySheetMode.done, results: done, saved: state.saved + 1),
    );
    await _openCalls(done);
  }

  /// The call list becomes call items on every PC ("Do now"), and this sheet follows them.
  Future<void> _openCalls(List<AppliedChange> done) async {
    final OpenCallItemsUsecase? open = actions.openCalls;
    final WatchDoctorDayCallItemsUsecase? watch = actions.watchCalls;
    if (open == null || watch == null || done.isEmpty) {
      return;
    }
    final Either<Failure, Unit> r = await open(
      params: (
        member: actions.member,
        drafts: <CallItemDraft>[for (final AppliedChange c in done) _draft(c)],
      ),
    );
    if (isClosed || r.isLeft()) {
      return;
    }
    await _items?.cancel();
    _items = watch(params: (branchId: branchId, doctorId: doctor.id, date: today)).listen((
      Either<Failure, List<CallItem>> r,
    ) {
      if (isClosed) {
        return;
      }
      r.fold((_) {}, (List<CallItem> items) {
        final Map<String, CallItem> byAppt = <String, CallItem>{
          for (final CallItem i in items) i.appointment.id: i,
        };
        final Map<String, CallMark> marks = <String, CallMark>{...state.calls};
        for (final AppliedChange c in state.results) {
          final CallItem? i = byAppt[c.patient.appointment.id];
          if (i == null) {
            continue;
          }
          if (i.told) {
            marks[c.patient.id] = CallMark.told;
          } else if (i.noAnswers > 0) {
            marks[c.patient.id] = CallMark.noAnswer;
          }
        }
        emit(state.copyWith(calls: marks, callItems: byAppt));
      });
    });
  }

  CallItemDraft _draft(AppliedChange c) {
    final DateTime? d = c.day;
    return CallItemDraft(
      appointment: c.patient.appointment,
      date: today,
      doctorId: doctor.id,
      change: !c.done
          ? CallChange.notChanged
          : switch (c.decision.kind) {
              DecisionKind.cancel => CallChange.cancelled,
              DecisionKind.sendHome => CallChange.sentHome,
              DecisionKind.otherDoctor => CallChange.otherDoctor,
              DecisionKind.sameDoctorLater => CallChange.later,
            },
      newDoctorId: c.done ? c.doctorId : null,
      newDate: c.done && d != null ? _iso(d) : null,
      newStartsMin: c.done ? c.startsMin : null,
    );
  }

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// "Told" or "No answer": kept on the call item, so every PC sees it (a "Told" anywhere wins).
  Future<void> markCall(String patientId, CallMark m) async {
    emit(state.copyWith(calls: <String, CallMark>{...state.calls, patientId: m}));
    final RecordCallTryUsecase? record = actions.recordCall;
    String? appt;
    for (final AppliedChange c in state.results) {
      if (c.patient.id == patientId) {
        appt = c.patient.appointment.id;
      }
    }
    final CallItem? item = appt == null ? null : state.callItems[appt];
    if (record == null || item == null) {
      return;
    }
    final Either<Failure, Unit> r = await record(
      params: RecordCallTryParams(
        item: item,
        outcome: m == CallMark.told ? CallTryOutcome.told : CallTryOutcome.noAnswer,
      ),
    );
    if (!isClosed && r.isLeft()) {
      emit(state.copyWith(failure: r.fold((Failure f) => f, (_) => null)));
    }
  }

  @override
  Future<void> close() async {
    await _items?.cancel();
    await _affected?.cancel();
    await _board?.cancel();
    return super.close();
  }
}
