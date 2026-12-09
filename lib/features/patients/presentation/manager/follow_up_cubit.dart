import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/patients/domain/entities/follow_up_list.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/repo/patient_filter_repo.dart';

/// How many people each follow-up list holds right now (specs/031), live from this PC.
class FollowUpCubit extends Cubit<Map<FollowUpList, int>> {
  FollowUpCubit({required this.repo, required this.clock}) : super(const <FollowUpList, int>{});

  final PatientFilterRepo repo;
  final ClockService clock;
  final List<StreamSubscription<Either<Failure, FilteredPatients>>> _subs =
      <StreamSubscription<Either<Failure, FilteredPatients>>>[];

  DateTime get today {
    final DateTime n = clock.now().toLocal();
    return DateTime(n.year, n.month, n.day);
  }

  void start() {
    if (_subs.isNotEmpty) {
      return;
    }
    final DateTime day = today;
    for (final FollowUpList l in FollowUpList.values) {
      _subs.add(
        repo
            .watchFiltered(filter: l.filter(day), query: '', sort: PatientSort.recent, limit: 1)
            .listen((Either<Failure, FilteredPatients> r) {
              if (isClosed) {
                return;
              }
              r.fold(
                (_) {},
                (FilteredPatients p) => emit(<FollowUpList, int>{...state, l: p.total}),
              );
            }),
      );
    }
  }

  @override
  Future<void> close() {
    for (final StreamSubscription<Either<Failure, FilteredPatients>> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
