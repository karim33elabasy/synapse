import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/domain/params/roles_params.dart';
import 'package:synapse/features/roles/domain/usecases/roles_usecases.dart';

class RolesState extends Equatable {
  const RolesState({
    this.roles = const <Role>[],
    this.loaded = false,
    this.busy = false,
    this.failure,
  });

  final List<Role> roles;
  final bool loaded;
  final bool busy;
  final Failure? failure;

  RolesState copyWith({
    List<Role>? roles,
    bool? loaded,
    bool? busy,
    Failure? Function()? failure,
  }) => RolesState(
    roles: roles ?? this.roles,
    loaded: loaded ?? this.loaded,
    busy: busy ?? this.busy,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[roles, loaded, busy, failure];
}

/// The roles list with member counts, and the list's own actions (copy, delete).
class RolesCubit extends Cubit<RolesState> {
  RolesCubit({required WatchRolesUsecase watch, required this.copy, required this.delete})
    : super(const RolesState()) {
    _sub = watch(params: const NoParams()).listen((Either<Failure, List<Role>> r) {
      if (isClosed) {
        return;
      }
      r.fold(
        (Failure f) => emit(state.copyWith(loaded: true, failure: () => f)),
        (List<Role> v) => emit(state.copyWith(roles: v, loaded: true, failure: () => null)),
      );
    });
  }

  final CopyRoleUsecase copy;
  final DeleteRoleReassignUsecase delete;
  late final StreamSubscription<dynamic> _sub;

  /// Returns the new role's id, or null with [RolesState.failure] set.
  Future<String?> copyRole(String sourceId, String name) async {
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, String> r = await copy(
      params: CopyRoleParams(sourceId: sourceId, name: name),
    );
    if (isClosed) {
      return null;
    }
    return r.fold(
      (Failure f) {
        emit(state.copyWith(busy: false, failure: () => f));
        return null;
      },
      (String id) {
        emit(state.copyWith(busy: false));
        return id;
      },
    );
  }

  Future<bool> deleteRole(String roleId, {String? replacementId}) async {
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, void> r = await delete(
      params: DeleteRoleParams(roleId: roleId, replacementId: replacementId),
    );
    if (isClosed) {
      return false;
    }
    return r.fold(
      (Failure f) {
        emit(state.copyWith(busy: false, failure: () => f));
        return false;
      },
      (_) {
        emit(state.copyWith(busy: false));
        return true;
      },
    );
  }

  void clearFailure() => emit(state.copyWith(failure: () => null));

  @override
  Future<void> close() {
    _sub.cancel();
    return super.close();
  }
}
