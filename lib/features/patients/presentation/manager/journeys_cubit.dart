import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/entities/journey.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';
import 'package:synapse/features/patients/domain/repo/journeys_repo.dart';
import 'package:synapse/features/patients/domain/usecases/journey_usecases.dart';

class JourneysState extends Equatable {
  const JourneysState({this.journeys = const <JourneyEntity>[], this.loaded = false, this.failure});

  final List<JourneyEntity> journeys;
  final bool loaded;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[journeys, loaded, failure];
}

/// A person's journeys (specs/016 T034), on the profile and in the Inbox's person pane.
class JourneysCubit extends Cubit<JourneysState> {
  JourneysCubit({
    required this.watchJourneysUsecase,
    required this.loadJourneySubjectsUsecase,
    required this.openJourneyUsecase,
    required this.setJourneyStageUsecase,
  }) : super(const JourneysState());

  final WatchJourneysUsecase watchJourneysUsecase;
  final LoadJourneySubjectsUsecase loadJourneySubjectsUsecase;
  final OpenJourneyUsecase openJourneyUsecase;
  final SetJourneyStageUsecase setJourneyStageUsecase;

  StreamSubscription<Either<Failure, List<JourneyEntity>>>? _sub;
  String? _contactId;

  void watch(String contactId) {
    if (_contactId == contactId && _sub != null) {
      return;
    }
    _contactId = contactId;
    unawaited(_sub?.cancel());
    _sub = watchJourneysUsecase(params: contactId).listen((Either<Failure, List<JourneyEntity>> r) {
      if (isClosed) {
        return;
      }
      r.fold(
        (Failure f) => emit(JourneysState(journeys: state.journeys, loaded: true, failure: f)),
        (List<JourneyEntity> j) => emit(JourneysState(journeys: j, loaded: true)),
      );
    });
  }

  Future<JourneySubjects> subjects() async =>
      (await loadJourneySubjectsUsecase(params: const NoParams())).getOrElse(JourneySubjects.new);

  /// Returns the failure, or null when saved.
  Future<Failure?> open(OpenJourneyParams params) async =>
      (await openJourneyUsecase(params: params)).fold((Failure f) => f, (_) => null);

  Future<Failure?> setStage(JourneyStageParams params) async =>
      (await setJourneyStageUsecase(params: params)).fold((Failure f) => f, (_) => null);

  @override
  Future<void> close() {
    unawaited(_sub?.cancel());
    return super.close();
  }
}
