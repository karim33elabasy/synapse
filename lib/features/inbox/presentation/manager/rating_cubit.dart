import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_rating.dart';
import 'package:synapse/features/inbox/domain/params/rating_params.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/rating_usecases.dart';

class RatingState extends Equatable {
  const RatingState({
    this.rating,
    this.services = const <RatingServiceOption>[],
    this.loaded = false,
    this.online = false,
    this.running = false,
  });

  final ConversationRating? rating;
  final List<RatingServiceOption> services;
  final bool loaded;
  final bool online;

  /// Rate now is on its way (locked while it runs, FR-049).
  final bool running;

  RatingState copyWith({
    ConversationRating? rating,
    List<RatingServiceOption>? services,
    bool? loaded,
    bool? online,
    bool? running,
  }) => RatingState(
    rating: rating ?? this.rating,
    services: services ?? this.services,
    loaded: loaded ?? this.loaded,
    online: online ?? this.online,
    running: running ?? this.running,
  );

  @override
  List<Object?> get props => <Object?>[rating, services, loaded, online, running];
}

/// Why **Rate now** cannot run, or null when it can (FR-049: online, not running, under the clinic's daily limit,
/// something to rate).
enum RateNowBlock { offline, running, limit, nothing }

/// The rating card of a conversation (specs/017 US8): the rating live, **Change** (offline) and **Rate now**
/// (online).
class RatingCubit extends Cubit<RatingState> {
  RatingCubit({
    required this.conversationId,
    required this.dailyLimit,
    required this.watchRatingUsecase,
    required this.watchServicesUsecase,
    required this.watchOnlineUsecase,
    required this.rateByHandUsecase,
    required this.markCheckedUsecase,
    required this.rateNowUsecase,
  }) : super(const RatingState());

  final String conversationId;

  /// Rate now a day per clinic as the device knows it (the server holds the real one and answers when reached).
  final int dailyLimit;
  final WatchConversationRatingUsecase watchRatingUsecase;
  final WatchRatingServicesUsecase watchServicesUsecase;
  final WatchInboxOnlineUsecase watchOnlineUsecase;
  final RateByHandUsecase rateByHandUsecase;
  final MarkRatingCheckedUsecase markCheckedUsecase;
  final RateNowUsecase rateNowUsecase;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void start() {
    _subs
      ..add(
        watchRatingUsecase(params: conversationId).listen((Either<Failure, ConversationRating?> r) {
          r.fold((_) => _emit(state.copyWith(loaded: true)), (ConversationRating? v) {
            _emit(
              RatingState(
                rating: v,
                services: state.services,
                loaded: true,
                online: state.online,
                running: state.running,
              ),
            );
          });
        }),
      )
      ..add(
        watchServicesUsecase(params: const NoParams()).listen(
          (Either<Failure, List<RatingServiceOption>> r) =>
              r.fold((_) {}, (List<RatingServiceOption> s) => _emit(state.copyWith(services: s))),
        ),
      )
      ..add(
        watchOnlineUsecase(params: const NoParams()).listen(
          (Either<Failure, bool> r) =>
              r.fold((_) {}, (bool on) => _emit(state.copyWith(online: on))),
        ),
      );
  }

  void _emit(RatingState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  RateNowBlock? get rateNowBlock {
    final ConversationRating? r = state.rating;
    if (state.running) {
      return RateNowBlock.running;
    }
    if (!state.online) {
      return RateNowBlock.offline;
    }
    if (r == null || !r.needsRating) {
      return RateNowBlock.nothing;
    }
    if (r.rateNowUsedToday >= dailyLimit) {
      return RateNowBlock.limit;
    }
    return null;
  }

  Future<Failure?> rateByHand(HandRatingParams p) async =>
      (await rateByHandUsecase(params: p)).fold((Failure f) => f, (_) => null);

  Future<Failure?> looksRight() async =>
      (await markCheckedUsecase(params: conversationId)).fold((Failure f) => f, (_) => null);

  /// Rate now: null and done = finished; null and not done = still running on the server.
  Future<({Failure? failure, bool done})> rateNow() async {
    if (rateNowBlock != null) {
      return (failure: null, done: false);
    }
    _emit(state.copyWith(running: true));
    final Either<Failure, bool> r = await rateNowUsecase(params: conversationId);
    _emit(state.copyWith(running: false));
    return r.fold(
      (Failure f) => (failure: f, done: false),
      (bool done) => (failure: null, done: done),
    );
  }

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
