import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';

abstract class WatchPatientsState {
  const WatchPatientsState();
}

class InitialWatchPatientsState extends WatchPatientsState {
  const InitialWatchPatientsState();
}

class LoadingWatchPatientsState extends WatchPatientsState {
  const LoadingWatchPatientsState();
}

class SuccessWatchPatientsState extends WatchPatientsState {
  const SuccessWatchPatientsState({
    required this.patients,
    required this.query,
  });

  final List<PatientSummaryEntity> patients;

  /// The search text these results belong to (as typed, trimmed).
  final String query;
}

class FailureWatchPatientsState extends WatchPatientsState {
  const FailureWatchPatientsState(this.failure);

  final Failure failure;
}

/// The live patient list. The stream is the single source of truth: a saved patient
/// arrives through it, so there are no add/update methods here.
class WatchPatientsCubit extends Cubit<WatchPatientsState> {
  WatchPatientsCubit({
    required this.watchPatientsUsecase,
    this.limit = 50,
    this.debounce = const Duration(milliseconds: 150),
  }) : super(const InitialWatchPatientsState());

  final WatchPatientsUsecase watchPatientsUsecase;
  final int limit;
  final Duration debounce;

  StreamSubscription<Either<Failure, List<PatientSummaryEntity>>>?
  _subscription;
  Timer? _timer;
  String _query = '';

  String get query => _query;

  /// Start (or restart) watching with [query]. No delay.
  void watch({String query = ''}) {
    _timer?.cancel();
    _query = query.trim();
    _subscribe();
  }

  /// Called on every key press; re-subscribes once typing pauses.
  void search(String query) {
    final String q = query.trim();
    if (q == _query && _subscription != null) {
      return;
    }
    _query = q;
    _timer?.cancel();
    _timer = Timer(debounce, _subscribe);
  }

  void _subscribe() {
    _subscription?.cancel();
    if (state is! SuccessWatchPatientsState) {
      emit(const LoadingWatchPatientsState());
    }
    final String q = _query;
    _subscription =
        watchPatientsUsecase(
          params: WatchPatientsParams(query: q, limit: limit),
        ).listen((Either<Failure, List<PatientSummaryEntity>> result) {
          if (isClosed) {
            return;
          }
          result.fold(
            (Failure failure) => emit(FailureWatchPatientsState(failure)),
            (List<PatientSummaryEntity> patients) =>
                emit(SuccessWatchPatientsState(patients: patients, query: q)),
          );
        });
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    _subscription?.cancel();
    return super.close();
  }
}
