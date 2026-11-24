import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';
import 'package:synapse/features/automation/domain/rules/rule_rules.dart';
import 'package:synapse/features/automation/domain/usecases/rule_usecases.dart';

class RulesState extends Equatable {
  const RulesState({
    this.rules = const <RuleEntity>[],
    this.options = const RuleOptions(),
    this.online = false,
    this.loaded = false,
    this.failure,
  });

  final List<RuleEntity> rules;
  final RuleOptions options;
  final bool online;
  final bool loaded;

  /// The rules could not be read.
  final Failure? failure;

  RulesState copyWith({
    List<RuleEntity>? rules,
    RuleOptions? options,
    bool? online,
    bool? loaded,
    Failure? Function()? failure,
  }) => RulesState(
    rules: rules ?? this.rules,
    options: options ?? this.options,
    online: online ?? this.online,
    loaded: loaded ?? this.loaded,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[rules, options, online, loaded, failure];
}

/// Automation › Rules (specs/017 US3): the clinic's rules, live, their editor's writes and the preview.
class RulesCubit extends Cubit<RulesState> {
  RulesCubit({required this.member, required this.uc}) : super(const RulesState());

  /// Null where nothing is locked (tests and the gallery): everything is allowed.
  final CurrentMember? member;
  final RulesUsecases uc;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  bool get canManage => RuleRules.canManage(member);

  void start() {
    _subs
      ..add(
        uc.watch(params: const NoParams()).listen((Either<Failure, List<RuleEntity>> r) {
          if (!isClosed) {
            r.fold(
              (Failure f) => emit(state.copyWith(loaded: true, failure: () => f)),
              (List<RuleEntity> x) =>
                  emit(state.copyWith(rules: x, loaded: true, failure: () => null)),
            );
          }
        }),
      )
      ..add(
        uc.options(params: const NoParams()).listen((Either<Failure, RuleOptions> r) {
          r.fold((_) {}, (RuleOptions o) {
            if (!isClosed) {
              emit(state.copyWith(options: o));
            }
          });
        }),
      )
      ..add(
        uc.online(params: const NoParams()).listen((Either<Failure, bool> r) {
          r.fold((_) {}, (bool on) {
            if (!isClosed) {
              emit(state.copyWith(online: on));
            }
          });
        }),
      );
  }

  Future<Either<Failure, String>> save(SaveRuleParams p) => uc.save(params: p);

  Future<Failure?> setState(RuleEntity r, RuleState s) async => (await uc.setState(
    params: RuleStateParams(ruleId: r.id, state: s),
  )).fold((Failure f) => f, (_) => null);

  Future<Failure?> delete(RuleEntity r) async =>
      (await uc.delete(params: r.id)).fold((Failure f) => f, (_) => null);

  Future<Either<Failure, EntryPreview>> preview(RulePreviewParams p) => uc.preview(params: p);

  Future<Either<Failure, int>> backfillCount(BackfillCountParams p) => uc.backfillCount(params: p);

  @override
  Future<void> close() {
    for (final StreamSubscription<Object?> s in _subs) {
      s.cancel();
    }
    return super.close();
  }
}
