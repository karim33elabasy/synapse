import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/usecases/patient_filter_usecases.dart';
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
    this.filter = PatientFilter.none,
    this.sort = PatientSort.recent,
    this.total,
    this.lastVisits = const <String, DateTime>{},
    this.balances = const <String, int>{},
  });

  final List<PatientSummaryEntity> patients;

  /// The search text these results belong to (as typed, trimmed).
  final String query;

  /// The filters and order these results belong to.
  final PatientFilter filter;
  final PatientSort sort;

  /// Every match, not only the rows shown; null only where the filter engine is not wired.
  final int? total;

  /// Per patient id, when the order or a filter needed them.
  final Map<String, DateTime> lastVisits;
  final Map<String, int> balances;

  /// True when filters or a non-default order are on.
  bool get isFiltered => !filter.isEmpty || sort != PatientSort.recent;
}

class FailureWatchPatientsState extends WatchPatientsState {
  const FailureWatchPatientsState(this.failure);

  final Failure failure;
}

/// The live patient list. The stream is the single source of truth: a saved patient
/// arrives through it, so there are no add/update methods here.
///
/// With [watchFilteredUsecase] (the Patients tab) it also takes filters and an order; without
/// it (search boxes elsewhere) it is the plain search.
class WatchPatientsCubit extends Cubit<WatchPatientsState> {
  WatchPatientsCubit({
    required this.watchPatientsUsecase,
    this.watchFilteredUsecase,
    this.limit = 50,
    this.debounce = const Duration(milliseconds: 150),
  }) : _limit = limit,
       super(const InitialWatchPatientsState());

  final WatchPatientsUsecase watchPatientsUsecase;
  final WatchFilteredPatientsUsecase? watchFilteredUsecase;
  final int limit;
  final Duration debounce;

  StreamSubscription<Object?>? _subscription;
  Timer? _timer;
  String _query = '';
  PatientFilter _filter = PatientFilter.none;
  PatientSort _sort = PatientSort.recent;
  int _limit;

  String get query => _query;
  PatientFilter get filter => _filter;
  PatientSort get sort => _sort;

  /// Whether this list can filter and sort.
  bool get canFilter => watchFilteredUsecase != null;

  /// Start (or restart) watching with [query]. No delay.
  void watch({String query = ''}) {
    _timer?.cancel();
    _query = query.trim();
    _limit = limit;
    _subscribe();
  }

  /// Called on every key press; re-subscribes once typing pauses.
  void search(String query) {
    final String q = query.trim();
    if (q == _query && _subscription != null) {
      return;
    }
    _query = q;
    _limit = limit;
    _timer?.cancel();
    _timer = Timer(debounce, _subscribe);
  }

  /// Applies [filter] (and [sort] when given) at once.
  void applyFilter(PatientFilter filter, {PatientSort? sort}) {
    if (!canFilter) {
      return;
    }
    _filter = filter;
    _sort = sort ?? _sort;
    _limit = limit;
    _timer?.cancel();
    _subscribe();
  }

  void setSort(PatientSort sort) => applyFilter(_filter, sort: sort);

  /// Removes every filter; keeps the search text and the order.
  void clearFilter() => applyFilter(PatientFilter.none);

  /// Shows another page of the filtered list.
  void showMore() {
    _limit += limit;
    _subscribe();
  }

  void _subscribe() {
    _subscription?.cancel();
    if (state is! SuccessWatchPatientsState) {
      emit(const LoadingWatchPatientsState());
    }
    final String q = _query;
    final PatientFilter f = _filter;
    final PatientSort s = _sort;
    final WatchFilteredPatientsUsecase? filtered = watchFilteredUsecase;
    // With the filter engine wired the plain list is counted and paged too: "Showing 50 of 803" and "Show more".
    if (filtered != null) {
      _subscription =
          filtered(
            params: WatchFilteredPatientsParams(filter: f, query: q, sort: s, limit: _limit),
          ).listen((Either<Failure, FilteredPatients> result) {
            if (isClosed) {
              return;
            }
            result.fold(
              (Failure failure) => emit(FailureWatchPatientsState(failure)),
              (FilteredPatients r) => emit(
                SuccessWatchPatientsState(
                  patients: r.patients,
                  query: q,
                  filter: f,
                  sort: s,
                  total: r.total,
                  lastVisits: r.lastVisits,
                  balances: r.balances,
                ),
              ),
            );
          });
      return;
    }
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
                emit(SuccessWatchPatientsState(patients: patients, query: q, filter: f, sort: s)),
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
