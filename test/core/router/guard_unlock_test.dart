import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/domain/params/pin_params.dart';
import 'package:synapse/core/auth/domain/params/register_device_params.dart';
import 'package:synapse/core/auth/domain/repo/device_repo.dart';
import 'package:synapse/core/auth/domain/repo/idle_lock_repo.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/auth/domain/usecases/idle_lock_usecases.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/auth/manager/idle_lock_cubit.dart';
import 'package:synapse/core/auth/manager/registration_gate.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/audit/data/audit_local.dart';
import 'package:synapse/features/audit/domain/audit_entry.dart';
import 'package:synapse/features/audit/domain/usecases/audit_usecases.dart';
import 'package:synapse/features/sign_in/presentation/manager/lock_cubit.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/fake_session_repo.dart';
import '../../helpers/pump_app.dart';

final DeviceRegistrationEntity _registration = DeviceRegistrationEntity(
  orgId: 'o',
  branchId: 'b',
  branchCode: 'MD',
  deviceId: 'd',
  deviceCode: 'A',
  deviceName: 'Reception 1',
  registeredAt: DateTime.utc(2026, 11, 12),
  orgName: 'Nile Dental',
  branchName: 'Maadi',
);

class _Device implements DeviceRepo {
  _Device([this.registrations]);

  final Stream<Either<Failure, DeviceRegistrationEntity?>>? registrations;

  @override
  Stream<Either<Failure, DeviceRegistrationEntity?>> watchRegistration() {
    return registrations ??
        Stream<Either<Failure, DeviceRegistrationEntity?>>.value(
          Right<Failure, DeviceRegistrationEntity?>(_registration),
        );
  }

  @override
  Future<Either<Failure, List<BranchEntity>>> fetchBranches({required String memberId}) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, bool>> hasPracticeData() => throw UnimplementedError();

  @override
  Future<Either<Failure, DeviceRegistrationEntity>> registerDevice({
    required RegisterDeviceRequest request,
  }) => throw UnimplementedError();
}

class _Idle implements IdleLockRepo {
  _Idle(this.minutes);

  final int minutes;

  @override
  Stream<Either<Failure, int>> watchIdleLockMinutes() =>
      Stream<Either<Failure, int>>.value(Right<Failure, int>(minutes));
}

class _AuditLocal implements AuditLocal {
  @override
  Stream<List<AuditEntry>> watch(AuditFilter f) => Stream<List<AuditEntry>>.value(<AuditEntry>[]);

  @override
  Future<List<({String id, String name})>> members() async => <({String id, String name})>[];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

SignedInMemberEntity _person(String id, String name) => SignedInMemberEntity(
  memberId: id,
  displayName: name,
  pinBlocked: false,
  failedPinAttempts: 0,
  needsPasswordChange: false,
  hasPin: true,
);

CurrentMember _member(String id) => CurrentMember(
  memberId: id,
  displayName: id,
  roleKey: id == 'own' ? RoleKey.owner : RoleKey.receptionist,
  permissions: <Permission>{Permission.patientsView, if (id == 'own') Permission.adminViewAuditLog},
);

/// A guarded page opened while the lock screen is up must be decided when somebody unlocks, not
/// when the app started (the "/reports shows not found after unlock" bug).
void main() {
  late FakeSessionRepo repo;
  SessionBloc? bloc;

  setUp(() {
    DevTools.debugOverride = false;
    registerFakeLocator();
    final _AuditLocal local = _AuditLocal();
    getIt
      ..registerSingleton<WatchAuditUsecase>(
        WatchAuditUsecase(local: local, member: () => _member('own')),
      )
      ..registerSingleton<ListAuditMembersUsecase>(ListAuditMembersUsecase(local: local));
    repo = FakeSessionRepo()
      ..unlockHandler = (UnlockParams p) => Right<Failure, CurrentMember>(_member(p.memberId));
  });

  tearDown(() async {
    await bloc?.close();
    DevTools.debugOverride = null;
    await getIt.reset();
  });

  Future<void> open(WidgetTester tester, String location) async {
    final SessionBloc session = SessionBloc(
      watchSignedInMembersUsecase: WatchSignedInMembersUsecase(repo: repo),
    )..add(const Started());
    bloc = session;
    final List<SingleChildWidget> providers = <SingleChildWidget>[
      BlocProvider<SessionBloc>.value(value: session),
      BlocProvider<IdleLockCubit>(
        create: (_) =>
            IdleLockCubit(watchIdleLockMinutesUsecase: WatchIdleLockMinutesUsecase(repo: _Idle(5)))
              ..watch(),
      ),
      RepositoryProvider<LockCubitFactory>.value(
        value: LockCubitFactory(
          (void Function(CurrentMember) onUnlocked) => LockCubit(
            unlockUsecase: UnlockUsecase(repo: repo),
            signInUsecase: SignInUsecase(repo: repo),
            setPinUsecase: SetPinUsecase(repo: repo),
            changeOwnPasswordUsecase: ChangeOwnPasswordUsecase(repo: repo),
            watchRegistrationUsecase: WatchRegistrationUsecase(repo: _Device()),
            onUnlocked: onUnlocked,
          ),
        ),
      ),
    ];
    final GoRouter router = AppRouter.create(lock: true, initialLocation: location);
    await pumpApp(tester, router: router, providers: providers, lockEnabled: true);
    await tester.pump();
    repo.emit(<SignedInMemberEntity>[_person(location.contains('audit') ? 'own' : 'rec', 'Dr X')]);
    await tester.pumpAndSettle();
  }

  Future<void> unlock(WidgetTester tester) async {
    final Map<String, LogicalKeyboardKey> keys = <String, LogicalKeyboardKey>{
      '2': LogicalKeyboardKey.digit2,
      '5': LogicalKeyboardKey.digit5,
      '8': LogicalKeyboardKey.digit8,
      '0': LogicalKeyboardKey.digit0,
    };
    for (final String d in '2580'.split('')) {
      await tester.sendKeyEvent(keys[d]!);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
  }

  testWidgets('a deep link opened behind the lock screen shows the page to a person who may', (
    WidgetTester tester,
  ) async {
    await open(tester, '/settings/audit');
    await unlock(tester);
    expect(find.text('We could not find this page'), findsNothing);
    expect(find.byKey(const ValueKey<String>('no_access')), findsNothing);
    expect(find.text('Audit log'), findsWidgets);
    expect(find.text('Today'), findsWidgets); // the page opens on its default range
  });

  testWidgets('a page the role may not open says who it is for, with a way back', (
    WidgetTester tester,
  ) async {
    await open(tester, '/settings/devices');
    await unlock(tester);
    expect(find.byKey(const ValueKey<String>('no_access')), findsOneWidget);
    expect(find.text('This page is for Owner'), findsOneWidget);
    expect(find.text('We could not find this page'), findsNothing);
    expect(find.byKey(const ValueKey<String>('no_access_back')), findsOneWidget);
  });

  testWidgets('a page that does not exist stays "not found"', (WidgetTester tester) async {
    await open(tester, '/no/such/page');
    await unlock(tester);
    expect(find.text('We could not find this page'), findsOneWidget);
  });
}
