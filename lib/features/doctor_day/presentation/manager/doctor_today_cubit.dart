import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/booking/domain/rules/doctor_choice.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/call_items/domain/call_items_usecases.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/day_board.dart';
import 'package:synapse/features/doctor_day/domain/entities/money_task.dart';
import 'package:synapse/features/doctor_day/domain/repo/doctor_day_repo.dart';
import 'package:synapse/features/doctor_day/domain/rules/absence_planner.dart';
import 'package:synapse/features/doctor_day/domain/rules/late_planner.dart';
import 'package:synapse/features/doctor_day/domain/rules/money_approvals.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';
import 'package:synapse/features/doctor_day/domain/usecases/money_task_usecases.dart';
import 'package:synapse/features/doctor_day/presentation/doctor_day_actions.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/rules/day_status_rules.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:uuid/uuid.dart';

/// Which part of "Dr X today" is open.
enum TodaySheetMode { menu, stopBookings, absence, late, done }

/// What reception said on the phone call to a patient of the call list.
enum CallMark { told, noAnswer }

/// The money of one moved or sent-home patient who paid on arrival.
class MoneyCase {
  const MoneyCase({
    required this.paid,
    this.newPriceMinor,
    this.done = false,
    this.busy = false,
    this.branchId = '',
    this.waiting,
    this.taskId = '',
  });

  final PaidVisit paid;

  /// The money step's own id: the rows it writes take their ids from it ([MoneyRowIds]), and it is
  /// the synced row's id once a manager is asked.
  final String taskId;

  MoneyRowIds get ids => MoneyRowIds(taskId);

  /// The booking's branch (where a manager's approval is asked).
  final String branchId;

  /// The choice sent to a manager and not approved yet; it runs by itself once approved.
  final MoneyChoice? waiting;

  /// The new doctor's price, when it differs from what was paid; null when sent home.
  final int? newPriceMinor;
  final bool done;
  final bool busy;

  /// What the new doctor costs more (positive) or less (negative) than what was paid.
  int get differenceMinor => newPriceMinor == null ? 0 : newPriceMinor! - paid.paidMinor;

  MoneyCase copyWith({bool? done, bool? busy, MoneyChoice? waiting, bool clearWaiting = false}) =>
      MoneyCase(
        paid: paid,
        newPriceMinor: newPriceMinor,
        done: done ?? this.done,
        busy: busy ?? this.busy,
        branchId: branchId,
        waiting: clearWaiting ? null : (waiting ?? this.waiting),
        taskId: taskId,
      );
}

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
    this.untilDate,
    this.allBranches = false,
    this.lateMin = 30,
    this.money = const <String, MoneyCase>{},
    this.hereKey = '',
    this.dayDoctors = const <String, List<DoctorOption>>{},
    this.dayBoards = const <String, DayBoard>{},
    this.nowMin,
  });

  /// The branch's day, live: the doctor's override and every doctor's queue.
  final DayBoard board;

  final TodaySheetMode mode;

  /// "Leaving now (emergency)" rather than "Not available today".
  final bool emergency;
  final List<AffectedPatient> affected;

  /// Doctors who can take the patients today, best first (same specialty first).
  final List<DoctorOption> candidates;

  /// The same doctor's next free times or periods, after the last day away.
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

  /// The last day away; null for today only.
  final DateTime? untilDate;

  /// Away at every branch of the doctor, not only this one.
  final bool allBranches;

  /// "Coming late": the minutes chosen.
  final int lateMin;

  /// The money question of each moved or sent-home patient who paid, by [AffectedPatient.id].
  final Map<String, MoneyCase> money;

  /// Today at this branch (`yyyy-MM-dd|branchId`): its doctors are [candidates].
  final String hereKey;

  /// The doctors free on another day or at another branch, by [AbsencePlanner.dayKey]: a booking
  /// of that day and branch can move to one of them ("Another doctor, same day").
  final Map<String, List<DoctorOption>> dayDoctors;

  /// Each other day's (and branch's) overrides and counts, by [AbsencePlanner.dayKey]; today here
  /// is [board].
  final Map<String, DayBoard> dayBoards;

  /// The clinic minute now, for today's leaving times.
  final int? nowMin;

  /// Whether [doctorId]'s day takes [p] (its override: absent, closed, full, or gone by then).
  bool takes(AffectedPatient p, String doctorId) {
    final String key = AbsencePlanner.dayKey(p);
    final DayBoard? b = key == hereKey ? board : dayBoards[key];
    return b == null ||
        AbsencePlanner.takes(p, doctorId, b, nowMin: key == hereKey ? nowMin : null);
  }

  /// The doctors a booking of [p]'s day and branch can move to, best first.
  List<DoctorOption> doctorsFor(AffectedPatient p) {
    final String key = AbsencePlanner.dayKey(p);
    return <DoctorOption>[
      for (final DoctorOption o
          in key == hereKey ? candidates : (dayDoctors[key] ?? const <DoctorOption>[]))
        if (takes(p, o.doctor.id)) o,
    ];
  }

  /// Whether some patients are of another day or branch than today here.
  bool get hasOtherDays => affected.any((AffectedPatient p) => AbsencePlanner.dayKey(p) != hereKey);

  /// Doctor ids by day and branch, for the planner.
  Map<String, List<String>> get dayDoctorIds => <String, List<String>>{
    for (final MapEntry<String, List<DoctorOption>> e in dayDoctors.entries)
      e.key: <String>[for (final DoctorOption o in e.value) o.doctor.id],
    hereKey: <String>[for (final DoctorOption o in candidates) o.doctor.id],
  };

  /// One decision per patient, as Apply will do it.
  List<(AffectedPatient, PatientDecision?)> get plan => AbsencePlanner.plan(
    patients: affected,
    all: all,
    allWaiting: allWaiting,
    overrides: overrides,
    places: places,
    dayDoctors: dayDoctorIds,
    takes: takes,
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
    DateTime? untilDate,
    bool clearUntil = false,
    bool? allBranches,
    int? lateMin,
    Map<String, MoneyCase>? money,
    Map<String, List<DoctorOption>>? dayDoctors,
    Map<String, DayBoard>? dayBoards,
    int? nowMin,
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
    untilDate: clearUntil ? null : (untilDate ?? this.untilDate),
    allBranches: allBranches ?? this.allBranches,
    lateMin: lateMin ?? this.lateMin,
    money: money ?? this.money,
    hereKey: hereKey,
    dayDoctors: dayDoctors ?? this.dayDoctors,
    dayBoards: dayBoards ?? this.dayBoards,
    nowMin: nowMin ?? this.nowMin,
  );
}

/// "Dr X today" (specs/011): stop new bookings, coming late, mark the doctor not available (today
/// or until a date, here or at all his branches) and decide for every patient still to be seen,
/// then the call list with the money of the patients who already paid.
class DoctorTodayCubit extends Cubit<DoctorTodayState> {
  DoctorTodayCubit({
    required this.actions,
    required this.doctor,
    required this.branchId,
    required this.others,
    required DayBoard board,
    this.allBranchIds = const <String>[],
    this.shiftStartMin,
    this.shiftEndMin,
  }) : super(
         DoctorTodayState(
           board: board,
           hereKey:
               '${keyOf(ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone).date)}|$branchId',
           nowMin: ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone).minutes,
         ),
       );

  final DoctorDayActions actions;
  final DoctorEntity doctor;
  final String branchId;

  /// The other doctors working today at the branch.
  final List<DoctorEntity> others;

  /// Every branch of the clinic (a doctor with no branch list works in all of them).
  final List<String> allBranchIds;

  /// The doctor's first start and last end today at this branch (clinic minutes); null when unknown.
  final int? shiftStartMin;
  final int? shiftEndMin;

  /// The longest absence set in one go.
  static const int maxDays = 60;

  StreamSubscription<Either<Failure, List<AffectedPatient>>>? _affected;
  StreamSubscription<Either<Failure, DayBoard>>? _board;
  StreamSubscription<Either<Failure, List<CallItem>>>? _items;

  /// The words written on every change, kept for the money step after Apply.
  String _written = '';

  DayBoard get board => state.board;

  ClinicNow get now => ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone);

  static String keyOf(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  String get today => keyOf(now.date);

  /// The doctor's branches: his list, or every branch, always with this one.
  List<String> get doctorBranchIds => <String>{
    branchId,
    ...?doctor.branchIds,
    if (doctor.branchIds == null) ...allBranchIds,
  }.toList();

  void start() {
    _board = actions.watchBoard(params: (branchId: branchId, date: today)).listen((
      Either<Failure, DayBoard> r,
    ) {
      if (!isClosed) {
        r.fold((_) {}, (DayBoard b) => emit(state.copyWith(board: b)));
      }
    });
    _watchAffected();
  }

  void _watchAffected() {
    unawaited(_affected?.cancel());
    final DateTime? until = state.untilDate;
    _affected = actions
        .watchAffected(
          params: AffectedQuery(
            doctorId: doctor.id,
            branchId: branchId,
            from: today,
            to: until == null ? null : keyOf(until),
            allBranches: state.allBranches,
          ),
        )
        .listen((Either<Failure, List<AffectedPatient>> r) {
          if (isClosed) {
            return;
          }
          r.fold((Failure f) => emit(state.copyWith(failure: f)), (List<AffectedPatient> l) {
            emit(state.copyWith(affected: l));
            unawaited(_loadDayDoctors());
          });
        });
  }

  /// Every active doctor of the clinic, read once ([others] when it cannot be read).
  List<DoctorEntity>? _allDoctors;

  /// Day keys being loaded or loaded, so each day and branch is read once.
  final Set<String> _dayKeys = <String>{};

  /// The doctors of the clinic, for the names of the rows.
  List<DoctorEntity> get allDoctors => _allDoctors ?? others;

  Future<List<DoctorEntity>> _doctors() async {
    final List<DoctorEntity>? known = _allDoctors;
    if (known != null) {
      return known;
    }
    final WatchDoctorsUsecase? watch = actions.watchDoctors;
    List<DoctorEntity> out = others;
    if (watch != null) {
      final Either<Failure, List<DoctorEntity>> r = await watch(params: const WatchDoctorsParams())
          .first;
      out = r.getOrElse(() => others);
    }
    return _allDoctors = <DoctorEntity>[
      for (final DoctorEntity d in out)
        if (d.isActive && d.id != doctor.id) d,
    ];
  }

  /// "Another doctor, same day" for the bookings of another day or branch: the doctors working at
  /// the booking's branch that day with a free time or place left, same specialty first.
  Future<void> _loadDayDoctors() async {
    final List<String> keys = <String>[
      for (final String k in <String>{
        for (final AffectedPatient p in state.affected) AbsencePlanner.dayKey(p),
      })
        if (k != state.hereKey && !_dayKeys.contains(k)) k,
    ];
    if (keys.isEmpty) {
      return;
    }
    _dayKeys.addAll(keys);
    final List<DoctorEntity> all = await _doctors();
    final ClinicNow n = now;
    for (final String key in keys) {
      final int bar = key.indexOf('|');
      final DateTime? day = DateTime.tryParse(key.substring(0, bar));
      final String branch = key.substring(bar + 1);
      if (day == null) {
        continue;
      }
      final DayBoard dayBoard =
          (await actions.watchBoard(params: (branchId: branch, date: key.substring(0, bar))).first)
              .getOrElse(() => const DayBoard());
      final List<DoctorOption> free = <DoctorOption>[];
      for (final DoctorEntity d in all) {
        if (!d.worksIn(branch) ||
            !_takesNew(dayBoard, d.id, nowMin: day == n.date ? n.minutes : null)) {
          continue;
        }
        final Either<Failure, List<DayChoice>> r = await actions
            .dayChoices(
              params: DayChoicesParams(
                doctorId: d.id,
                branchId: branch,
                from: day,
                minutes: 0,
                nowMin: day == n.date ? n.minutes : 0,
                days: 1,
              ),
            )
            .first;
        final List<DayChoice> days = r.getOrElse(() => const <DayChoice>[]);
        if (days.any((DayChoice c) => c.works && (c.free > 0 || c.open))) {
          free.add(DoctorOption.of(doctor: d, days: days, today: day, wanted: day));
        }
      }
      // Same specialty first, then the earliest free time.
      free.sort((DoctorOption a, DoctorOption b) {
        final int sa = a.doctor.departmentId == doctor.departmentId ? 0 : 1;
        final int sb = b.doctor.departmentId == doctor.departmentId ? 0 : 1;
        if (sa != sb) {
          return sa - sb;
        }
        return (a.freeMin ?? 24 * 60).compareTo(b.freeMin ?? 24 * 60);
      });
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          dayDoctors: <String, List<DoctorOption>>{...state.dayDoctors, key: free},
          dayBoards: <String, DayBoard>{...state.dayBoards, key: dayBoard},
        ),
      );
    }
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

  /// "Coming late": today, at this branch only.
  Future<void> openLate() async {
    final bool reset = state.untilDate != null || state.allBranches;
    emit(
      state.copyWith(
        mode: TodaySheetMode.late,
        lateMin: board.statusOf(doctor.id)?.lateMin ?? 30,
        clearUntil: true,
        allBranches: false,
        overrides: const <String, PatientDecision>{},
        all: PatientDecision(kind: DecisionKind.otherDoctor, doctorId: state.all.doctorId),
        clearFailure: true,
      ),
    );
    if (reset) {
      _watchAffected();
    }
    await Future.wait(<Future<void>>[_loadCandidates(), _loadPlaces()]);
  }

  void setLate(int minutes) => emit(state.copyWith(lateMin: minutes));

  /// Today only (null) or until [d], at most [maxDays] days.
  Future<void> setUntil(DateTime? d) async {
    final DateTime t = now.date;
    DateTime? until = d == null ? null : DateTime(d.year, d.month, d.day);
    if (until != null && !until.isAfter(t)) {
      until = null;
    }
    if (until != null && until.difference(t).inDays > maxDays) {
      until = DateTime(t.year, t.month, t.day + maxDays);
    }
    emit(
      state.copyWith(
        untilDate: until,
        clearUntil: until == null,
        overrides: const <String, PatientDecision>{},
        placesLoaded: false,
      ),
    );
    _watchAffected();
    await _loadPlaces();
  }

  void setAllBranches(bool all) {
    emit(state.copyWith(allBranches: all, overrides: const <String, PatientDecision>{}));
    _watchAffected();
  }

  Future<void> _loadCandidates() async {
    final ClinicNow n = now;
    final List<DoctorEntity> open = <DoctorEntity>[
      for (final DoctorEntity d in others)
        if (d.id != doctor.id && _takesNew(board, d.id, nowMin: n.minutes)) d,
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
        nowMin: n.minutes,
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

  /// The doctor's day still takes a new patient now: not absent or closed, not full, not gone
  /// ([DayStatusRules.refuseNew]); each patient's own time is checked again by [DoctorTodayState.takes].
  static bool _takesNew(DayBoard b, String doctorId, {int? nowMin}) =>
      DayStatusRules.refuseNew(
        b.statusOf(doctorId),
        liveCount: b.loadOf(doctorId).booked,
        nowMin: nowMin,
      ) ==
      null;

  /// The same doctor's next places: the day after the last day away.
  Future<void> _loadPlaces() async {
    final DateTime last = state.untilDate ?? now.date;
    final Either<Failure, List<FreePlace>> r = await actions.nextPlaces(
      params: NextPlacesParams(
        doctorId: doctor.id,
        branchId: branchId,
        from: DateTime(last.year, last.month, last.day + 1),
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

  /// The override for today with the doctor and branch filled in. The lateness already set is kept
  /// unless [keepLate] is false ("Back today").
  DoctorDayStatus statusOf(
    DayStatusKind kind, {
    int? max,
    int? leavesAtMin,
    DayAbsenceReason? reason,
    String? text,
    bool keepLate = true,
    String? date,
    String? branch,
  }) => DoctorDayStatus(
    doctorId: doctor.id,
    branchId: branch ?? branchId,
    date: date ?? today,
    kind: kind,
    maxBookings: max,
    leavesAtMin: leavesAtMin,
    reason: reason,
    reasonText: text,
    lateMin: keepLate ? board.statusOf(doctor.id)?.lateMin : null,
  );

  /// The days away, from today to the last day.
  List<String> get daysAway {
    final DateTime t = now.date;
    final DateTime last = state.untilDate ?? t;
    return <String>[
      for (int i = 0; i <= last.difference(t).inDays; i++)
        keyOf(DateTime(t.year, t.month, t.day + i)),
    ];
  }

  /// The doctor's last minute today: his last period, or his leaving time when earlier.
  int? get dayEndMin {
    final DoctorDayStatus? s = board.statusOf(doctor.id);
    final int? leaves = s?.kind == DayStatusKind.leavesAt ? s?.leavesAtMin : null;
    final int? end = shiftEndMin;
    if (leaves == null) {
      return end;
    }
    return end == null || leaves < end ? leaves : end;
  }

  /// What "Coming late" will do with the minutes chosen.
  LatePlan get latePlan => LatePlanner.plan(
    patients: state.affected,
    date: today,
    branchId: branchId,
    lateMin: state.lateMin,
    endMin: dayEndMin,
  );

  /// The decision for each booking that no longer fits today.
  List<(AffectedPatient, PatientDecision?)> latePlanNoFit(LatePlan p) => AbsencePlanner.plan(
    patients: p.noFit,
    all: state.all,
    allWaiting: state.allWaiting,
    overrides: state.overrides,
    places: state.places,
    dayDoctors: state.dayDoctorIds,
  );

  /// Marks the doctor not available for the days and branches chosen, then applies every
  /// patient's decision. [writtenReason] is the text written on each change.
  Future<void> apply(String writtenReason) async {
    emit(state.copyWith(busy: true, clearFailure: true));
    final String? text = state.reasonText.trim().isEmpty ? null : state.reasonText.trim();
    final List<DoctorDayStatus> rows = <DoctorDayStatus>[
      for (final String day in daysAway)
        for (final String b in state.allBranches ? doctorBranchIds : <String>[branchId])
          statusOf(
            DayStatusKind.absent,
            reason: state.reason,
            text: text,
            keepLate: false,
            date: day,
            branch: b,
          ),
    ];
    final Either<Failure, Unit> marked = rows.length == 1
        ? await actions.setStatus(params: (member: actions.member, status: rows.first))
        : await actions.setStatuses(params: (member: actions.member, statuses: rows));
    if (isClosed) {
      return;
    }
    if (marked.isLeft()) {
      emit(state.copyWith(busy: false, failure: marked.fold((Failure f) => f, (_) => null)));
      return;
    }
    await _applyDecisions(writtenReason, <(AffectedPatient, PatientDecision)>[
      for (final (AffectedPatient a, PatientDecision? d) in state.plan)
        if (d != null) (a, d),
    ]);
  }

  /// "Coming late": saves the lateness (every PC shows it), then pushes the clock-time bookings
  /// later with the normal reschedule, and applies the decisions of the ones that no longer fit.
  Future<void> applyLate(String writtenReason) async {
    final int late = state.lateMin;
    if (late < 1 || late > 600) {
      return;
    }
    emit(state.copyWith(busy: true, clearFailure: true));
    final DoctorDayStatus current =
        board.statusOf(doctor.id) ?? statusOf(DayStatusKind.available, keepLate: false);
    final Either<Failure, Unit> marked = await actions.setStatus(
      params: (member: actions.member, status: current.copyWith(lateMin: late)),
    );
    if (isClosed) {
      return;
    }
    if (marked.isLeft()) {
      emit(state.copyWith(busy: false, failure: marked.fold((Failure f) => f, (_) => null)));
      return;
    }
    final LatePlan plan = latePlan;
    final DateTime day = now.date;
    // The ones that no longer fit leave first, then the latest booking moves first, so no booking
    // is moved onto a time another one still holds.
    await _applyDecisions(writtenReason, <(AffectedPatient, PatientDecision)>[
      for (final (AffectedPatient a, PatientDecision? d) in latePlanNoFit(plan))
        if (d != null) (a, d),
      for (final LateShift s in plan.shifts.reversed)
        (
          s.patient,
          PatientDecision(
            kind: DecisionKind.sameDoctorLater,
            place: FreePlace(day: day, startsMin: s.toMin, branchId: branchId),
          ),
        ),
    ]);
  }

  Future<void> _applyDecisions(
    String writtenReason,
    List<(AffectedPatient, PatientDecision)> decided,
  ) async {
    _written = writtenReason;
    final ClinicNow n = now;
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
    await _loadMoney(done);
  }

  /// The waiting patients sent home or moved who already paid for the visit: what they paid and,
  /// when moved, the new doctor's price when it differs.
  Future<void> _loadMoney(List<AppliedChange> done) async {
    final Map<String, MoneyCase> out = <String, MoneyCase>{};
    for (final AppliedChange c in done) {
      final DecisionKind k = c.decision.kind;
      if (!c.done ||
          !c.patient.isWaiting ||
          (k != DecisionKind.sendHome && k != DecisionKind.otherDoctor)) {
        continue;
      }
      final Either<Failure, PaidVisit> paid = await actions.paidFor(
        params: c.patient.appointment.id,
      );
      final PaidVisit? p = paid.fold((_) => null, (PaidVisit x) => x);
      if (p == null || !p.isPaid) {
        continue;
      }
      final String branch = c.patient.appointment.branchId;
      if (k == DecisionKind.sendHome) {
        out[c.patient.id] = MoneyCase(paid: p, branchId: branch, taskId: const Uuid().v4());
        continue;
      }
      final String? item = c.patient.appointment.itemId;
      if (item == null) {
        continue;
      }
      final Either<Failure, ListPrice> price = await actions.listPrice(
        params: ListPriceParams(
          itemId: item,
          doctorId: c.doctorId,
          branchId: c.patient.appointment.branchId,
        ),
      );
      final int? minor = price.fold((_) => null, (ListPrice x) => x.minor);
      if (minor != null && minor != p.paidMinor) {
        out[c.patient.id] = MoneyCase(
          paid: p,
          newPriceMinor: minor,
          branchId: branch,
          taskId: const Uuid().v4(),
        );
      }
    }
    if (!isClosed && out.isNotEmpty) {
      emit(state.copyWith(money: <String, MoneyCase>{...state.money, ...out}));
    }
  }

  /// The words written on the money rows and offered as the reason of a manager's request.
  String get writtenReason => _written;

  /// The member may not give money back, cancel a bill or take money alone, and the clinic's
  /// approvals can stand in: the money buttons ask a manager first (specs/007 T043).
  bool get moneyNeedsManager {
    final CurrentMember? m = actions.member;
    return actions.approvals != null &&
        m != null &&
        (!m.can(Permission.billingRefund) ||
            !m.can(Permission.billingVoid) ||
            !m.can(Permission.billingCollect));
  }

  /// The approvals [choice] needs for this patient's money (none with the permissions).
  List<ApprovalItem> moneyAsks(String patientId, MoneyChoice choice) {
    final MoneyCase? m = state.money[patientId];
    final CurrentMember? member = actions.member;
    if (m == null || member == null) {
      return const <ApprovalItem>[];
    }
    return <ApprovalItem>[
      for (final MoneyAsk a in MoneyApprovals.asks(
        paid: m.paid,
        choice: choice,
        canRefund: member.can(Permission.billingRefund),
        canVoid: member.can(Permission.billingVoid),
        canCollect: member.can(Permission.billingCollect),
        differenceMinor: m.differenceMinor.abs(),
        ids: m.ids,
      ))
        ApprovalItem(
          kind: a.kind,
          entity: a.entity,
          entityId: a.entityId,
          amountMinor: a.amountMinor,
        ),
    ];
  }

  final Map<String, StreamSubscription<Map<String, String>>> _moneyWaits =
      <String, StreamSubscription<Map<String, String>>>{};

  /// The request went to a manager: the money step is kept on every PC (it can be finished from
  /// "Do now" or the patient's money once approved, even with this sheet closed), and while the
  /// sheet is open it is finished here by itself once approved.
  Future<void> waitForManager(String patientId, MoneyChoice choice) async {
    final MoneyCase? m = state.money[patientId];
    final ApprovalAsker? asker = actions.approvals;
    if (m == null || m.done || asker == null) {
      return;
    }
    emit(
      state.copyWith(
        money: <String, MoneyCase>{
          ...state.money,
          patientId: m.copyWith(waiting: choice),
        },
      ),
    );
    final List<ApprovalItem> items = moneyAsks(patientId, choice);
    final SaveMoneyTaskUsecase? save = actions.saveMoneyTask;
    final bool kept =
        save != null &&
        (await save(
          params: MoneyTask(
            id: m.taskId,
            branchId: m.branchId,
            appointmentId: m.paid.appointmentId,
            contactId: m.paid.contactId,
            choice: choice,
            differenceMinor: m.differenceMinor.abs(),
            paid: m.paid,
            asks: <MoneyAsk>[
              for (final ApprovalItem i in items)
                MoneyAsk(
                  kind: i.kind,
                  entity: i.entity,
                  entityId: i.entityId,
                  amountMinor: i.amountMinor,
                ),
            ],
            reasonText: _written,
            requestedBy: actions.member?.memberId ?? '',
          ),
        )).isRight();
    if (isClosed) {
      return;
    }
    unawaited(_moneyWaits.remove(patientId)?.cancel());
    _moneyWaits[patientId] = asker.watchApproved(items).listen((Map<String, String> ids) {
      unawaited(_moneyWaits.remove(patientId)?.cancel());
      unawaited(kept ? _finishTask(patientId) : settle(patientId, choice, approvals: ids));
    });
  }

  /// Runs the kept money step once approved, as "Do now" would (it is marked done for every PC).
  Future<void> _finishTask(String patientId) async {
    final MoneyCase? m = state.money[patientId];
    final FinishMoneyTaskUsecase? finish = actions.finishMoneyTask;
    if (m == null || m.done || m.busy || finish == null) {
      return;
    }
    emit(
      state.copyWith(
        money: <String, MoneyCase>{...state.money, patientId: m.copyWith(busy: true)},
        clearFailure: true,
      ),
    );
    final Either<Failure, Unit> r = await finish(
      params: (member: actions.member, taskId: m.taskId),
    );
    if (isClosed) {
      return;
    }
    _settled(patientId, m, r);
  }

  /// Gives the money back, keeps it as credit, or settles the price difference. [approvals] are the
  /// manager's approved requests by payment or bill, when the member needs them.
  Future<void> settle(
    String patientId,
    MoneyChoice choice, {
    Map<String, String> approvals = const <String, String>{},
  }) async {
    final MoneyCase? m = state.money[patientId];
    if (m == null || m.done || m.busy) {
      return;
    }
    emit(
      state.copyWith(
        money: <String, MoneyCase>{...state.money, patientId: m.copyWith(busy: true)},
        clearFailure: true,
      ),
    );
    final Either<Failure, Unit> r = await actions.settleMoney(
      params: SettleMoneyParams(
        member: actions.member,
        paid: m.paid,
        choice: choice,
        reasonText: _written,
        differenceMinor: m.differenceMinor.abs(),
        approvals: approvals,
        ids: m.ids,
      ),
    );
    if (isClosed) {
      return;
    }
    _settled(patientId, m, r);
  }

  void _settled(String patientId, MoneyCase m, Either<Failure, Unit> r) {
    r.fold(
      (Failure f) => emit(
        state.copyWith(
          money: <String, MoneyCase>{...state.money, patientId: m.copyWith(busy: false)},
          failure: f,
        ),
      ),
      (_) => emit(
        state.copyWith(
          money: <String, MoneyCase>{
            ...state.money,
            patientId: m.copyWith(done: true, clearWaiting: true),
          },
          saved: state.saved + 1,
        ),
      ),
    );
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
    _items = watch(params: (branchId: branchId, doctorId: doctor.id, date: today))
        .listen((Either<Failure, List<CallItem>> r) {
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
    for (final StreamSubscription<Map<String, String>> w in _moneyWaits.values) {
      await w.cancel();
    }
    await _items?.cancel();
    await _affected?.cancel();
    await _board?.cancel();
    return super.close();
  }
}
