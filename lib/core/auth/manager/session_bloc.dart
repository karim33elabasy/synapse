import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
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
  const SessionUnlocked(this.member);

  final CurrentMember member;

  @override
  List<Object?> get props => <Object?>[member];
}

// ----------------------------------------------------------------------------- bloc

/// Who is working on this PC (app-wide). It owns lock, idle lock and the people list; the
/// PIN check itself is the unlock use case, called by the lock screen, which then sends
/// [Unlocked].
///
/// [onMemberChanged] tells the rest of the app who is acting (the stamp identity); it gets
/// null whenever nobody is unlocked.
class SessionBloc extends Bloc<SessionEvent, SessionState> {
  SessionBloc({required this.watchSignedInMembersUsecase, this.onMemberChanged})
    : super(const SessionStarting()) {
    on<Started>(_onStarted);
    on<Unlocked>(_onUnlocked);
    on<LockRequested>((LockRequested e, Emitter<SessionState> emit) => _lock(emit));
    on<IdleElapsed>((IdleElapsed e, Emitter<SessionState> emit) => _lock(emit));
    on<SwitchUserRequested>((SwitchUserRequested e, Emitter<SessionState> emit) => _lock(emit));
    on<SignedOut>(_onSignedOut);
    on<MembersChanged>(_onMembersChanged);
  }

  final WatchSignedInMembersUsecase watchSignedInMembersUsecase;
  final void Function(CurrentMember? member)? onMemberChanged;

  StreamSubscription<Either<Failure, List<SignedInMemberEntity>>>? _subscription;
  List<SignedInMemberEntity> _members = const <SignedInMemberEntity>[];

  void _onStarted(Started event, Emitter<SessionState> emit) {
    _subscription?.cancel();
    _subscription = watchSignedInMembersUsecase(params: const NoParams()).listen((
      Either<Failure, List<SignedInMemberEntity>> result,
    ) {
      result.fold(
        (Failure f) => AppLogger.error('session: member list failed ${f.errorMessage}'),
        (List<SignedInMemberEntity> list) => add(MembersChanged(list)),
      );
    });
  }

  void _onUnlocked(Unlocked event, Emitter<SessionState> emit) {
    onMemberChanged?.call(event.member);
    emit(SessionUnlocked(event.member));
  }

  void _lock(Emitter<SessionState> emit) {
    final SessionState current = state;
    if (current is SessionUnlocked) {
      onMemberChanged?.call(null);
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
    if (members.isEmpty) {
      onMemberChanged?.call(null);
      emit(const SessionNoMember());
      return;
    }
    if (current is SessionUnlocked) {
      final SignedInMemberEntity? me = _find(members, current.member.memberId);
      // Somebody who vanished (signed out, disabled) or lost their PIN (reset by the Owner)
      // is locked out at once.
      if (me == null || !me.hasPin) {
        onMemberChanged?.call(null);
        emit(SessionLocked(lastMemberId: members.first.memberId, members: members));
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
    return super.close();
  }
}
