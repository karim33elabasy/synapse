import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';

class InboxListState extends Equatable {
  const InboxListState({
    required this.now,
    this.filter = const InboxFilter(),
    this.conversations = const <ConversationEntity>[],
    this.waitingCount = 0,
    this.notDeliveredCount = 0,
    this.overdueCount = 0,
    this.connection = InboxConnection.none,
    this.online = false,
    this.loaded = false,
    this.hasMore = false,
    this.loadingMore = false,
    this.failure,
  });

  /// The minute the window chips are worked out for.
  final DateTime now;
  final InboxFilter filter;
  final List<ConversationEntity> conversations;
  final int waitingCount;

  /// Conversations holding a message of ours that was not delivered.
  final int notDeliveredCount;

  /// Conversations waiting past the clinic's reply limit.
  final int overdueCount;
  final InboxConnection connection;
  final bool online;
  final bool loaded;
  final bool hasMore;
  final bool loadingMore;
  final Failure? failure;

  InboxListState copyWith({
    DateTime? now,
    InboxFilter? filter,
    List<ConversationEntity>? conversations,
    int? waitingCount,
    int? notDeliveredCount,
    int? overdueCount,
    InboxConnection? connection,
    bool? online,
    bool? loaded,
    bool? hasMore,
    bool? loadingMore,
    Failure? failure,
    bool clearFailure = false,
  }) => InboxListState(
    now: now ?? this.now,
    filter: filter ?? this.filter,
    conversations: conversations ?? this.conversations,
    waitingCount: waitingCount ?? this.waitingCount,
    notDeliveredCount: notDeliveredCount ?? this.notDeliveredCount,
    overdueCount: overdueCount ?? this.overdueCount,
    connection: connection ?? this.connection,
    online: online ?? this.online,
    loaded: loaded ?? this.loaded,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
    failure: clearFailure ? null : (failure ?? this.failure),
  );

  @override
  List<Object?> get props => <Object?>[
    now,
    filter,
    conversations,
    waitingCount,
    notDeliveredCount,
    overdueCount,
    connection,
    online,
    loaded,
    hasMore,
    loadingMore,
    failure,
  ];
}

/// The conversation list: tabs, search (debounced 150 ms), the filter sheet and keyset pages of 50.
class InboxListCubit extends Cubit<InboxListState> {
  InboxListCubit({
    required this.clock,
    required this.watchConversationsUsecase,
    required this.nextInboxPageUsecase,
    required this.watchWaitingCountUsecase,
    required this.watchInboxConnectionUsecase,
    required this.watchInboxOnlineUsecase,
    this.watchNotDeliveredCountUsecase,
    this.watchOverdueRepliesUsecase,
    InboxTab initialTab = InboxTab.waiting,
  }) : super(
         InboxListState(
           now: clock.now(),
           filter: InboxFilter(tab: initialTab),
         ),
       );

  final ClockService clock;
  final WatchConversationsUsecase watchConversationsUsecase;
  final NextInboxPageUsecase nextInboxPageUsecase;
  final WatchWaitingCountUsecase watchWaitingCountUsecase;
  final WatchInboxConnectionUsecase watchInboxConnectionUsecase;
  final WatchInboxOnlineUsecase watchInboxOnlineUsecase;
  final WatchNotDeliveredCountUsecase? watchNotDeliveredCountUsecase;
  final WatchOverdueRepliesUsecase? watchOverdueRepliesUsecase;

  StreamSubscription<Either<Failure, List<ConversationEntity>>>? _list;
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];
  Timer? _debounce;
  Timer? _tick;
  InboxCursor? _until;

  void start() {
    _subs
      ..add(
        watchWaitingCountUsecase(params: const NoParams()).listen((Either<Failure, int> r) {
          r.fold((_) {}, (int n) => _emit(state.copyWith(waitingCount: n)));
        }),
      )
      ..addAll(<StreamSubscription<Object?>>[
        if (watchOverdueRepliesUsecase != null)
          watchOverdueRepliesUsecase!(params: const NoParams()).listen((Either<Failure, int> r) {
            r.fold((_) {}, (int n) => _emit(state.copyWith(overdueCount: n)));
          }),
        if (watchNotDeliveredCountUsecase != null)
          watchNotDeliveredCountUsecase!(params: const NoParams()).listen((Either<Failure, int> r) {
            r.fold((_) {}, (int n) => _emit(state.copyWith(notDeliveredCount: n)));
          }),
      ])
      ..add(
        watchInboxConnectionUsecase(params: const NoParams())
            .listen((Either<Failure, InboxConnection> r) {
              r.fold((_) {}, (InboxConnection c) => _emit(state.copyWith(connection: c)));
            }),
      )
      ..add(
        watchInboxOnlineUsecase(params: const NoParams()).listen((Either<Failure, bool> r) {
          r.fold((_) {}, (bool on) => _emit(state.copyWith(online: on)));
        }),
      );
    // The window chips count down by the minute, without animation.
    _tick = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _emit(state.copyWith(now: clock.now())),
    );
    _watch();
  }

  void _emit(InboxListState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  void _watch() {
    unawaited(_list?.cancel());
    final InboxFilter f = state.filter;
    _list = watchConversationsUsecase(params: (filter: f, until: _until))
        .listen((Either<Failure, List<ConversationEntity>> r) {
          r.fold(
            (Failure failure) => _emit(state.copyWith(failure: failure, loaded: true)),
            (List<ConversationEntity> rows) => _emit(
              state.copyWith(
                conversations: rows,
                loaded: true,
                clearFailure: true,
                // The first page is full: there may be more. A loaded window knows from its cursor.
                hasMore: _until == null ? rows.length >= InboxFilter.pageSize : state.hasMore,
              ),
            ),
          );
        });
  }

  void _restart(InboxFilter f) {
    _until = null;
    _emit(state.copyWith(filter: f, hasMore: false, loadingMore: false));
    _watch();
  }

  void setTab(InboxTab tab) {
    if (tab != state.filter.tab) {
      _restart(state.filter.copyWith(tab: tab));
    }
  }

  void setSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () {
      if (text != state.filter.search) {
        _restart(state.filter.copyWith(search: text));
      }
    });
  }

  void setFilter(InboxFilter f) => _restart(f);

  void retry() {
    _emit(state.copyWith(clearFailure: true, loaded: false));
    _watch();
  }

  /// One more page of 50 under the last row shown.
  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.conversations.isEmpty) {
      return;
    }
    _emit(state.copyWith(loadingMore: true));
    final Either<Failure, InboxCursor?> r = await nextInboxPageUsecase(
      params: (filter: state.filter, afterId: state.conversations.last.id),
    );
    if (isClosed) {
      return;
    }
    r.fold((Failure f) => _emit(state.copyWith(loadingMore: false, failure: f)), (InboxCursor? c) {
      if (c == null) {
        _emit(state.copyWith(loadingMore: false, hasMore: false));
        return;
      }
      _until = c;
      _emit(state.copyWith(loadingMore: false, hasMore: true));
      _watch();
    });
  }

  @override
  Future<void> close() async {
    _debounce?.cancel();
    _tick?.cancel();
    await _list?.cancel();
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
