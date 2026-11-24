import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/settings/domain/entities/messaging_rules.dart';
import 'package:synapse/features/settings/domain/usecases/messaging_rules_usecases.dart';

class MessagingRulesState extends Equatable {
  const MessagingRulesState({this.loaded = false, this.rules, this.busy = false, this.failure});

  final bool loaded;

  /// The clinic's rules on this PC; null until its row has synced.
  final MessagingRules? rules;
  final bool busy;
  final Failure? failure;

  MessagingRulesState copyWith({
    bool? loaded,
    MessagingRules? Function()? rules,
    bool? busy,
    Failure? Function()? failure,
  }) => MessagingRulesState(
    loaded: loaded ?? this.loaded,
    rules: rules == null ? this.rules : rules(),
    busy: busy ?? this.busy,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[loaded, rules, busy, failure];
}

/// Settings › Messaging rules (specs/017 T031). [canEdit] is `automation.manage`; [isOwner] shows the owner-only
/// "spent today / this month" line (decision 2). Works offline: the row uploads through `merge_row`.
class MessagingRulesCubit extends Cubit<MessagingRulesState> {
  MessagingRulesCubit({
    required this.canEdit,
    required this.isOwner,
    required this.watchUsecase,
    required this.saveUsecase,
    required this.pauseUsecase,
  }) : super(const MessagingRulesState());

  final bool canEdit;
  final bool isOwner;
  final WatchMessagingRulesUsecase watchUsecase;
  final SaveMessagingRulesUsecase saveUsecase;
  final PauseAutomaticMessagesUsecase pauseUsecase;

  StreamSubscription<Either<Failure, MessagingRules?>>? _sub;

  void start() {
    _sub ??= watchUsecase(params: const NoParams()).listen(
      (Either<Failure, MessagingRules?> r) => r.fold(
        (Failure f) => _emit(state.copyWith(loaded: true, failure: () => f)),
        (MessagingRules? m) => _emit(state.copyWith(loaded: true, rules: () => m)),
      ),
    );
  }

  void _emit(MessagingRulesState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  Future<bool> _run(Future<Either<Failure, Unit>> Function() write) async {
    _emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, Unit> r = await write();
    _emit(state.copyWith(busy: false, failure: () => r.fold((Failure f) => f, (_) => null)));
    return r.isRight();
  }

  /// Saves the quiet hours, the weekly limits and the test numbers.
  Future<bool> save(MessagingRules rules) => _run(() => saveUsecase(params: rules));

  /// **Stop all automatic messages** with [reason], or back on.
  Future<bool> setPaused({required bool paused, String? reason}) {
    final MessagingRules? r = state.rules;
    if (r == null) {
      return Future<bool>.value(false);
    }
    return _run(
      () => pauseUsecase(
        params: PauseMessagesParams(id: r.id, paused: paused, reason: reason),
      ),
    );
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
