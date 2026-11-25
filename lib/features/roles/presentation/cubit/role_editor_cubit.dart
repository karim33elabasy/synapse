import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/permission_catalogue.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/domain/params/roles_params.dart';
import 'package:synapse/features/roles/domain/usecases/roles_usecases.dart';

/// What saving will change, shown before the owner confirms.
class RoleSaveSummary extends Equatable {
  const RoleSaveSummary({
    required this.added,
    required this.removed,
    required this.limitsChanged,
    required this.memberCount,
  });

  final List<String> added;
  final List<String> removed;
  final bool limitsChanged;
  final int memberCount;

  List<String> get sensitiveAdded => _sensitive(added);
  List<String> get sensitiveRemoved => _sensitive(removed);
  List<String> get plainAdded => added.where((String k) => !_isSensitive(k)).toList();
  List<String> get plainRemoved => removed.where((String k) => !_isSensitive(k)).toList();

  bool get isEmpty => added.isEmpty && removed.isEmpty && !limitsChanged;

  static bool _isSensitive(String k) => PermissionCatalogue.byKey[k]?.isSensitive ?? false;
  static List<String> _sensitive(List<String> keys) => keys.where(_isSensitive).toList();

  @override
  List<Object?> get props => <Object?>[added, removed, limitsChanged, memberCount];
}

class RoleEditorState extends Equatable {
  const RoleEditorState({
    required this.name,
    required this.permissions,
    required this.limits,
    this.alsoOn = const <String>[],
    this.alsoOff = const <String>[],
    this.busy = false,
    this.saved = false,
    this.failure,
  });

  final String name;
  final Set<String> permissions;
  final RoleLimits limits;

  /// Keys the last toggle added or removed on its own, for the short note.
  final List<String> alsoOn;
  final List<String> alsoOff;
  final bool busy;
  final bool saved;
  final Failure? failure;

  RoleEditorState copyWith({
    String? name,
    Set<String>? permissions,
    RoleLimits? limits,
    List<String>? alsoOn,
    List<String>? alsoOff,
    bool? busy,
    bool? saved,
    Failure? Function()? failure,
  }) => RoleEditorState(
    name: name ?? this.name,
    permissions: permissions ?? this.permissions,
    limits: limits ?? this.limits,
    alsoOn: alsoOn ?? this.alsoOn,
    alsoOff: alsoOff ?? this.alsoOff,
    busy: busy ?? this.busy,
    saved: saved ?? this.saved,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[
    name,
    permissions,
    limits,
    alsoOn,
    alsoOff,
    busy,
    saved,
    failure,
  ];
}

/// The draft of one role: its name, keys and limits. [original] is null for a new role.
class RoleEditorCubit extends Cubit<RoleEditorState> {
  RoleEditorCubit({required this.original, required this.save, String? initialName})
    : super(
        RoleEditorState(
          name: original?.name ?? initialName ?? '',
          permissions: <String>{...?original?.permissions},
          limits: original?.limits ?? const RoleLimits(),
        ),
      );

  final Role? original;
  final SaveRoleUsecase save;

  bool get locked => original?.isOwner ?? false;

  void rename(String v) => emit(state.copyWith(name: v, failure: () => null));

  /// Turning a key on also turns on what it needs; turning it off also turns off what needs it.
  void toggle(String key, {required bool on}) {
    if (locked || PermissionCatalogue.ownerOnly.contains(key)) {
      return;
    }
    final Set<String> next = <String>{...state.permissions};
    final List<String> also = <String>[];
    if (on) {
      void add(String k) {
        if (next.add(k) && k != key) {
          also.add(k);
        }
        for (final String need in PermissionCatalogue.byKey[k]?.requires ?? const <String>[]) {
          if (!next.contains(need)) {
            add(need);
          }
        }
      }

      add(key);
      emit(state.copyWith(permissions: next, alsoOn: also, alsoOff: const <String>[]));
    } else {
      void remove(String k) {
        if (next.remove(k) && k != key) {
          also.add(k);
        }
        for (final PermissionDef d in PermissionCatalogue.all) {
          if (d.requires.contains(k) && next.contains(d.key)) {
            remove(d.key);
          }
        }
      }

      remove(key);
      emit(state.copyWith(permissions: next, alsoOn: const <String>[], alsoOff: also));
    }
  }

  void setLimits(RoleLimits v) => emit(state.copyWith(limits: v, failure: () => null));

  RoleSaveSummary summary() {
    final Set<String> before = original?.permissions ?? const <String>{};
    final List<String> added = (state.permissions.difference(before).toList())..sort();
    final List<String> removed = (before.difference(state.permissions).toList())..sort();
    return RoleSaveSummary(
      added: added,
      removed: removed,
      limitsChanged:
          original != null &&
          original!.limits.toJson().toString() != state.limits.toJson().toString(),
      memberCount: original?.memberCount ?? 0,
    );
  }

  /// A field the draft cannot be saved with, or null.
  String? get problem {
    final String n = state.name.trim();
    if (n.isEmpty || n.length > 40) {
      return 'name';
    }
    return state.limits.validate();
  }

  Future<void> submit() async {
    if (locked || problem != null) {
      return;
    }
    emit(state.copyWith(busy: true, failure: () => null));
    final Either<Failure, String> r = await save(
      params: SaveRoleParams(
        id: original?.id,
        name: state.name.trim(),
        // Owner-only keys (reports.money_ads) are never sent: the server refuses them in any role it saves.
        permissions: state.permissions.difference(PermissionCatalogue.ownerOnly),
        limits: state.limits,
      ),
    );
    if (isClosed) {
      return;
    }
    r.fold(
      (Failure f) => emit(state.copyWith(busy: false, failure: () => f)),
      (_) => emit(state.copyWith(busy: false, saved: true)),
    );
  }
}
