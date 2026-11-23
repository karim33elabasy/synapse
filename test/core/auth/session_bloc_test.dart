import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/domain/repo/session_repo.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/failure/failure.dart';

import '../../helpers/fake_session_repo.dart';

SignedInMemberEntity _p(String id, {bool hasPin = true, bool blocked = false}) =>
    SignedInMemberEntity(
      memberId: id,
      displayName: id,
      pinBlocked: blocked,
      failedPinAttempts: blocked ? 5 : 0,
      needsPasswordChange: false,
      hasPin: hasPin,
    );

CurrentMember _m(String id) => CurrentMember(
  memberId: id,
  displayName: id,
  roleKey: RoleKey.receptionist,
  permissions: const <Permission>{Permission.patientsView},
);

void main() {
  late FakeSessionRepo repo;
  late List<CurrentMember?> acting;
  late StreamController<CurrentMember?> watched;

  SessionBloc build() {
    repo = FakeSessionRepo();
    acting = <CurrentMember?>[];
    return SessionBloc(
      watchSignedInMembersUsecase: WatchSignedInMembersUsecase(repo: repo),
      onMemberChanged: acting.add,
    );
  }

  blocTest<SessionBloc, SessionState>(
    'the Synapse team works without being in the list; locking leaves it off the lock screen',
    build: build,
    act: (SessionBloc b) async {
      b.add(const Started());
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[]);
      await Future<void>.delayed(Duration.zero);
      b.add(
        const Unlocked(
          CurrentMember(
            memberId: 'team',
            displayName: 'Synapse',
            roleKey: RoleKey.synapseTeam,
            permissions: <Permission>{Permission.settingsClinic},
            isSystem: true,
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('mona')]);
      await Future<void>.delayed(Duration.zero);
      b.add(const LockRequested());
    },
    expect: () => <Matcher>[
      isA<SessionNoMember>(),
      isA<SessionUnlocked>(),
      isA<SessionLocked>().having((SessionLocked s) => s.lastMemberId, 'lastMemberId', 'mona'),
    ],
  );

  blocTest<SessionBloc, SessionState>(
    'Started with nobody signed in -> NoMember',
    build: build,
    act: (SessionBloc b) async {
      b.add(const Started());
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[]);
    },
    expect: () => <Matcher>[isA<SessionNoMember>()],
  );

  blocTest<SessionBloc, SessionState>(
    'Started with people -> Locked on the most recent one',
    build: build,
    act: (SessionBloc b) async {
      b.add(const Started());
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('mona'), _p('hala')]);
    },
    expect: () => <Matcher>[
      isA<SessionLocked>().having((SessionLocked s) => s.lastMemberId, 'lastMemberId', 'mona'),
    ],
  );

  blocTest<SessionBloc, SessionState>(
    'unlock -> Unlocked, tells the app who is acting; lock and idle -> Locked(last member)',
    build: build,
    act: (SessionBloc b) async {
      b.add(const Started());
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('mona')]);
      await Future<void>.delayed(Duration.zero);
      b.add(Unlocked(_m('mona')));
      await Future<void>.delayed(Duration.zero);
      b.add(const LockRequested());
      await Future<void>.delayed(Duration.zero);
      b.add(Unlocked(_m('mona')));
      await Future<void>.delayed(Duration.zero);
      b.add(const IdleElapsed());
    },
    expect: () => <Matcher>[
      isA<SessionLocked>().having((SessionLocked s) => s.lastMemberId, 'lastMemberId', 'mona'),
      isA<SessionUnlocked>(),
      isA<SessionLocked>().having((SessionLocked s) => s.lastMemberId, 'lastMemberId', 'mona'),
      isA<SessionUnlocked>(),
      isA<SessionLocked>().having((SessionLocked s) => s.lastMemberId, 'lastMemberId', 'mona'),
    ],
    verify: (_) => expect(acting.map((CurrentMember? m) => m?.memberId), <String?>[
      'mona',
      null,
      'mona',
      null,
    ]),
  );

  blocTest<SessionBloc, SessionState>(
    'lock while locked does nothing',
    build: build,
    act: (SessionBloc b) async {
      b.add(const Started());
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('mona')]);
      await Future<void>.delayed(Duration.zero);
      b.add(const LockRequested());
      b.add(const IdleElapsed());
    },
    expect: () => <Matcher>[
      isA<SessionLocked>().having((SessionLocked s) => s.lastMemberId, 'lastMemberId', 'mona'),
    ],
  );

  blocTest<SessionBloc, SessionState>(
    'an unlocked member who loses their PIN (reset by the Owner) is locked at once',
    build: build,
    act: (SessionBloc b) async {
      b.add(const Started());
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('mona'), _p('hala')]);
      await Future<void>.delayed(Duration.zero);
      b.add(Unlocked(_m('mona')));
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('mona', hasPin: false), _p('hala')]);
    },
    skip: 2,
    expect: () => <Matcher>[
      isA<SessionLocked>().having((SessionLocked s) => s.lastMemberId, 'lastMemberId', 'mona'),
    ],
  );

  blocTest<SessionBloc, SessionState>(
    'an unlocked member whose account is disabled (removed from the list) is locked at once',
    build: build,
    act: (SessionBloc b) async {
      b.add(const Started());
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('mona'), _p('hala')]);
      await Future<void>.delayed(Duration.zero);
      b.add(Unlocked(_m('mona')));
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('hala')]);
    },
    skip: 2,
    expect: () => <Matcher>[
      isA<SessionLocked>().having((SessionLocked s) => s.lastMemberId, 'lastMemberId', 'hala'),
    ],
    verify: (_) => expect(acting.last, isNull),
  );

  blocTest<SessionBloc, SessionState>(
    'the last person signing out leaves NoMember',
    build: build,
    act: (SessionBloc b) async {
      b.add(const Started());
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('mona')]);
      await Future<void>.delayed(Duration.zero);
      b.add(const SignedOut('mona'));
    },
    skip: 1,
    expect: () => <Matcher>[isA<SessionNoMember>()],
  );

  blocTest<SessionBloc, SessionState>(
    'a blocked person stays in the list, so the lock screen can ask for a full sign-in',
    build: build,
    act: (SessionBloc b) async {
      b.add(const Started());
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('mona', blocked: true)]);
    },
    expect: () => <Matcher>[
      isA<SessionLocked>().having((SessionLocked s) => s.lastMemberId, 'lastMemberId', 'mona'),
    ],
    verify: (SessionBloc b) => expect(b.members.single.pinBlocked, isTrue),
  );

  blocTest<SessionBloc, SessionState>(
    'while locked, a changed list keeps the preselected person if still there',
    build: build,
    act: (SessionBloc b) async {
      b.add(const Started());
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('mona'), _p('hala')]);
      await Future<void>.delayed(Duration.zero);
      repo.emit(<SignedInMemberEntity>[_p('hala'), _p('mona')]);
    },
    expect: () => <Matcher>[
      isA<SessionLocked>().having((SessionLocked s) => s.lastMemberId, 'lastMemberId', 'mona'),
      // The list changed (order), so the lock screen gets it; the preselected person stays.
      isA<SessionLocked>().having((SessionLocked s) => s.lastMemberId, 'lastMemberId', 'mona'),
    ],
  );

  test('a failing member list is logged and ignored', () async {
    final SessionBloc b = build();
    b.add(const Started());
    await Future<void>.delayed(Duration.zero);
    repo.emitFailure(const StorageFailure());
    await Future<void>.delayed(Duration.zero);
    expect(b.state, const SessionStarting());
    await b.close();
  });

  test('the repo is a SessionRepo', () {
    final SessionRepo r = FakeSessionRepo();
    expect(r, isNotNull);
    expect(const Right<Failure, int>(1).isRight(), isTrue);
  });

  blocTest<SessionBloc, SessionState>(
    'role changed under an unlocked member -> rebuilt with the roleChanged flag',
    build: () {
      final StreamController<CurrentMember?> roles = StreamController<CurrentMember?>();
      addTearDown(roles.close);
      repo = FakeSessionRepo();
      acting = <CurrentMember?>[];
      final SessionBloc bloc = SessionBloc(
        watchSignedInMembersUsecase: WatchSignedInMembersUsecase(repo: repo),
        onMemberChanged: acting.add,
        watchMember: (String id) => roles.stream,
      );
      watched = roles;
      return bloc;
    },
    act: (SessionBloc b) async {
      b.add(Unlocked(_m('a')));
      await Future<void>.delayed(Duration.zero);
      watched.add(
        const CurrentMember(
          memberId: 'a',
          displayName: 'a',
          roleKey: RoleKey.receptionist,
          permissions: <Permission>{Permission.patientsView, Permission.billingCollect},
        ),
      );
      await Future<void>.delayed(Duration.zero);
    },
    expect: () => <Matcher>[
      isA<SessionUnlocked>().having((SessionUnlocked s) => s.roleChanged, 'roleChanged', false),
      isA<SessionUnlocked>().having((SessionUnlocked s) => s.roleChanged, 'roleChanged', true),
    ],
  );
}
