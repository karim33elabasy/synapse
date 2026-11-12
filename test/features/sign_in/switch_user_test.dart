import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/sign_in/presentation/manager/lock_cubit.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/fake_session_repo.dart';
import '../../helpers/pump_app.dart';

class _Device implements DeviceRepo {
  @override
  Stream<Either<Failure, DeviceRegistrationEntity?>> watchRegistration() {
    return Stream<Either<Failure, DeviceRegistrationEntity?>>.value(
      Right<Failure, DeviceRegistrationEntity?>(
        DeviceRegistrationEntity(
          orgId: 'o',
          branchId: 'b',
          branchCode: 'MD',
          deviceId: 'd',
          deviceCode: 'A',
          deviceName: 'Reception 1',
          registeredAt: DateTime.utc(2026, 11, 12),
          orgName: 'Nile Dental',
          branchName: 'Maadi',
        ),
      ),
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

SignedInMemberEntity _person(String id, String name, {bool hasPin = true, bool blocked = false}) =>
    SignedInMemberEntity(
      memberId: id,
      displayName: name,
      pinBlocked: blocked,
      failedPinAttempts: blocked ? 5 : 0,
      needsPasswordChange: false,
      hasPin: hasPin,
    );

CurrentMember _member(String id, String name) => CurrentMember(
  memberId: id,
  displayName: name,
  roleKey: RoleKey.receptionist,
  permissions: const <Permission>{Permission.patientsView, Permission.patientsCreate},
);

void main() {
  late FakeSessionRepo repo;
  SessionBloc? bloc;
  int wrongCount = 0;
  late FakePatientsRepo patients;

  setUp(() {
    DevTools.debugOverride = false;
    patients = registerFakeLocator();
    repo = FakeSessionRepo();
    getIt.registerLazySingleton(() => WatchRegistrationUsecase(repo: _Device()));
    getIt.registerLazySingleton(() => SignOutOfThisPcUsecase(repo: repo));
    wrongCount = 0;
    repo.unlockHandler = (UnlockParams p) {
      if (p.pin == '2580') {
        return Right<Failure, CurrentMember>(
          _member(p.memberId, p.memberId == 'mona' ? 'Mona Ali' : 'Hala Samir'),
        );
      }
      wrongCount++;
      return Left<Failure, CurrentMember>(WrongPinFailure(triesLeft: 5 - wrongCount));
    };
  });

  tearDown(() async {
    await bloc?.close();
    DevTools.debugOverride = null;
    await getIt.reset();
  });

  Future<void> open(
    WidgetTester tester,
    List<SignedInMemberEntity> people, {
    int idleMinutes = 5,
    Locale locale = const Locale('en'),
  }) async {
    // Built inside the test body so its event loop runs under the test's clock.
    final SessionBloc session = SessionBloc(
      watchSignedInMembersUsecase: WatchSignedInMembersUsecase(repo: repo),
    )..add(const Started());
    bloc = session;
    final List<SingleChildWidget> providers = <SingleChildWidget>[
      BlocProvider<SessionBloc>.value(value: session),
      BlocProvider<IdleLockCubit>(
        create: (_) => IdleLockCubit(
          watchIdleLockMinutesUsecase: WatchIdleLockMinutesUsecase(repo: _Idle(idleMinutes)),
        )..watch(),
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
    await pumpApp(
      tester,
      router: AppRouter.create(lock: true),
      providers: providers,
      lockEnabled: true,
      locale: locale,
    );
    await tester.pump();
    repo.emit(people);
    await tester.pumpAndSettle();
  }

  Future<void> typePin(WidgetTester tester, String pin) async {
    final Map<String, LogicalKeyboardKey> keys = <String, LogicalKeyboardKey>{
      '0': LogicalKeyboardKey.digit0,
      '1': LogicalKeyboardKey.digit1,
      '2': LogicalKeyboardKey.digit2,
      '3': LogicalKeyboardKey.digit3,
      '4': LogicalKeyboardKey.digit4,
      '5': LogicalKeyboardKey.digit5,
      '8': LogicalKeyboardKey.digit8,
    };
    for (final String d in pin.split('')) {
      await tester.sendKeyEvent(keys[d]!);
      await tester.pump();
    }
  }

  Future<void> unlock(WidgetTester tester) async {
    await typePin(tester, '2580');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
  }

  Future<void> openMenuItem(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(const ValueKey<String>('user_menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey<String>(key)));
    await tester.pumpAndSettle();
  }

  Future<void> switchWithKeys(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  testWidgets('switching user with nothing typed asks nothing and locks at once', (
    WidgetTester tester,
  ) async {
    await open(tester, <SignedInMemberEntity>[
      _person('mona', 'Mona Ali'),
      _person('hala', 'Hala Samir'),
    ]);
    await tester.tap(find.byKey(const ValueKey<String>('person_mona')));
    await tester.pumpAndSettle();
    await unlock(tester);
    expect(find.byKey(const ValueKey<String>('user_name')), findsOneWidget);
    await openMenuItem(tester, 'menu_switch_user');
    expect(find.text('Discard what you typed?'), findsNothing);
    expect(find.text('Who is working?'), findsOneWidget);
    expect(find.text('Patients').hitTestable(), findsNothing);
  });

  testWidgets(
    'with typed text the first person is asked once; yes closes the form and nothing is saved',
    (WidgetTester tester) async {
      await open(tester, <SignedInMemberEntity>[
        _person('mona', 'Mona Ali'),
        _person('hala', 'Hala Samir'),
      ]);
      await tester.tap(find.byKey(const ValueKey<String>('person_mona')));
      await tester.pumpAndSettle();
      await unlock(tester);

      await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
      await tester.pumpAndSettle();
      tester.testTextInput.enterText('Typed By Mona');
      await tester.pump();

      await switchWithKeys(tester);
      expect(find.text('Discard what you typed?'), findsOneWidget, reason: 'asked once');
      await tester.tap(find.text('Yes, discard'));
      await tester.pumpAndSettle();
      expect(find.text('Who is working?'), findsOneWidget);
      expect(find.text('Typed By Mona'), findsNothing, reason: 'the form is closed');

      // Hala unlocks: Patients, no sheet, no text of Mona's, and nothing was saved by anyone.
      await tester.tap(find.byKey(const ValueKey<String>('person_hala')));
      await tester.pumpAndSettle();
      await unlock(tester);
      expect(find.text('Hala Samir'), findsOneWidget);
      expect(find.text('Patient name'), findsNothing);
      expect(find.text('Typed By Mona'), findsNothing);
      expect(patients.patients, isEmpty);
    },
  );

  testWidgets('keeping the form on the question leaves the person working', (
    WidgetTester tester,
  ) async {
    await open(tester, <SignedInMemberEntity>[
      _person('mona', 'Mona Ali'),
      _person('hala', 'Hala Samir'),
    ]);
    await tester.tap(find.byKey(const ValueKey<String>('person_mona')));
    await tester.pumpAndSettle();
    await unlock(tester);
    await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('Typed By Mona');
    await tester.pump();

    await switchWithKeys(tester);
    await tester.tap(find.text('Keep typing'));
    await tester.pumpAndSettle();
    expect(find.text('Typed By Mona'), findsOneWidget);
    expect(find.text('Who is working?'), findsNothing);
  });

  testWidgets('Ctrl+Shift+L switches user from the keyboard', (WidgetTester tester) async {
    await open(tester, <SignedInMemberEntity>[
      _person('mona', 'Mona Ali'),
      _person('hala', 'Hala Samir'),
    ]);
    await tester.tap(find.byKey(const ValueKey<String>('person_mona')));
    await tester.pumpAndSettle();
    await unlock(tester);
    await switchWithKeys(tester);
    expect(find.text('Who is working?'), findsOneWidget);
  });

  testWidgets('signing out is refused with the number of waiting changes, then works', (
    WidgetTester tester,
  ) async {
    await open(tester, <SignedInMemberEntity>[_person('mona', 'Mona Ali')]);
    await unlock(tester);
    repo.signOutResult = const Left<Failure, Unit>(WaitingChangesFailure(count: 3));
    await openMenuItem(tester, 'menu_this_pc');
    await tester.tap(find.byKey(const ValueKey<String>('sign_out_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(
      find.text('3 changes are still waiting to be sent. Sign out once this PC has been online.'),
      findsOneWidget,
    );

    repo.signOutResult = const Right<Failure, Unit>(unit);
    await tester.tap(find.byKey(const ValueKey<String>('sign_out_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(repo.calls.where((String c) => c.startsWith('signOut:')), hasLength(2));
  });
}
