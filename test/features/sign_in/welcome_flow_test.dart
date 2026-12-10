import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/entities/signed_in_member_entity.dart';
import 'package:synapse/core/auth/domain/params/pin_params.dart';
import 'package:synapse/core/auth/domain/params/register_device_params.dart';
import 'package:synapse/core/auth/domain/params/sign_in_params.dart';
import 'package:synapse/core/auth/domain/repo/device_repo.dart';
import 'package:synapse/core/auth/domain/repo/session_repo.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/auth/manager/registration_gate.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/utils/services_locator.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/pump_app.dart';

const MemberEntity _owner = MemberEntity(
  id: 'm-owner',
  displayName: 'Dr Owner',
  signInName: 'owner.a',
  roleKey: RoleKey.owner,
  isActive: true,
  hasPin: false,
  mustChangePassword: false,
);

const MemberEntity _receptionist = MemberEntity(
  id: 'm-recep',
  displayName: 'Mona',
  signInName: 'mona',
  roleKey: RoleKey.receptionist,
  isActive: true,
  hasPin: false,
  mustChangePassword: false,
);

class _FakeSessionRepo implements SessionRepo {
  @override
  Stream<Either<Failure, List<SignedInMemberEntity>>> watchSignedInMembers() =>
      const Stream<Either<Failure, List<SignedInMemberEntity>>>.empty();

  @override
  Future<Either<Failure, Unit>> changeOwnPassword({required ChangePasswordRequest request}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, int>> requiredPinLength({required String memberId}) async =>
      const Right<Failure, int>(4);

  @override
  Future<Either<Failure, Unit>> setPin({required SetPinRequest request}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, CurrentMember>> unlock({required UnlockParams params}) async =>
      const Left<Failure, CurrentMember>(NotAllowedFailure());

  Either<Failure, MemberEntity> result = const Right<Failure, MemberEntity>(_owner);
  final List<String> discarded = <String>[];
  final List<String> signedIn = <String>[];

  @override
  Future<Either<Failure, MemberEntity>> signIn({required SignInParams params}) async {
    signedIn.add(params.signInName);
    return result;
  }

  @override
  Future<Either<Failure, Unit>> signOutOfThisPc({required String memberId}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, Unit>> discardSignIn({required String memberId}) async {
    discarded.add(memberId);
    return const Right<Failure, Unit>(unit);
  }
}

class _FakeDeviceRepo implements DeviceRepo {
  final StreamController<Either<Failure, DeviceRegistrationEntity?>> _changes =
      StreamController<Either<Failure, DeviceRegistrationEntity?>>.broadcast();
  DeviceRegistrationEntity? registration;
  bool practice = false;
  Failure? registerFailure;
  final List<RegisterDeviceRequest> requests = <RegisterDeviceRequest>[];

  @override
  Stream<Either<Failure, DeviceRegistrationEntity?>> watchRegistration() async* {
    yield Right<Failure, DeviceRegistrationEntity?>(registration);
    yield* _changes.stream;
  }

  @override
  Future<Either<Failure, List<BranchEntity>>> fetchBranches({required String memberId}) async {
    return const Right<Failure, List<BranchEntity>>(<BranchEntity>[
      BranchEntity(id: 'b1', name: 'Maadi Branch', code: 'MD'),
      BranchEntity(id: 'b2', name: 'Nasr City Branch', code: 'NC'),
    ]);
  }

  @override
  Future<Either<Failure, bool>> hasPracticeData() async => Right<Failure, bool>(practice);

  @override
  Future<Either<Failure, DeviceRegistrationEntity>> registerDevice({
    required RegisterDeviceRequest request,
  }) async {
    requests.add(request);
    if (registerFailure != null) {
      return Left<Failure, DeviceRegistrationEntity>(registerFailure!);
    }
    registration = DeviceRegistrationEntity(
      orgId: 'org-1',
      branchId: request.params.branchId,
      branchCode: 'MD',
      deviceId: 'dev-1',
      deviceCode: 'A',
      deviceName: request.params.name,
      registeredAt: DateTime.utc(2026, 11, 12),
      orgName: 'Nile Dental',
      branchName: 'Maadi Branch',
    );
    practice = false;
    _changes.add(Right<Failure, DeviceRegistrationEntity?>(registration));
    return Right<Failure, DeviceRegistrationEntity>(registration!);
  }
}

void main() {
  late _FakeSessionRepo session;
  late _FakeDeviceRepo device;
  late RegistrationGate gate;

  setUp(() {
    session = _FakeSessionRepo();
    device = _FakeDeviceRepo();
    registerFakeLocator();
    getIt.registerLazySingleton(() => SignInUsecase(repo: session));
    getIt.registerLazySingleton(() => DiscardSignInUsecase(repo: session));
    getIt.registerLazySingleton(() => FetchBranchesUsecase(repo: device));
    getIt.registerLazySingleton(() => RegisterDeviceUsecase(repo: device));
    getIt.registerLazySingleton(() => HasPracticeDataUsecase(repo: device));
    getIt.registerLazySingleton(() => WatchRegistrationUsecase(repo: device));
    gate = RegistrationGate(watchRegistrationUsecase: WatchRegistrationUsecase(repo: device));
  });

  tearDown(() async {
    gate.dispose();
    await getIt.reset();
  });

  Future<void> open(WidgetTester tester, {Locale locale = const Locale('en')}) async {
    await tester.runAsync(gate.start);
    await pumpApp(
      tester,
      router: AppRouter.create(gate: gate),
      locale: locale,
    );
  }

  Future<void> signIn(WidgetTester tester, {String name = 'owner.a'}) async {
    await tester.enterText(find.byKey(const ValueKey<String>('sign_in_name')), name);
    await tester.enterText(find.byKey(const ValueKey<String>('password')), 'a-long-password');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('sign_in_button')));
    await tester.pumpAndSettle();
  }

  testWidgets('an unregistered PC shows only the sign-in screen', (WidgetTester tester) async {
    await open(tester);
    expect(find.text('Sign in to SYNAPSE'), findsOneWidget);
    expect(find.text('The internet is needed only this first time on this PC.'), findsOneWidget);
    expect(find.text('Patients'), findsNothing, reason: 'no rail, nothing from the patients area');
  });

  testWidgets('the sign-in button says what is missing', (WidgetTester tester) async {
    await open(tester);
    expect(find.text('Enter your sign-in name'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey<String>('sign_in_name')), 'owner.a');
    await tester.pump();
    expect(find.text('Enter your password.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey<String>('password')), 'x');
    await tester.pump();
    expect(find.text('Enter your password.'), findsNothing);
  });

  testWidgets('with no internet the sign-in says so and keeps what was typed', (
    WidgetTester tester,
  ) async {
    session.result = const Left<Failure, MemberEntity>(NeedsInternetFailure());
    await open(tester);
    await signIn(tester);
    expect(find.text('This needs the internet. Connect and try again.'), findsOneWidget);
    expect(find.text('owner.a'), findsOneWidget);
    expect(find.text('Sign in to SYNAPSE'), findsOneWidget);
  });

  testWidgets('a wrong password is explained in plain words', (WidgetTester tester) async {
    session.result = const Left<Failure, MemberEntity>(WrongCredentialsFailure());
    await open(tester);
    await signIn(tester);
    expect(find.text('The sign-in name or password is wrong.'), findsOneWidget);
  });

  testWidgets('a receptionist is told the owner must set up this PC; nothing is registered', (
    WidgetTester tester,
  ) async {
    session.result = const Right<Failure, MemberEntity>(_receptionist);
    await open(tester);
    await signIn(tester, name: 'mona');
    expect(find.text('The clinic owner must set up this PC first.'), findsOneWidget);
    expect(session.discarded, <String>['m-recep']);
    expect(device.requests, isEmpty);
    expect(find.text('Set up this PC'), findsNothing);
  });

  testWidgets('the owner picks a branch, names the PC and lands in the app', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await signIn(tester);

    expect(find.text('Set up this PC'), findsWidgets);
    expect(find.text('Maadi Branch'), findsOneWidget);
    expect(find.text('Nasr City Branch'), findsOneWidget);
    expect(find.text('Choose a branch first'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('branch_b1')));
    await tester.pump();
    expect(find.text('The PC name must be 2 to 40 characters.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey<String>('pc_name')), 'Reception 1');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('register_button')));
    await tester.pumpAndSettle();

    expect(device.requests.single.params.branchId, 'b1');
    expect(device.requests.single.params.name, 'Reception 1');
    expect(find.text('Patients'), findsWidgets, reason: 'the shell opens after registration');
    expect(find.byKey(const ValueKey<String>('clinic_branch')), findsOneWidget);
    expect(find.text('Nile Dental · Maadi Branch'), findsOneWidget);
  });

  testWidgets('practice data needs a confirmation first, and only then is the PC registered', (
    WidgetTester tester,
  ) async {
    device.practice = true;
    await open(tester);
    await signIn(tester);
    await tester.tap(find.byKey(const ValueKey<String>('branch_b2')));
    await tester.enterText(find.byKey(const ValueKey<String>('pc_name')), 'Reception 2');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('register_button')));
    await tester.pumpAndSettle();

    expect(find.text('Practice data will be removed'), findsOneWidget);
    expect(device.requests, isEmpty, reason: 'nothing is sent before the owner confirms');

    await tester.tap(find.byKey(const ValueKey<String>('practice_confirm')));
    await tester.pumpAndSettle();
    expect(device.requests.single.params.branchId, 'b2');
    expect(find.text('Patients'), findsWidgets);
  });

  testWidgets('going back from the practice-data notice keeps the owner signed in', (
    WidgetTester tester,
  ) async {
    device.practice = true;
    await open(tester);
    await signIn(tester);
    await tester.tap(find.byKey(const ValueKey<String>('branch_b1')));
    await tester.enterText(find.byKey(const ValueKey<String>('pc_name')), 'Reception 1');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('register_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(find.text('Maadi Branch'), findsOneWidget);
    expect(device.requests, isEmpty);
  });

  testWidgets('a server refusal is shown on the registration screen', (WidgetTester tester) async {
    device.registerFailure = const NotAllowedFailure();
    await open(tester);
    await signIn(tester);
    await tester.tap(find.byKey(const ValueKey<String>('branch_b1')));
    await tester.enterText(find.byKey(const ValueKey<String>('pc_name')), 'Reception 1');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('register_button')));
    await tester.pumpAndSettle();
    expect(find.text('You are not allowed to do this. Ask the clinic owner.'), findsOneWidget);
    expect(find.text('Patients'), findsNothing);
  });

  testWidgets('the whole flow works in Arabic, mirrored', (WidgetTester tester) async {
    await open(tester, locale: const Locale('ar', 'EG'));
    expect(find.text('سجّلي دخول على سيناپس'), findsOneWidget);
    expect(find.text('اكتبي اسم الدخول'), findsOneWidget);
    await signIn(tester);
    expect(find.text('جهّزي الجهاز ده'), findsWidgets);
    expect(find.text('الفرع'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('الفرع'))), TextDirection.rtl);
  });

  testWidgets('a registered PC never shows the welcome screens', (WidgetTester tester) async {
    await device.registerDevice(
      request: const RegisterDeviceRequest(
        memberId: 'm-owner',
        params: RegisterDeviceParams(branchId: 'b1', name: 'Reception 1'),
      ),
    );
    await open(tester);
    expect(find.text('Sign in to SYNAPSE'), findsNothing);
    expect(find.text('Patients'), findsWidgets);
  });
}
