import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/usecases/suggestion_usecases.dart';

class GrowthSuggestionsState extends Equatable {
  const GrowthSuggestionsState({this.suggestions, this.failure});

  /// Null while the first answer is on its way.
  final List<Suggestion>? suggestions;
  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[suggestions, failure];
}

/// The suggestions on the dashboard (specs/019 T036), again whenever their rows change; Done / Not now and
/// "Make call tasks" (the screen asks once with the count first).
class GrowthSuggestionsCubit extends Cubit<GrowthSuggestionsState> {
  GrowthSuggestionsCubit({required this.watch, required this.markUsecase, required this.makeCalls})
    : super(const GrowthSuggestionsState());

  final WatchSuggestionsUsecase watch;
  final MarkSuggestionUsecase markUsecase;
  final MakeSuggestionCallsUsecase makeCalls;
  StreamSubscription<Either<Failure, List<Suggestion>>>? _sub;

  void start() {
    _sub ??= watch().listen((Either<Failure, List<Suggestion>> r) {
      if (!isClosed) {
        emit(
          r.fold(
            (Failure f) => GrowthSuggestionsState(suggestions: state.suggestions, failure: f),
            (List<Suggestion> s) => GrowthSuggestionsState(suggestions: s),
          ),
        );
      }
    });
  }

  /// Marks [s] Done (or Not now); true when written.
  Future<bool> mark(Suggestion s, {required bool done}) async =>
      (await markUsecase(s, done: done)).isRight();

  /// Makes the call tasks of [s]: the number made, or the failure.
  Future<Either<Failure, int>> calls(Suggestion s) => makeCalls(s);

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
