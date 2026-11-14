import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';
import 'package:synapse/features/settings/domain/usecases/settings_usecases.dart';

/// The clinic's members, live (offline too: from the synced copy).
class StaffListCubit extends StreamCubit<List<MemberEntity>> {
  StaffListCubit({required this.watchStaffUsecase});

  final WatchStaffUsecase watchStaffUsecase;

  void watch() => listenTo(watchStaffUsecase(params: const NoParams()));
}

enum StaffDone { added, reset, disabled, enabled, roleChanged, genderChanged }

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
  }) : super(const StaffActionIdle());

  final CreateStaffMemberUsecase createUsecase;
  final ResetStaffPasswordUsecase resetUsecase;
  final SetStaffActiveUsecase setActiveUsecase;
  final SetStaffRoleUsecase setRoleUsecase;
  final SetStaffGenderUsecase setGenderUsecase;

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

  Future<void> setGender(SetGenderParams p) =>
      _run(setGenderUsecase(params: p), StaffDone.genderChanged);
}
