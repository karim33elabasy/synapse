import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/features/roles/domain/params/roles_params.dart';
import 'package:synapse/features/roles/domain/usecases/roles_usecases.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';
import 'package:synapse/features/settings/domain/usecases/settings_usecases.dart';

/// The clinic's members, live (offline too: from the synced copy).
class StaffListCubit extends StreamCubit<List<MemberEntity>> {
  StaffListCubit({required this.watchStaffUsecase});

  final WatchStaffUsecase watchStaffUsecase;

  void watch() => listenTo(watchStaffUsecase(params: const NoParams()));
}

enum StaffDone {
  added,
  reset,
  disabled,
  enabled,
  roleChanged,
  genderChanged,
  doctorChanged,
  unlocked,
  permissionsChanged,
}

sealed class StaffActionState extends Equatable {
  const StaffActionState();

  @override
  List<Object?> get props => const <Object?>[];
}

class StaffActionIdle extends StaffActionState {
  const StaffActionIdle({this.failure});

  final Failure? failure;

  @override
  List<Object?> get props => <Object?>[failure];
}

class StaffActionBusy extends StaffActionState {
  const StaffActionBusy();
}

class StaffActionDone extends StaffActionState {
  const StaffActionDone(this.what);

  final StaffDone what;

  @override
  List<Object?> get props => <Object?>[what];
}

/// One staff action at a time (add, reset, turn off or on, change role).
class StaffActionCubit extends Cubit<StaffActionState> {
  StaffActionCubit({
    required this.createUsecase,
    required this.resetUsecase,
    required this.setActiveUsecase,
    required this.setRoleUsecase,
    required this.setGenderUsecase,
    this.setMemberRoleUsecase,
    this.setDoctorUsecase,
    this.setAssistsDoctorUsecase,
    this.setPermissionsUsecase,
    this.signInLockedUsecase,
    this.unlockSignInUsecase,
  }) : super(const StaffActionIdle());

  /// Review D item 9: whether the sign-in is paused, and lifting it. Null hides the action.
  final SignInLockedUsecase? signInLockedUsecase;
  final UnlockSignInUsecase? unlockSignInUsecase;

  /// Whether [memberId]'s sign-in is paused after wrong passwords (false offline or unknown).
  Future<bool> signInLocked(String memberId) async {
    final SignInLockedUsecase? u = signInLockedUsecase;
    if (u == null) {
      return false;
    }
    return (await u(params: memberId)).fold((Failure _) => false, (bool v) => v);
  }

  Future<void> unlockSignIn(UnlockSignInParams p) {
    final UnlockSignInUsecase? u = unlockSignInUsecase;
    return u == null ? Future<void>.value() : _run(u(params: p), StaffDone.unlocked);
  }

  final CreateStaffMemberUsecase createUsecase;
  final ResetStaffPasswordUsecase resetUsecase;
  final SetStaffActiveUsecase setActiveUsecase;
  final SetStaffRoleUsecase setRoleUsecase;
  final SetStaffGenderUsecase setGenderUsecase;

  /// Slice 007: move a member to any role of the clinic (custom roles too). Null keeps the
  /// fixed Owner / Receptionist path only.
  final SetMemberRoleUsecase? setMemberRoleUsecase;

  /// Links a member to a doctor (slice 010). Null hides the picker.
  final SetStaffDoctorUsecase? setDoctorUsecase;

  /// Sets the doctor an assistant works with (specs/031 W-06). Null hides the picker.
  final SetStaffAssistsDoctorUsecase? setAssistsDoctorUsecase;

  /// A member's own permissions (specs/031 A). Null hides "Own permissions".
  final SetStaffPermissionsUsecase? setPermissionsUsecase;

  Future<void> _run(Future<Either<Failure, Unit>> call, StaffDone done) async {
    emit(const StaffActionBusy());
    final Either<Failure, Unit> r = await call;
    if (isClosed) {
      return;
    }
    emit(r.fold((Failure f) => StaffActionIdle(failure: f), (_) => StaffActionDone(done)));
  }

  Future<void> create(CreateStaffParams p) => _run(createUsecase(params: p), StaffDone.added);

  Future<void> reset(ResetPasswordParams p) => _run(resetUsecase(params: p), StaffDone.reset);

  Future<void> setActive(SetActiveParams p) =>
      _run(setActiveUsecase(params: p), p.isActive ? StaffDone.enabled : StaffDone.disabled);

  Future<void> setRole(SetRoleParams p) => _run(setRoleUsecase(params: p), StaffDone.roleChanged);

  /// Moves a member to a role by id. A refusal (for example `last_owner`) stays in the sheet.
  Future<void> setMemberRole(SetMemberRoleParams p) {
    final SetMemberRoleUsecase? u = setMemberRoleUsecase;
    if (u == null) {
      return Future<void>.value();
    }
    return _run(
      u(params: p).then((Either<Failure, void> r) => r.map((_) => unit)),
      StaffDone.roleChanged,
    );
  }

  Future<void> setGender(SetGenderParams p) =>
      _run(setGenderUsecase(params: p), StaffDone.genderChanged);

  Future<void> setDoctor(SetMemberDoctorParams p) {
    final SetStaffDoctorUsecase? u = setDoctorUsecase;
    if (u == null) {
      return Future<void>.value();
    }
    return _run(u(params: p), StaffDone.doctorChanged);
  }

  Future<void> setAssistsDoctor(SetMemberDoctorParams p) {
    final SetStaffAssistsDoctorUsecase? u = setAssistsDoctorUsecase;
    if (u == null) {
      return Future<void>.value();
    }
    return _run(u(params: p), StaffDone.doctorChanged);
  }

  Future<void> setPermissions(SetMemberPermissionsParams p) {
    final SetStaffPermissionsUsecase? u = setPermissionsUsecase;
    if (u == null) {
      return Future<void>.value();
    }
    return _run(u(params: p), StaffDone.permissionsChanged);
  }
}
