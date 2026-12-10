import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/domain/params/pin_params.dart';
import 'package:synapse/core/auth/domain/params/sign_in_params.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/sign_in/presentation/manager/team_enter_cubit.dart';

/// Where the lock screen is.
enum LockStep {
  /// Who is working? (the people signed in on this PC)
  people,

  /// Type the PIN of [LockScreenState.memberId].
  pin,

  /// Sign in with a sign-in name and password (online).
  signIn,

  /// Choose a PIN for [LockScreenState.memberId] (online).
  choosePin,

  /// Choose a new password after an Owner's reset (online).
  changePassword,
}

class LockScreenState extends Equatable {
  const LockScreenState({
    this.step = LockStep.people,
    this.memberId,
    this.busy = false,
    this.failure,
    this.forgot = false,
    this.clinicName = '',
    this.attempt = 0,
    this.pinLength = 4,
  });

  final LockStep step;
  final String? memberId;
  final bool busy;

  /// Why the last action did not work (wrong PIN with tries left, needs internet, ...).
  final Failure? failure;

  /// "Forgot your PIN?" explanation is open.
  final bool forgot;
  final String clinicName;

  /// Counts failed PIN attempts so the screen can clear what was typed.
  final int attempt;

  /// How many digits the new PIN of [memberId] needs (6 for approvers), shown before typing.
  final int pinLength;

  LockScreenState copyWith({
    LockStep? step,
    String? memberId,
    bool? busy,
    Failure? failure,
    bool clearFailure = false,
    bool? forgot,
    String? clinicName,
    int? attempt,
    int? pinLength,
    bool clearMember = false,
  }) {
    return LockScreenState(
      step: step ?? this.step,
      memberId: clearMember ? null : (memberId ?? this.memberId),
      busy: busy ?? this.busy,
      failure: clearFailure ? null : (failure ?? this.failure),
      forgot: forgot ?? this.forgot,
      clinicName: clinicName ?? this.clinicName,
      attempt: attempt ?? this.attempt,
      pinLength: pinLength ?? this.pinLength,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    step,
    memberId,
    busy,
    failure,
    forgot,
    clinicName,
    attempt,
    pinLength,
  ];
}

/// Drives the lock screen. It owns no session: when a PIN is right it hands the acting member
/// to [onUnlocked] (which sends `Unlocked` to the `SessionBloc`).
class LockCubit extends Cubit<LockScreenState> {
  LockCubit({
    required this.unlockUsecase,
    required this.signInUsecase,
    required this.setPinUsecase,
    required this.changeOwnPasswordUsecase,
    required this.watchRegistrationUsecase,
    required this.onUnlocked,
    this.signOutUsecase,
  }) : super(const LockScreenState()) {
    watchRegistrationUsecase(params: const NoParams())
        .listen((Either<Failure, DeviceRegistrationEntity?> r) {
          r.fold((Failure _) {}, (DeviceRegistrationEntity? reg) {
            if (!isClosed && reg != null) {
              emit(state.copyWith(clinicName: reg.orgName));
            }
          });
        });
  }

  final UnlockUsecase unlockUsecase;

  /// Set when the PIN just typed is shorter than this member's rule; read once by [takeShortPinNotice].
  bool shortPinNotice = false;

  /// Whether to ask the member who just unlocked for a longer PIN (true once).
  bool takeShortPinNotice() {
    final bool v = shortPinNotice;
    shortPinNotice = false;
    return v;
  }

  final SignInUsecase signInUsecase;
  final SetPinUsecase setPinUsecase;
  final ChangeOwnPasswordUsecase changeOwnPasswordUsecase;
  final WatchRegistrationUsecase watchRegistrationUsecase;
  final void Function(CurrentMember member) onUnlocked;

  /// Removes a person from this PC's quick sign-in (the x beside their name). Null hides the x.
  final SignOutOfThisPcUsecase? signOutUsecase;

  /// Back to the people list, or straight to the PIN when one person is signed in (only when
  /// [autoChoose]; a person pressing Back stays on the list so they can sign in as someone else).
  void showPeople(List<SignedInMemberEntity> people, {String? preselect, bool autoChoose = true}) {
    if (people.isEmpty) {
      emit(
        state.copyWith(step: LockStep.signIn, clearMember: true, clearFailure: true, forgot: false),
      );
      return;
    }
    emit(
      state.copyWith(step: LockStep.people, clearMember: true, clearFailure: true, forgot: false),
    );
    if (autoChoose && people.length == 1) {
      choose(people.first);
    }
  }

  /// One step back on the lock screen (the Back button, Esc, the system back gesture). Returns
  /// false when there is nowhere to go back to (the first step, or a forced password change).
  bool back(List<SignedInMemberEntity> people) {
    if (state.busy || state.step == LockStep.changePassword) {
      return false;
    }
    if (state.step == LockStep.people) {
      return false;
    }
    if (people.isEmpty && state.step == LockStep.signIn) {
      return false;
    }
    showPeople(people, autoChoose: false);
    return true;
  }

  /// The people signed in on this PC changed while the lock screen is already open (for
  /// example a wrong PIN raised the failed-attempt count). Keeps the current step and what it
  /// shows; only goes back to the list when the chosen person is gone, and to "Sign in" when
  /// their PIN got blocked.
  void peopleChanged(List<SignedInMemberEntity> people) {
    if (people.isEmpty) {
      showPeople(people);
      return;
    }
    final String? id = state.memberId;
    if (id == null) {
      return;
    }
    final SignedInMemberEntity? me = people
        .where((SignedInMemberEntity p) => p.memberId == id)
        .firstOrNull;
    if (me == null) {
      if (state.step == LockStep.pin || state.step == LockStep.choosePin) {
        showPeople(people);
      }
      return;
    }
    if (me.sessionEnded && state.step == LockStep.pin && !state.busy) {
      emit(state.copyWith(step: LockStep.signIn, failure: const SessionEndedFailure()));
    } else if (me.pinBlocked && state.step == LockStep.pin && !state.busy) {
      emit(state.copyWith(step: LockStep.signIn, failure: const PinBlockedFailure()));
    }
  }

  /// Somebody tapped their name.
  void choose(SignedInMemberEntity person) {
    if (person.sessionEnded) {
      emit(
        state.copyWith(
          step: LockStep.signIn,
          memberId: person.memberId,
          failure: const SessionEndedFailure(),
          forgot: false,
        ),
      );
      return;
    }
    if (person.pinBlocked) {
      emit(
        state.copyWith(
          step: LockStep.signIn,
          memberId: person.memberId,
          failure: const PinBlockedFailure(),
          forgot: false,
        ),
      );
      return;
    }
    emit(
      state.copyWith(
        step: person.hasPin ? LockStep.pin : LockStep.choosePin,
        memberId: person.memberId,
        clearFailure: true,
        forgot: false,
      ),
    );
  }

  /// Removes [memberId] from this PC: their name leaves the list and their saved session is forgotten,
  /// so they sign in with their password next time. Nothing in the clinic changes. Refused while their
  /// work has not reached the clinic yet (the failure says how many changes are waiting).
  Future<bool> removePerson(String memberId) async {
    final SignOutOfThisPcUsecase? usecase = signOutUsecase;
    if (usecase == null || state.busy) {
      return false;
    }
    emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> r = await usecase(params: memberId);
    if (isClosed) {
      return false;
    }
    return r.fold(
      (Failure f) {
        emit(state.copyWith(busy: false, failure: f));
        return false;
      },
      (_) {
        emit(
          state.copyWith(step: LockStep.people, busy: false, clearMember: true, clearFailure: true),
        );
        return true;
      },
    );
  }

  void showSignIn() => emit(
    state.copyWith(step: LockStep.signIn, clearMember: true, clearFailure: true, forgot: false),
  );

  @override
  void onChange(Change<LockScreenState> change) {
    super.onChange(change);
    final LockScreenState next = change.nextState;
    final String? id = next.memberId;
    if (id != null &&
        next.step == LockStep.choosePin &&
        (change.currentState.step != LockStep.choosePin || change.currentState.memberId != id)) {
      unawaited(_loadPinLength(id));
    }
  }

  Future<void> _loadPinLength(String id) async {
    final int n = await setPinUsecase.requiredLength(id);
    if (!isClosed && state.memberId == id && state.pinLength != n) {
      emit(state.copyWith(pinLength: n));
    }
  }

  void toggleForgot() => emit(state.copyWith(forgot: !state.forgot));

  Future<void> submitPin(String pin) async {
    final String? id = state.memberId;
    if (id == null || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, CurrentMember> r = await unlockUsecase(
      params: UnlockParams(memberId: id, pin: pin),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) {
        if (f is PinBlockedFailure || f is SessionEndedFailure) {
          emit(
            state.copyWith(
              busy: false,
              step: LockStep.signIn,
              failure: f,
              attempt: state.attempt + 1,
            ),
          );
        } else if (f is PinNotSetFailure) {
          emit(state.copyWith(busy: false, step: LockStep.choosePin, failure: f));
        } else {
          emit(state.copyWith(busy: false, failure: f, attempt: state.attempt + 1));
        }
      },
      (CurrentMember m) {
        emit(state.copyWith(busy: false, clearFailure: true));
        // An approver still on a 4- or 5-digit PIN is asked to change it (review D item 9); it keeps working.
        shortPinNotice = AuthValidators.pinTooShortFor(m, pin);
        onUnlocked(m);
      },
    );
  }

  Future<void> signIn({required String signInName, required String password}) async {
    if (state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearFailure: true));
    final bool forced = state.failure is PinBlockedFailure || state.forgot;
    final Either<Failure, MemberEntity> r = await signInUsecase(
      params: SignInParams(signInName: signInName, password: password),
    );
    if (isClosed) {
      return;
    }
    r.fold((Failure f) => emit(state.copyWith(busy: false, failure: f)), (MemberEntity m) {
      final LockStep next = m.mustChangePassword
          ? LockStep.changePassword
          : (!m.hasPin || forced ? LockStep.choosePin : LockStep.pin);
      emit(
        state.copyWith(busy: false, step: next, memberId: m.id, clearFailure: true, forgot: false),
      );
    });
  }

  Future<void> changePassword({required String newPassword, required String confirm}) async {
    final String? id = state.memberId;
    if (id == null || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> r = await changeOwnPasswordUsecase(
      params: ChangePasswordRequest(
        memberId: id,
        params: ChangePasswordParams(newPassword: newPassword, confirm: confirm),
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(busy: false, failure: f)),
      (_) => emit(state.copyWith(busy: false, step: LockStep.choosePin, clearFailure: true)),
    );
  }

  /// Saves the chosen PIN (online), then unlocks with it: the person is working at once.
  Future<void> savePin({required String pin, required String confirm}) async {
    final String? id = state.memberId;
    if (id == null || state.busy) {
      return;
    }
    emit(state.copyWith(busy: true, clearFailure: true));
    final Either<Failure, Unit> saved = await setPinUsecase(
      params: SetPinRequest(
        memberId: id,
        params: SetPinParams(pin: pin, confirm: confirm),
      ),
    );
    if (isClosed) {
      return;
    }
    await saved.fold((Failure f) async => emit(state.copyWith(busy: false, failure: f)), (_) async {
      emit(state.copyWith(busy: false));
      await submitPin(pin);
    });
  }
}

/// Creates the lock cubit. Provided by `AppProviders` (composition root).
class LockCubitFactory {
  const LockCubitFactory(this.create, {this.createTeamEnter});

  final LockCubit Function(void Function(CurrentMember member) onUnlocked) create;

  /// The "Synapse team" entry (specs/016 US7); null hides its link.
  final TeamEnterCubit Function()? createTeamEnter;
}
