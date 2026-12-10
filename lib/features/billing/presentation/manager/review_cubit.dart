import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/review_rules.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';

class ReviewState extends Equatable {
  const ReviewState({
    this.flags = const <ReviewFlagEntity>[],
    this.currency = 'EGP',
    this.showDecided = false,
    this.busy = false,
    this.failure,
  });

  final List<ReviewFlagEntity> flags;
  final String currency;
  final bool showDecided;
  final bool busy;
  final Failure? failure;

  List<ReviewFlagEntity> get shown =>
      flags.where((ReviewFlagEntity f) => f.isOpen != showDecided).toList();

  ReviewState copyWith({
    List<ReviewFlagEntity>? flags,
    String? currency,
    bool? showDecided,
    bool? busy,
    Failure? Function()? failure,
  }) => ReviewState(
    flags: flags ?? this.flags,
    currency: currency ?? this.currency,
    showDecided: showDecided ?? this.showDecided,
    busy: busy ?? this.busy,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[flags, currency, showDecided, busy, failure];
}

/// The owner's "To review" list: money the server kept although it broke a rule.
class ReviewCubit extends Cubit<ReviewState> {
  ReviewCubit({
    required this.member,
    required WatchReviewFlagsUsecase watchFlags,
    required this.decide,
    required String currency,
    this.canDecide = true,
  }) : super(ReviewState(currency: currency)) {
    _sub = watchFlags(params: const NoParams()).listen((Either<Failure, List<ReviewFlagEntity>> r) {
      r.fold((_) {}, (List<ReviewFlagEntity> v) {
        if (!isClosed) {
          emit(state.copyWith(flags: v));
        }
      });
    });
  }

  final CurrentMember? member;

  /// `billing.review`: false reads the member's own entries only (a cashier sees what waits for a manager).
  final bool canDecide;
  final DecideReviewFlagUsecase decide;
  late final StreamSubscription<dynamic> _sub;

  void showDecided(bool on) => emit(state.copyWith(showDecided: on));

  Future<void> accept(ReviewFlagEntity f, {String? note}) => _decide(
    DecideFlagParams(
      flagId: f.id,
      entity: f.entity,
      entityId: f.entityId,
      accept: true,
      reasonText: note,
    ),
  );

  Future<void> reverse(ReviewFlagEntity f, String reason) => _decide(
    DecideFlagParams(
      flagId: f.id,
      entity: f.entity,
      entityId: f.entityId,
      accept: false,
      reasonText: reason,
      held: f.held,
    ),
  );

  /// Whether this member may decide [f]: never their own entry, except the owner (readiness D2).
  bool mayDecide(ReviewFlagEntity f) => canDecide && ReviewRules.mayDecide(member, f);

  Future<void> _decide(DecideFlagParams p) async {
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, Unit> r = await decide(params: (member: member, params: p));
    if (!isClosed) {
      emit(
        r.fold(
          (Failure f) => state.copyWith(busy: false, failure: () => f),
          (_) => state.copyWith(busy: false),
        ),
      );
    }
  }

  @override
  Future<void> close() {
    unawaited(_sub.cancel());
    return super.close();
  }
}
