import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/call_items/domain/call_grouping.dart';
import 'package:synapse/features/call_items/domain/call_item.dart';
import 'package:synapse/features/call_items/domain/call_items_usecases.dart';

/// What the call list of an absence may do (specs/011 US3). The use cases check again.
class CallListActions {
  const CallListActions({
    required this.member,
    required this.watchCalls,
    required this.mark,
    required this.rules,
  });

  final CurrentMember? member;
  final WatchAbsenceCallsUsecase watchCalls;
  final MarkCallGroupUsecase mark;

  /// The clinic's WhatsApp number and currency.
  final WatchClinicRulesUsecase rules;

  bool get canWork => CallListAccess.can(member);

  /// The member's branches only (the owner sees all; the server checks again).
  bool reaches(String branchId) => member == null || CallListAccess.reaches(member, branchId);
}

class AbsenceCallsState extends Equatable {
  const AbsenceCallsState({
    this.groups = const <CallGroup>[],
    this.loading = true,
    this.failure,
    this.busyKey,
    this.actionFailure,
    this.saved = 0,
    this.whatsapp,
    this.currency = 'EGP',
  });

  /// One per patient, still to phone first.
  final List<CallGroup> groups;
  final bool loading;
  final Failure? failure;

  /// The group being marked.
  final String? busyKey;

  /// The last mark could not be saved (shown once).
  final Failure? actionFailure;

  /// Counts the marks saved, so the screen can say so once per mark.
  final int saved;

  /// The clinic's WhatsApp number; null hides the WhatsApp button.
  final String? whatsapp;
  final String currency;

  int get toCall => groups.where((CallGroup g) => g.needsCall).length;

  AbsenceCallsState copyWith({
    List<CallGroup>? groups,
    bool? loading,
    Failure? failure,
    String? busyKey,
    bool clearBusy = false,
    Failure? actionFailure,
    bool clearAction = false,
    int? saved,
    String? whatsapp,
    bool clearWhatsapp = false,
    String? currency,
  }) => AbsenceCallsState(
    groups: groups ?? this.groups,
    loading: loading ?? this.loading,
    failure: failure ?? this.failure,
    busyKey: clearBusy ? null : (busyKey ?? this.busyKey),
    actionFailure: clearAction ? null : (actionFailure ?? this.actionFailure),
    saved: saved ?? this.saved,
    whatsapp: clearWhatsapp ? null : (whatsapp ?? this.whatsapp),
    currency: currency ?? this.currency,
  );

  @override
  List<Object?> get props => <Object?>[
    groups,
    loading,
    failure,
    busyKey,
    actionFailure,
    saved,
    whatsapp,
    currency,
  ];
}

/// The calls of one absence, live on every PC: one row per patient (specs/011 US3).
class AbsenceCallsCubit extends Cubit<AbsenceCallsState> {
  AbsenceCallsCubit({required this.actions, required this.absenceId})
    : super(const AbsenceCallsState());

  final CallListActions actions;
  final String absenceId;
  StreamSubscription<Either<Failure, List<CallGroup>>>? _calls;
  StreamSubscription<Either<Failure, ClinicRules>>? _rules;

  void watch() {
    unawaited(_calls?.cancel());
    unawaited(_rules?.cancel());
    _calls = actions.watchCalls(params: absenceId).listen((Either<Failure, List<CallGroup>> r) {
      if (isClosed) {
        return;
      }
      r.fold(
        (Failure f) => emit(state.copyWith(loading: false, failure: f)),
        (List<CallGroup> g) => emit(
          state.copyWith(
            loading: false,
            groups: g.where((CallGroup x) => actions.reaches(x.branchId)).toList(),
          ),
        ),
      );
    });
    _rules = actions.rules(params: const NoParams()).listen((Either<Failure, ClinicRules> r) {
      if (isClosed) {
        return;
      }
      r.fold((_) {}, (ClinicRules c) {
        emit(
          state.copyWith(
            whatsapp: c.patientWhatsapp,
            clearWhatsapp: c.patientWhatsapp == null,
            currency: c.currency,
          ),
        );
      });
    });
  }

  /// Told, No answer, Wrong number or Could not reach for the patient's whole call.
  Future<void> mark(CallGroup group, CallMark mark, {String? note}) async {
    if (state.busyKey != null) {
      return;
    }
    emit(state.copyWith(busyKey: group.key, clearAction: true));
    final Either<Failure, Unit> r = await actions.mark(
      params: MarkCallGroupParams(member: actions.member, group: group, mark: mark, note: note),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(clearBusy: true, actionFailure: f)),
      (_) => emit(state.copyWith(clearBusy: true, saved: state.saved + 1)),
    );
  }

  /// The screen showed the last failure.
  void shown() => emit(state.copyWith(clearAction: true));

  @override
  Future<void> close() async {
    await _calls?.cancel();
    await _rules?.cancel();
    return super.close();
  }
}
