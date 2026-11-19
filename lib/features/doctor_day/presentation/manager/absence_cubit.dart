import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_decision.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_plan.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
import 'package:synapse/features/doctor_day/domain/params/absence_decision_params.dart';
import 'package:synapse/features/doctor_day/domain/usecases/absence_usecases.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';

/// The affected rows of one day.
class AffectedDay {
  const AffectedDay({required this.date, required this.rows});

  /// `yyyy-MM-dd`.
  final String date;
  final List<AffectedRow> rows;
}

/// What the last "Change dates" or "End absence" did (shown once by the screen).
sealed class AbsenceNotice {
  const AbsenceNotice();
}

/// The days changed; the absence now touches [affected] bookings.
class AbsenceDatesChanged extends AbsenceNotice {
  const AbsenceDatesChanged(this.affected);

  final int affected;
}

/// The absence ended.
class AbsenceEndedNotice extends AbsenceNotice {
  const AbsenceEndedNotice();
}

class AbsenceViewState {
  const AbsenceViewState({
    this.absence,
    this.rows = const <AffectedRow>[],
    this.doctorNames = const <String, String>{},
    this.doctors = const <DoctorEntity>[],
    this.selected = const <String>{},
    this.loading = true,
    this.missing = false,
    this.busy = false,
    this.failure,
    this.actionFailure,
    this.outcome,
    this.lastChoice,
    this.notice,
  });

  final AbsenceEntity? absence;

  /// Here now first, then by day and time (`AffectedFinder`).
  final List<AffectedRow> rows;
  final Map<String, String> doctorNames;

  /// The active doctors (substitute and "another doctor" pickers).
  final List<DoctorEntity> doctors;

  /// The rows picked for "Same for all" (appointment ids).
  final Set<String> selected;
  final bool loading;

  /// The absence does not exist (any more) on this PC.
  final bool missing;

  /// A choice is being saved.
  final bool busy;
  final Failure? failure;

  /// The last choice could not be saved (shown once by the screen).
  final Failure? actionFailure;

  /// The last "Same for all" result (shown once by the screen).
  final SameForAllOutcome? outcome;

  /// The choice [outcome] is about.
  final RowChoice? lastChoice;

  /// The last change of dates or ending (shown once by the screen).
  final AbsenceNotice? notice;

  /// The rows grouped by day, in order; patients here now open the first group.
  List<AffectedDay> get days {
    final Map<String, List<AffectedRow>> by = <String, List<AffectedRow>>{};
    for (final AffectedRow r in rows) {
      (by[r.date] ??= <AffectedRow>[]).add(r);
    }
    final List<String> keys = by.keys.toList()..sort();
    return <AffectedDay>[for (final String k in keys) AffectedDay(date: k, rows: by[k]!)];
  }

  int get decidedCount => rows.where((AffectedRow r) => r.decision != null).length;

  AbsenceState? get absenceState => absence?.stateOf(affected: rows.length, decided: decidedCount);

  /// The selected rows still waiting for a choice.
  List<AffectedRow> get selectedRows => <AffectedRow>[
    for (final AffectedRow r in rows)
      if (selected.contains(r.appointmentId) && r.decision == null) r,
  ];

  AbsenceViewState copyWith({
    AbsenceEntity? absence,
    List<AffectedRow>? rows,
    Map<String, String>? doctorNames,
    List<DoctorEntity>? doctors,
    Set<String>? selected,
    bool? loading,
    bool? missing,
    bool? busy,
    Failure? failure,
    Failure? actionFailure,
    bool clearActionFailure = false,
    SameForAllOutcome? outcome,
    bool clearOutcome = false,
    RowChoice? lastChoice,
    AbsenceNotice? notice,
    bool clearNotice = false,
  }) => AbsenceViewState(
    absence: absence ?? this.absence,
    rows: rows ?? this.rows,
    doctorNames: doctorNames ?? this.doctorNames,
    doctors: doctors ?? this.doctors,
    selected: selected ?? this.selected,
    loading: loading ?? this.loading,
    missing: missing ?? this.missing,
    busy: busy ?? this.busy,
    failure: failure ?? this.failure,
    actionFailure: clearActionFailure ? null : (actionFailure ?? this.actionFailure),
    outcome: clearOutcome ? null : (outcome ?? this.outcome),
    lastChoice: lastChoice ?? this.lastChoice,
    notice: clearNotice ? null : (notice ?? this.notice),
  );
}

/// What the choice menu of one row offers: who can cover it (with the price with each) and the
/// absent doctor's next free places.
class RowOptions {
  const RowOptions({
    this.ranking = const SubstituteRanking(),
    this.places = const <FreePlace>[],
    this.oldPriceMinor,
    this.prices = const <String, int?>{},
  });

  final SubstituteRanking ranking;
  final List<FreePlace> places;
  final int? oldPriceMinor;

  /// The list price with each substitute (by doctor id).
  final Map<String, int?> prices;
}

/// One absence and its affected bookings, live on every PC (specs/011 US1), and the choices per
/// patient: one row, "Same for all" on a selection or a day, and "Change choice" (US2).
class AbsenceCubit extends Cubit<AbsenceViewState> {
  AbsenceCubit({required this.actions, required this.absenceId}) : super(const AbsenceViewState());

  final AbsenceActions actions;
  final String absenceId;

  StreamSubscription<Either<Failure, AbsenceEntity?>>? _absence;
  StreamSubscription<Either<Failure, List<AffectedRow>>>? _rows;
  StreamSubscription<Either<Failure, List<DoctorEntity>>>? _doctors;

  void watch() {
    _absence = actions.watchAbsence(params: absenceId).listen((Either<Failure, AbsenceEntity?> r) {
      if (isClosed) {
        return;
      }
      r.fold(
        (Failure f) => emit(state.copyWith(failure: f, loading: false)),
        (AbsenceEntity? a) => a == null
            ? emit(state.copyWith(missing: true, loading: false))
            : emit(state.copyWith(absence: a, missing: false)),
      );
    });
    _rows = actions.watchAffected(params: absenceId).listen((Either<Failure, List<AffectedRow>> r) {
      if (!isClosed) {
        r.fold(
          (Failure f) => emit(state.copyWith(failure: f, loading: false)),
          (List<AffectedRow> rows) => emit(
            state.copyWith(
              rows: rows,
              loading: false,
              // A row decided elsewhere leaves the selection.
              selected: <String>{
                for (final AffectedRow x in rows)
                  if (state.selected.contains(x.appointmentId) && x.decision == null)
                    x.appointmentId,
              },
            ),
          ),
        );
      }
    });
    _doctors = actions.watchDoctors(params: const WatchDoctorsParams()).listen((
      Either<Failure, List<DoctorEntity>> r,
    ) {
      if (!isClosed) {
        final List<DoctorEntity> all = r.getOrElse(() => const <DoctorEntity>[]);
        emit(
          state.copyWith(
            doctorNames: <String, String>{for (final DoctorEntity d in all) d.id: d.displayName},
            doctors: <DoctorEntity>[
              for (final DoctorEntity d in all)
                if (d.isActive) d,
            ],
          ),
        );
      }
    });
  }

  // ---- selection ----------------------------------------------------------------------------

  void toggle(String appointmentId) {
    final Set<String> s = <String>{...state.selected};
    if (!s.remove(appointmentId)) {
      s.add(appointmentId);
    }
    emit(state.copyWith(selected: s));
  }

  /// Selects every undecided row of a day (or clears them when all are selected).
  void selectDay(String date) {
    final Set<String> ids = <String>{
      for (final AffectedRow r in state.rows)
        if (r.date == date && r.decision == null) r.appointmentId,
    };
    final Set<String> s = <String>{...state.selected};
    if (ids.every(s.contains)) {
      s.removeAll(ids);
    } else {
      s.addAll(ids);
    }
    emit(state.copyWith(selected: s));
  }

  void clearSelection() => emit(state.copyWith(selected: const <String>{}));

  // ---- choices ------------------------------------------------------------------------------

  /// What the menu of [row] offers. [doctorId] picks another doctor for the new time.
  Future<RowOptions> optionsFor(AffectedRow row, {String? doctorId}) async {
    final AbsenceEntity? a = state.absence;
    if (a == null) {
      return const RowOptions();
    }
    final Either<Failure, Map<String, SubstituteRanking>> r = await actions.substitutes(
      params: (absence: a, rows: <AffectedRow>[row]),
    );
    final SubstituteRanking ranking = r.fold(
      (_) => const SubstituteRanking(),
      (Map<String, SubstituteRanking> m) => m[row.appointmentId] ?? const SubstituteRanking(),
    );
    final List<FreePlace> places = row.hereNow || row.isWalkIn
        ? const <FreePlace>[]
        : await placesFor(row, doctorId: doctorId);
    final Map<String, int?> prices = <String, int?>{};
    int? old;
    final String? item = row.itemId;
    if (item != null) {
      old = await _price(item, row.ownerDoctorId, row.branchId);
      for (final SubstituteOption o in ranking.options) {
        prices[o.doctorId] = await _price(item, o.doctorId, row.branchId);
      }
    }
    return RowOptions(ranking: ranking, places: places, oldPriceMinor: old, prices: prices);
  }

  /// The next free places of the absent doctor after the absence, or of [doctorId] from the row's
  /// day.
  Future<List<FreePlace>> placesFor(AffectedRow row, {String? doctorId}) async {
    final AbsenceEntity? a = state.absence;
    if (a == null) {
      return const <FreePlace>[];
    }
    final DateTime end = DateTime.parse(a.toDate);
    final bool other = doctorId != null && doctorId != row.ownerDoctorId;
    final Either<Failure, List<FreePlace>> r = await actions.nextPlaces(
      params: NextPlacesParams(
        doctorId: doctorId ?? row.ownerDoctorId,
        branchId: row.branchId,
        from: other ? DateTime.parse(row.date) : DateTime(end.year, end.month, end.day + 1),
        count: 12,
      ),
    );
    return r.getOrElse(() => const <FreePlace>[]);
  }

  Future<int?> _price(String item, String doctorId, String branchId) async => (await actions.price(
    params: ListPriceParams(itemId: item, doctorId: doctorId, branchId: branchId),
  )).fold((_) => null, (ListPrice p) => p.minor);

  /// Saves [choice] for [row]. [written] is the reason kept on a cancel or a new time.
  Future<void> decide(AffectedRow row, RowChoice choice, {String written = ''}) async {
    final AbsenceEntity? a = state.absence;
    if (a == null || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearActionFailure: true, clearOutcome: true));
    final Either<Failure, AbsenceDecision> r = await actions.decide(
      params: DecideRowParams(
        member: actions.member,
        absence: a,
        row: row,
        choice: choice,
        reasonText: written,
      ),
    );
    if (isClosed) {
      return;
    }
    emit(state.copyWith(busy: false, actionFailure: r.fold((Failure f) => f, (_) => null)));
  }

  /// One choice for every selected row ("6 done, 2 not possible: …").
  Future<void> sameForAll(RowChoice choice, {String written = ''}) async {
    final AbsenceEntity? a = state.absence;
    final List<AffectedRow> rows = state.selectedRows;
    if (a == null || rows.isEmpty || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearActionFailure: true, clearOutcome: true));
    final Either<Failure, SameForAllOutcome> r = await actions.sameForAll(
      params: DecideSameForAllParams(
        member: actions.member,
        absence: a,
        rows: rows,
        choice: choice,
        reasonText: written,
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(busy: false, actionFailure: f)),
      (SameForAllOutcome o) => emit(
        state.copyWith(busy: false, outcome: o, lastChoice: choice, selected: const <String>{}),
      ),
    );
  }

  /// "Change choice": the booking goes back and the row needs a decision again.
  Future<void> undo(AffectedRow row) async {
    final AbsenceEntity? a = state.absence;
    if (a == null || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearActionFailure: true, clearOutcome: true));
    final Either<Failure, AbsenceDecision> r = await actions.undo(
      params: UndoDecisionParams(member: actions.member, absence: a, row: row),
    );
    if (isClosed) {
      return;
    }
    emit(state.copyWith(busy: false, actionFailure: r.fold((Failure f) => f, (_) => null)));
  }

  /// The clinic's date now.
  DateTime get clinicToday => ClinicTime.at(actions.clock.now(), ClinicTime.clinicZone).date;

  /// "Change dates" (specs/011 US6): every day and branch in one step.
  Future<void> changeDates(DateTime from, DateTime to) async {
    final AbsenceEntity? a = state.absence;
    final ChangeAbsenceUsecase? change = actions.change;
    if (a == null || change == null || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearActionFailure: true, clearNotice: true));
    final Either<Failure, int> r = await change(
      params: ChangeAbsenceParams(
        member: actions.member,
        absence: a,
        from: from,
        to: to,
        clinicToday: clinicToday,
      ),
    );
    if (!isClosed) {
      r.fold(
        (Failure f) => emit(state.copyWith(busy: false, actionFailure: f)),
        (int n) => emit(state.copyWith(busy: false, notice: AbsenceDatesChanged(n))),
      );
    }
  }

  /// "End absence" with [reason]: the days from today go back to normal.
  Future<void> end(String reason) async {
    final AbsenceEntity? a = state.absence;
    final EndAbsenceUsecase? end = actions.end;
    if (a == null || end == null || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearActionFailure: true, clearNotice: true));
    final Either<Failure, Unit> r = await end(
      params: (member: actions.member, absenceId: a.id, reason: reason),
    );
    if (!isClosed) {
      r.fold(
        (Failure f) => emit(state.copyWith(busy: false, actionFailure: f)),
        (_) => emit(state.copyWith(busy: false, notice: const AbsenceEndedNotice())),
      );
    }
  }

  /// The screen showed the last result or failure.
  void shown() =>
      emit(state.copyWith(clearActionFailure: true, clearOutcome: true, clearNotice: true));

  @override
  Future<void> close() async {
    await _absence?.cancel();
    await _rows?.cancel();
    await _doctors?.cancel();
    return super.close();
  }
}
