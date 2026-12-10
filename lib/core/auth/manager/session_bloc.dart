import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/app_logger.dart';

// ----------------------------------------------------------------------------- events

sealed class SessionEvent extends Equatable {
  const SessionEvent();

  @override
  List<Object?> get props => const <Object?>[];
}

/// The app opened: start following the people signed in on this PC.
class Started extends SessionEvent {
  const Started();
}

/// A member typed the right PIN (or just chose one) and is now working.
class Unlocked extends SessionEvent {
  const Unlocked(this.member);

  final CurrentMember member;

  @override
  List<Object?> get props => <Object?>[member];
}

/// The unlocked member's role changed on the server (permissions or limits).
class RoleRefreshed extends SessionEvent {
  const RoleRefreshed(this.member);

  final CurrentMember member;

  @override
  List<Object?> get props => <Object?>[member];
}

class LockRequested extends SessionEvent {
  const LockRequested();
}

class IdleElapsed extends SessionEvent {
  const IdleElapsed();
}

/// "Switch user": the screen locks and the next person unlocks with their own PIN. Typed
/// content is handled by the draft guard before this event is sent (US3).
class SwitchUserRequested extends SessionEvent {
  const SwitchUserRequested();
}

class SignedOut extends SessionEvent {
  const SignedOut(this.memberId);

  final String memberId;

  @override
  List<Object?> get props => <Object?>[memberId];
}

class MembersChanged extends SessionEvent {
  const MembersChanged(this.members);

  final List<SignedInMemberEntity> members;

  @override
  List<Object?> get props => <Object?>[members];
}

// ----------------------------------------------------------------------------- states

sealed class SessionState extends Equatable {
  const SessionState();

  @override
  List<Object?> get props => const <Object?>[];
}

/// Before the first answer from the database. The window shows nothing from the app.
class SessionStarting extends SessionState {
  const SessionStarting();
}

/// A registered PC where nobody is signed in: the lock screen offers "Sign in" only.
class SessionNoMember extends SessionState {
  const SessionNoMember();
}

class SessionLocked extends SessionState {
  const SessionLocked({this.lastMemberId, this.members = const <SignedInMemberEntity>[]});

  /// The person most recently working, preselected on the lock screen.
  final String? lastMemberId;

  /// The people signed in on this PC, latest first (what the lock screen lists).
  final List<SignedInMemberEntity> members;

  @override
  List<Object?> get props => <Object?>[lastMemberId, members];
}

class SessionUnlocked extends SessionState {
  const SessionUnlocked(this.member, {this.roleChanged = false});

  final CurrentMember member;

  /// True once after the role changed under a working member: the screen shows a calm banner.
  final bool roleChanged;

  @override
  List<Object?> get props => <Object?>[member, roleChanged];
}

// ----------------------------------------------------------------------------- bloc

/// Who is working on this PC (app-wide). It owns lock, idle lock and the people list; the
/// PIN check itself is the unlock use case, called by the lock screen, which then sends
/// [Unlocked].
///
/// [onMemberChanged] tells the rest of the app who is acting (the stamp identity); it gets
/// null whenever nobody is unlocked.
class SessionBloc extends Bloc<SessionEvent, SessionState> {
  SessionBloc({required this.watchSignedInMembersUsecase, this.onMemberChanged, this.watchMember})
    : super(const SessionStarting()) {
    on<Started>(_onStarted);
    on<Unlocked>(_onUnlocked);
    on<RoleRefreshed>(_onRoleRefreshed);
    on<LockRequested>((LockRequested e, Emitter<SessionState> emit) => _lock(emit));
    on<IdleElapsed>((IdleElapsed e, Emitter<SessionState> emit) => _lock(emit));
    on<SwitchUserRequested>((SwitchUserRequested e, Emitter<SessionState> emit) => _lock(emit));
    on<SignedOut>(_onSignedOut);
    on<MembersChanged>(_onMembersChanged);
  }

  final WatchSignedInMembersUsecase watchSignedInMembersUsecase;
  final void Function(CurrentMember? member)? onMemberChanged;

  /// Follows the member's role while unlocked; null in tests that do not need it.
  final Stream<CurrentMember?> Function(String memberId)? watchMember;
  StreamSubscription<CurrentMember?>? _memberSub;

  StreamSubscription<Either<Failure, List<SignedInMemberEntity>>>? _subscription;
  List<SignedInMemberEntity> _members = const <SignedInMemberEntity>[];

  void _onStarted(Started event, Emitter<SessionState> emit) {
    _subscription?.cancel();
    _subscription = watchSignedInMembersUsecase(params: const NoParams())
        .listen((Either<Failure, List<SignedInMemberEntity>> result) {
          result.fold(
            (Failure f) => AppLogger.error('session: member list failed ${f.errorMessage}'),
            (List<SignedInMemberEntity> list) => add(MembersChanged(list)),
          );
        });
  }

  void _onUnlocked(Unlocked event, Emitter<SessionState> emit) {
    onMemberChanged?.call(event.member);
    emit(SessionUnlocked(event.member));
    _memberSub?.cancel();
    final Stream<CurrentMember?>? stream = watchMember?.call(event.member.memberId);
    _memberSub = stream?.listen((CurrentMember? m) {
      final SessionState s = state;
      if (m != null && s is SessionUnlocked) {
        // Set and limits compared by value: every write to members/roles re-emits the same role.
        if (!setEquals(m.permissions, s.member.permissions) || m.limits != s.member.limits) {
          add(RoleRefreshed(m));
        }
      }
    });
  }

  void _onRoleRefreshed(RoleRefreshed event, Emitter<SessionState> emit) {
    final SessionState s = state;
    if (s is! SessionUnlocked || s.member.memberId != event.member.memberId) {
      return;
    }
    onMemberChanged?.call(event.member);
    emit(SessionUnlocked(event.member, roleChanged: true));
  }

  void _lock(Emitter<SessionState> emit) {
    final SessionState current = state;
    if (current is SessionUnlocked) {
      _memberSub?.cancel();
      onMemberChanged?.call(null);
      if (current.member.isSystem) {
        // The Synapse team is never on the lock screen's list (specs/016 US7): it enters again
        // through its own link.
        emit(
          _members.isEmpty
              ? const SessionNoMember()
              : SessionLocked(lastMemberId: _members.first.memberId, members: _members),
        );
        return;
      }
      emit(SessionLocked(lastMemberId: current.member.memberId, members: _members));
    }
  }

  void _onSignedOut(SignedOut event, Emitter<SessionState> emit) {
    _applyMembers(
      _members.where((SignedInMemberEntity m) => m.memberId != event.memberId).toList(),
      emit,
    );
  }

  void _onMembersChanged(MembersChanged event, Emitter<SessionState> emit) =>
      _applyMembers(event.members, emit);

  void _applyMembers(List<SignedInMemberEntity> members, Emitter<SessionState> emit) {
    _members = members;
    final SessionState current = state;
    if (current is SessionUnlocked && current.member.isSystem) {
      // The Synapse team works from memory and is never in the saved list: changes to the list
      // do not lock it out.
      return;
    }
    if (members.isEmpty) {
      onMemberChanged?.call(null);
      emit(const SessionNoMember());
      return;
    }
    if (current is SessionUnlocked) {
      final SignedInMemberEntity? me = _find(members, current.member.memberId);
      // Somebody who vanished (signed out, disabled) or lost their PIN (reset by the Owner)
      // is locked out at once.
      // The same when the server ended their saved sign-in: nothing they do would be saved.
      if (me == null || !me.hasPin || me.sessionEnded) {
        onMemberChanged?.call(null);
        emit(SessionLocked(lastMemberId: me?.memberId ?? members.first.memberId, members: members));
      }
      return;
    }
    final String? last = current is SessionLocked ? current.lastMemberId : null;
    final String preselected = (last != null && _find(members, last) != null)
        ? last
        : members.first.memberId;
    emit(SessionLocked(lastMemberId: preselected, members: members));
  }

  static SignedInMemberEntity? _find(List<SignedInMemberEntity> list, String id) {
    for (final SignedInMemberEntity m in list) {
      if (m.memberId == id) {
        return m;
      }
    }
    return null;
  }

  /// The people signed in on this PC, latest first (for the lock screen's first paint).
  List<SignedInMemberEntity> get members => _members;

  @override
  Future<void> close() {
    _subscription?.cancel();
    _memberSub?.cancel();
    return super.close();
  }
}
