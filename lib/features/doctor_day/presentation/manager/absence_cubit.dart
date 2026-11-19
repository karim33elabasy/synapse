import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/doctor_day/domain/entities/absence_entity.dart';
import 'package:synapse/features/doctor_day/domain/entities/affected_row.dart';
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

class AbsenceViewState {
  const AbsenceViewState({
    this.absence,
    this.rows = const <AffectedRow>[],
    this.doctorNames = const <String, String>{},
    this.loading = true,
    this.missing = false,
    this.failure,
  });

  final AbsenceEntity? absence;

  /// Here now first, then by day and time (`AffectedFinder`).
  final List<AffectedRow> rows;
  final Map<String, String> doctorNames;
  final bool loading;

  /// The absence does not exist (any more) on this PC.
  final bool missing;
  final Failure? failure;

  /// The rows grouped by day, in order; patients here now open the first group.
  List<AffectedDay> get days {
    final Map<String, List<AffectedRow>> by = <String, List<AffectedRow>>{};
    for (final AffectedRow r in rows) {
      (by[r.date] ??= <AffectedRow>[]).add(r);
    }
    final List<String> keys = by.keys.toList()..sort();
    return <AffectedDay>[for (final String k in keys) AffectedDay(date: k, rows: by[k]!)];
  }

  AbsenceState? get absenceState => absence?.stateOf(
    affected: rows.length,
    decided: rows.where((AffectedRow r) => r.liveDecision != null).length,
  );

  AbsenceViewState copyWith({
    AbsenceEntity? absence,
    List<AffectedRow>? rows,
    Map<String, String>? doctorNames,
    bool? loading,
    bool? missing,
    Failure? failure,
  }) => AbsenceViewState(
    absence: absence ?? this.absence,
    rows: rows ?? this.rows,
    doctorNames: doctorNames ?? this.doctorNames,
    loading: loading ?? this.loading,
    missing: missing ?? this.missing,
    failure: failure ?? this.failure,
  );
}

/// One absence and its affected bookings, live on every PC (specs/011 US1).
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
          (List<AffectedRow> rows) => emit(state.copyWith(rows: rows, loading: false)),
        );
      }
    });
    _doctors = actions.watchDoctors(params: const WatchDoctorsParams()).listen((
      Either<Failure, List<DoctorEntity>> r,
    ) {
      if (!isClosed) {
        emit(
          state.copyWith(
            doctorNames: <String, String>{
              for (final DoctorEntity d in r.getOrElse(() => const <DoctorEntity>[]))
                d.id: d.displayName,
            },
          ),
        );
      }
    });
  }

  @override
  Future<void> close() async {
    await _absence?.cancel();
    await _rows?.cancel();
    await _doctors?.cancel();
    return super.close();
  }
}
