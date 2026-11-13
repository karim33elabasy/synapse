import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';

class ClinicRulesState extends Equatable {
  const ClinicRulesState({
    this.rules,
    this.failure,
    this.busy = false,
    this.saved = 0,
    this.applied = 0,
  });

  final ClinicRules? rules;
  final Failure? failure;
  final bool busy;
  final int saved;
  final int applied;

  ClinicRulesState copyWith({
    ClinicRules? rules,
    Failure? Function()? failure,
    bool? busy,
    int? saved,
    int? applied,
  }) => ClinicRulesState(
    rules: rules ?? this.rules,
    failure: failure != null ? failure() : this.failure,
    busy: busy ?? this.busy,
    saved: saved ?? this.saved,
    applied: applied ?? this.applied,
  );

  @override
  List<Object?> get props => <Object?>[rules, failure, busy, saved, applied];
}

/// Settings > Clinic: Region and calendar, Booking and queue (specs/004 T057).
class ClinicRulesCubit extends Cubit<ClinicRulesState> {
  ClinicRulesCubit({
    required this.member,
    required this.watchClinicRulesUsecase,
    required this.saveClinicRulesUsecase,
    required this.applyBookingDefaultsToAllUsecase,
  }) : super(const ClinicRulesState());

  final CurrentMember? member;
  final WatchClinicRulesUsecase watchClinicRulesUsecase;
  final SaveClinicRulesUsecase saveClinicRulesUsecase;
  final ApplyBookingDefaultsToAllUsecase applyBookingDefaultsToAllUsecase;

  StreamSubscription<dynamic>? _sub;

  void start() {
    _sub = watchClinicRulesUsecase(params: const NoParams()).listen((
      Either<Failure, ClinicRules> r,
    ) {
      if (!isClosed) {
        r.fold(
          (Failure f) => emit(state.copyWith(failure: () => f)),
          (ClinicRules c) => emit(state.copyWith(rules: c)),
        );
      }
    });
  }

  /// Saves [patch] on the server (needs the internet).
  Future<void> save(Map<String, dynamic> patch) async {
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, Unit> r = await saveClinicRulesUsecase(
      params: SaveClinicRulesParams(patch: patch, member: member),
    );
    if (!isClosed) {
      r.fold(
        (Failure f) => emit(state.copyWith(busy: false, failure: () => f)),
        (_) => emit(state.copyWith(busy: false, saved: state.saved + 1)),
      );
    }
  }

  Future<void> applyToAll(BookingSettings s) async {
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, Unit> r = await applyBookingDefaultsToAllUsecase(
      params: (member: member, settings: s),
    );
    if (!isClosed) {
      r.fold(
        (Failure f) => emit(state.copyWith(busy: false, failure: () => f)),
        (_) => emit(state.copyWith(busy: false, applied: state.applied + 1)),
      );
    }
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
