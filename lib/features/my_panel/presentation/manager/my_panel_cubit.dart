import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/my_panel/domain/my_panel_repo.dart';
import 'package:synapse/features/my_panel/domain/my_profile.dart';

class MyPanelState extends Equatable {
  const MyPanelState({
    this.loading = true,
    this.profile,
    this.savingGender,
    this.failure,
    this.genderSaved = 0,
  });

  final bool loading;
  final MyProfile? profile;

  /// The gender being saved now (shown chosen while the server answers).
  final MemberGender? savingGender;
  final Failure? failure;

  /// Goes up by one each time the gender was saved (the screen shows a message).
  final int genderSaved;

  MyPanelState copyWith({
    bool? loading,
    MyProfile? profile,
    MemberGender? savingGender,
    bool clearSaving = false,
    Failure? failure,
    bool clearFailure = false,
    int? genderSaved,
  }) {
    return MyPanelState(
      loading: loading ?? this.loading,
      profile: profile ?? this.profile,
      savingGender: clearSaving ? null : (savingGender ?? this.savingGender),
      failure: clearFailure ? null : (failure ?? this.failure),
      genderSaved: genderSaved ?? this.genderSaved,
    );
  }

  @override
  List<Object?> get props => <Object?>[loading, profile, savingGender, failure, genderSaved];
}

/// "My panel" for the member working now: their details live, and "Address me as".
class MyPanelCubit extends Cubit<MyPanelState> {
  MyPanelCubit({
    required this.memberId,
    required this.watchProfileUsecase,
    required this.setMyGenderUsecase,
    this.onGenderSaved,
  }) : super(const MyPanelState());

  final String memberId;
  final WatchMyProfileUsecase watchProfileUsecase;
  final SetMyGenderUsecase setMyGenderUsecase;

  /// Applies the new wording at once (before the staff list syncs back).
  final Future<void> Function(String memberId, MemberGender gender)? onGenderSaved;

  StreamSubscription<Either<Failure, MyProfile?>>? _sub;

  void watch() {
    _sub?.cancel();
    _sub = watchProfileUsecase(params: memberId).listen((Either<Failure, MyProfile?> r) {
      if (isClosed) {
        return;
      }
      r.fold(
        (Failure f) => emit(state.copyWith(loading: false, failure: f)),
        (MyProfile? p) => emit(
          MyPanelState(
            loading: false,
            profile: p,
            savingGender: state.savingGender,
            failure: state.failure,
            genderSaved: state.genderSaved,
          ),
        ),
      );
    });
  }

  Future<void> setGender(MemberGender gender) async {
    if (state.savingGender != null || state.profile?.gender == gender) {
      return;
    }
    emit(state.copyWith(savingGender: gender, clearFailure: true));
    final Either<Failure, Unit> r = await setMyGenderUsecase(
      params: SetMyGenderParams(memberId: memberId, gender: gender),
    );
    if (isClosed) {
      return;
    }
    await r.fold((Failure f) async => emit(state.copyWith(clearSaving: true, failure: f)), (
      _,
    ) async {
      emit(state.copyWith(clearSaving: true, genderSaved: state.genderSaved + 1));
      await onGenderSaved?.call(memberId, gender);
    });
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
