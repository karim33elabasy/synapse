import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/rules/name_similarity.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';

/// People already registered whose name looks like the one being typed (QA round F3). It only warns: phone stays the
/// hard key. Reads the local patient search with the longest words typed, then keeps the names that
/// [NameSimilarity] says are likely the same person.
class NameMatchesCubit extends Cubit<List<PatientSummaryEntity>> {
  NameMatchesCubit({
    required this.watchPatientsUsecase,
    this.debounce = const Duration(milliseconds: 400),
  }) : super(const <PatientSummaryEntity>[]);

  final WatchPatientsUsecase watchPatientsUsecase;
  final Duration debounce;

  Timer? _timer;
  int _request = 0;

  /// Called on every key press of the name field.
  void nameChanged(String name, {DateTime? birth}) {
    _timer?.cancel();
    if (NameSimilarity.tokens(name).length < 2) {
      _request++;
      if (state.isNotEmpty) {
        emit(const <PatientSummaryEntity>[]);
      }
      return;
    }
    _timer = Timer(debounce, () => unawaited(lookUp(name, birth: birth)));
  }

  /// Looks up now (before saving).
  Future<List<PatientSummaryEntity>> lookUp(String name, {DateTime? birth}) async {
    _timer?.cancel();
    final int request = ++_request;
    if (NameSimilarity.tokens(name).length < 2) {
      return const <PatientSummaryEntity>[];
    }
    // The typed words as the search reads them (a spacing variant such as «عبدالله» / «عبد الله» may not contain
    // the other, so each word is tried): the people any of them brings, kept by the whole-name test below.
    final List<String> words =
        SearchNormalizer.normalize(name)
            .split(' ')
            .where((String w) => w.length >= 2)
            .toList(growable: false)
          ..sort((String a, String b) => b.length - a.length);
    final Map<String, PatientSummaryEntity> found = <String, PatientSummaryEntity>{};
    for (final String w in words.take(3)) {
      for (final PatientSummaryEntity p in await _firstResult(w)) {
        found[p.id] = p;
      }
    }
    final List<PatientSummaryEntity> likely = <PatientSummaryEntity>[
      for (final PatientSummaryEntity p in found.values)
        if (!p.isLead &&
            NameSimilarity.likely(name, p.fullName, typedBirth: birth, otherBirth: p.birthDate))
          p,
    ];
    if (!isClosed && request == _request) {
      emit(likely.take(3).toList(growable: false));
    }
    return likely;
  }

  /// The current answer of the local search for [word] (one reading, not kept open).
  Future<List<PatientSummaryEntity>> _firstResult(String word) {
    final Completer<List<PatientSummaryEntity>> done = Completer<List<PatientSummaryEntity>>();
    StreamSubscription<Either<Failure, List<PatientSummaryEntity>>>? sub;
    sub = watchPatientsUsecase(params: WatchPatientsParams(query: word, limit: 80)).listen(
      (Either<Failure, List<PatientSummaryEntity>> r) {
        if (!done.isCompleted) {
          done.complete(r.getOrElse(() => const <PatientSummaryEntity>[]));
        }
        unawaited(sub?.cancel());
      },
      onError: (Object _) {
        if (!done.isCompleted) {
          done.complete(const <PatientSummaryEntity>[]);
        }
      },
      onDone: () {
        if (!done.isCompleted) {
          done.complete(const <PatientSummaryEntity>[]);
        }
      },
    );
    return done.future;
  }

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}
