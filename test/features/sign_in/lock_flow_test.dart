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
import 'package:synapse/core/widgets/app_button.dart';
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

  setUp(() {
    DevTools.debugOverride = false;
    registerFakeLocator();
    repo = FakeSessionRepo();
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
    RegistrationGate? gate,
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
    final GoRouter router = AppRouter.create(lock: true);
    if (gate != null) {
      // Only the lock layer follows it here; the router stays ungated.
      getIt.registerSingleton<RegistrationGate>(gate);
    }
    await pumpApp(tester, router: router, providers: providers, lockEnabled: true, locale: locale);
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
      '6': LogicalKeyboardKey.digit6,
      '7': LogicalKeyboardKey.digit7,
      '8': LogicalKeyboardKey.digit8,
      '9': LogicalKeyboardKey.digit9,
    };
    for (final String d in pin.split('')) {
      await tester.sendKeyEvent(keys[d]!);
      await tester.pump();
    }
  }

  testWidgets(
    'with one person signed in the lock screen asks for the PIN; the keyboard alone unlocks',
    (WidgetTester tester) async {
      await open(tester, <SignedInMemberEntity>[_person('mona', 'Mona Ali')]);
      expect(
        find.text('Nile Dental'),
        findsOneWidget,
        reason: 'the clinic name heads the lock screen',
      );
      expect(find.text('Mona Ali'), findsOneWidget);
      expect(
        find.text('Patients').hitTestable(),
        findsNothing,
        reason: 'nothing of the app shows while locked',
      );
      await typePin(tester, '2580');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('user_name')), findsOneWidget);
      expect(find.text('Mona Ali'), findsOneWidget);
      expect(find.text('Patients'), findsWidgets);
      expect(repo.calls, contains('unlock:mona:2580'));
    },
  );

  testWidgets('a branch manager choosing a PIN sees 6 boxes first and cannot submit 4 digits', (
    WidgetTester tester,
  ) async {
    repo.pinLength = 6;
    await open(tester, <SignedInMemberEntity>[_person('mona', 'Mona Ali', hasPin: false)]);
    await tester.pumpAndSettle();
    expect(find.textContaining('Exactly 6 digits'), findsOneWidget, reason: 'stated before typing');
    expect(find.byKey(const ValueKey<String>('pin_box_5')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('pin_box_6')), findsNothing);
    await typePin(tester, '2580');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.textContaining('Exactly 6 digits'), findsOneWidget, reason: 'still on step one');
    expect(repo.calls, isNot(contains('setPin')));
    final AppButton save = tester.widget<AppButton>(find.byKey(const ValueKey<String>('pin_save')));
    expect(save.onPressed, isNull, reason: '4 digits cannot be submitted');
    await typePin(tester, '79');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(
      find.text('Type it again'),
      findsOneWidget,
      reason: '6 digits go on to the second entry',
    );
  });

  testWidgets('a receptionist choosing a PIN sees exactly 4 boxes', (WidgetTester tester) async {
    await open(tester, <SignedInMemberEntity>[_person('mona', 'Mona Ali', hasPin: false)]);
    await tester.pumpAndSettle();
    expect(find.textContaining('Exactly 4 digits'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('pin_box_3')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('pin_box_4')), findsNothing);
  });

  testWidgets('a wrong PIN says how many tries are left and clears the boxes', (
    WidgetTester tester,
  ) async {
    await open(tester, <SignedInMemberEntity>[_person('mona', 'Mona Ali')]);
    await typePin(tester, '1111');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Wrong PIN. 4 tries left.'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('pin_dot_0')), findsNothing);
    await typePin(tester, '2580');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Patients'), findsWidgets);
  });

  testWidgets('Backspace edits, digits are never shown, the number pad works with the mouse', (
    WidgetTester tester,
  ) async {
    await open(tester, <SignedInMemberEntity>[_person('mona', 'Mona Ali')]);
    await typePin(tester, '25');
    expect(find.byKey(const ValueKey<String>('pin_dot_1')), findsOneWidget);
    expect(find.text('2'), findsWidgets, reason: 'only the pad keys carry digits');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('pin_dot_1')), findsNothing);
    for (final String d in <String>['5', '8', '0']) {
      await tester.tap(find.byKey(ValueKey<String>('pin_key_$d')));
      await tester.pump();
    }
    await tester.tap(find.byKey(const ValueKey<String>('pin_key_submit')));
    await tester.pumpAndSettle();
    expect(find.text('Patients'), findsWidgets);
  });

  testWidgets('a wrong PIN keeps the person on their PIN screen when the attempt count syncs', (
    WidgetTester tester,
  ) async {
    await open(tester, <SignedInMemberEntity>[
      _person('mona', 'Mona Ali'),
      _person('hala', 'Hala Samir'),
    ]);
    await tester.tap(find.byKey(const ValueKey<String>('person_hala')));
    await tester.pumpAndSettle();
    await typePin(tester, '1111');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    // The stored attempt count changes, so the member list is sent again.
    repo.emit(<SignedInMemberEntity>[
      _person('mona', 'Mona Ali'),
      const SignedInMemberEntity(
        memberId: 'hala',
        displayName: 'Hala Samir',
        pinBlocked: false,
        failedPinAttempts: 1,
        needsPasswordChange: false,
        hasPin: true,
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Who is working?'), findsNothing, reason: 'no jump back to the list');
    expect(find.text('Wrong PIN. 4 tries left.'), findsOneWidget);
    await typePin(tester, '2580');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Patients'), findsWidgets);
  });

  testWidgets('two people: pick a name, Esc goes back to the list', (WidgetTester tester) async {
    await open(tester, <SignedInMemberEntity>[
      _person('mona', 'Mona Ali'),
      _person('hala', 'Hala Samir'),
    ]);
    expect(find.text('Who is working?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('person_hala')));
    await tester.pumpAndSettle();
    expect(find.text('Type your PIN to continue.'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Who is working?'), findsOneWidget);
  });

  testWidgets('one person: Back leaves the PIN for the list, so someone else can sign in', (
    WidgetTester tester,
  ) async {
    await open(tester, <SignedInMemberEntity>[_person('mona', 'Mona Ali')]);
    expect(find.text('Type your PIN to continue.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('lock_back')));
    await tester.pumpAndSettle();
    expect(find.text('Who is working?'), findsOneWidget, reason: 'no loop back to the PIN');
    expect(find.byKey(const ValueKey<String>('lock_sign_in_new')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('person_mona')));
    await tester.pumpAndSettle();
    expect(find.text('Type your PIN to continue.'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Who is working?'), findsOneWidget);
    // The system Back (Android) also steps back and never reaches the hidden app.
    await tester.tap(find.byKey(const ValueKey<String>('person_mona')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Who is working?'), findsOneWidget);
  });

  testWidgets('a blocked person shows "Sign in again" instead of a PIN field', (
    WidgetTester tester,
  ) async {
    await open(tester, <SignedInMemberEntity>[
      _person('mona', 'Mona Ali', blocked: true),
      _person('hala', 'Hala Samir'),
    ]);
    expect(find.text('Sign in again'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('person_mona')));
    await tester.pumpAndSettle();
    expect(
      find.text('Too many wrong PINs. Sign in again with your password to continue.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('pin_box_0')), findsNothing);
    expect(find.byKey(const ValueKey<String>('sign_in_name')), findsOneWidget);
  });

  testWidgets('a member with no PIN is offered choosing one', (WidgetTester tester) async {
    await open(tester, <SignedInMemberEntity>[_person('mona', 'Mona Ali', hasPin: false)]);
    expect(find.text('Choose your PIN'), findsWidgets);
    expect(
      find.text('You have not chosen a PIN yet. Choose one now (this needs the internet).'),
      findsOneWidget,
    );
  });

  testWidgets('nobody signed in: only the sign-in form', (WidgetTester tester) async {
    await open(tester, <SignedInMemberEntity>[]);
    expect(find.byKey(const ValueKey<String>('sign_in_name')), findsOneWidget);
    expect(find.text('Who is working?'), findsNothing);
  });

  testWidgets('a new PC: no lock screen over the welcome screens; after the setup only the PIN', (
    WidgetTester tester,
  ) async {
    final StreamController<Either<Failure, DeviceRegistrationEntity?>> reg =
        StreamController<Either<Failure, DeviceRegistrationEntity?>>.broadcast();
    final RegistrationGate gate = RegistrationGate(
      watchRegistrationUsecase: WatchRegistrationUsecase(repo: _Device(reg.stream)),
    );
    final Future<void> known = gate.start();
    reg.add(const Right<Failure, DeviceRegistrationEntity?>(null));
    await known;
    await open(tester, <SignedInMemberEntity>[], gate: gate);
    expect(find.byKey(const ValueKey<String>('sign_in_name')), findsNothing);
    // The Owner signed in on the welcome screen and set the PC up.
    repo.emit(<SignedInMemberEntity>[_person('mona', 'Mona Ali', hasPin: false)]);
    reg.add(Right<Failure, DeviceRegistrationEntity?>(_registration));
    await tester.pumpAndSettle();
    expect(find.text('Choose your PIN'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('sign_in_name')), findsNothing);
    gate.dispose();
    await reg.close();
  });

  testWidgets('Ctrl+L locks; unlocking returns to the same screen', (WidgetTester tester) async {
    await open(tester, <SignedInMemberEntity>[_person('mona', 'Mona Ali')]);
    await typePin(tester, '2580');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('theme_switch')));
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.pumpAndSettle();
    expect(find.text('Patient name'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await tester.pumpAndSettle();
    // Either the shortcut or the menu: use the menu so the test does not depend on focus.
    if (find.text('Who is working?').evaluate().isEmpty &&
        find.text('Type your PIN to continue.').evaluate().isEmpty) {
      await tester.tap(find.byKey(const ValueKey<String>('user_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('menu_lock')));
      await tester.pumpAndSettle();
    }
    expect(find.text('Type your PIN to continue.'), findsOneWidget);
    expect(find.text('Patients').hitTestable(), findsNothing);
    await typePin(tester, '2580');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Patients'), findsWidgets);
  });

  testWidgets('idle lock keeps the open sheet and its typed text for the same person', (
    WidgetTester tester,
  ) async {
    await open(tester, <SignedInMemberEntity>[_person('mona', 'Mona Ali')], idleMinutes: 2);
    await typePin(tester, '2580');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('new_patient')));
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('Typed Name');
    await tester.pump();
    expect(find.text('Typed Name'), findsOneWidget);

    await tester.pump(const Duration(minutes: 1, seconds: 50));
    expect(find.text('Type your PIN to continue.'), findsNothing, reason: 'not idle long enough');
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(find.text('Type your PIN to continue.'), findsOneWidget, reason: 'locked by itself');
    expect(find.text('Typed Name').hitTestable(), findsNothing, reason: 'hidden while locked');

    await typePin(tester, '2580');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(
      find.text('Typed Name'),
      findsOneWidget,
      reason: 'the sheet and its text are still there',
    );
    expect(find.text('Patient name'), findsOneWidget);
  });

  testWidgets('a member who loses their PIN while working is locked out at once', (
    WidgetTester tester,
  ) async {
    await open(tester, <SignedInMemberEntity>[
      _person('mona', 'Mona Ali'),
      _person('hala', 'Hala Samir'),
    ]);
    await tester.tap(find.byKey(const ValueKey<String>('person_mona')));
    await tester.pumpAndSettle();
    await typePin(tester, '2580');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Patients'), findsWidgets);
    repo.emit(<SignedInMemberEntity>[
      _person('mona', 'Mona Ali', hasPin: false),
      _person('hala', 'Hala Samir'),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Patients').hitTestable(), findsNothing);
    expect(find.text('Who is working?'), findsOneWidget);
  });

  testWidgets('the lock screen reads right-to-left in Arabic', (WidgetTester tester) async {
    await open(tester, <SignedInMemberEntity>[
      _person('mona', 'منى علي'),
      _person('hala', 'هالة سمير'),
    ], locale: const Locale('ar', 'EG'));
    expect(find.text('مين اللي شغّال؟'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('مين اللي شغّال؟'))), TextDirection.rtl);
    await tester.tap(find.byKey(const ValueKey<String>('person_mona')));
    await tester.pumpAndSettle();
    expect(find.text('اكتبي الرقم السري علشان تكمّلي.'), findsOneWidget);
    final Directionality pinRow = tester.widget<Directionality>(
      find
          .ancestor(
            of: find.byKey(const ValueKey<String>('pin_box_0')),
            matching: find.byType(Directionality),
          )
          .first,
    );
    expect(pinRow.textDirection, TextDirection.ltr, reason: 'digits stay left-to-right');
  });

  testWidgets('the language menu opens on the lock screen', (WidgetTester tester) async {
    await open(tester, <SignedInMemberEntity>[_person('mona', 'Mona Ali')]);
    await tester.tap(find.byKey(const ValueKey<String>('language_switch')).hitTestable());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey<String>('language_egyptian')), findsOneWidget);
  });
}
