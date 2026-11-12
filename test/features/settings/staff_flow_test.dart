import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/clinic_entity.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';
import 'package:synapse/features/settings/domain/repo/clinic_settings_repo.dart';
import 'package:synapse/features/settings/domain/repo/staff_repo.dart';
import 'package:synapse/features/settings/domain/usecases/settings_usecases.dart';
import 'package:synapse/features/settings/presentation/clinic_settings_screen.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_cubits.dart';
import 'package:synapse/features/settings/presentation/manager/staff_cubits.dart';
import 'package:synapse/features/settings/presentation/settings_screen.dart';
import 'package:synapse/features/settings/presentation/staff_screen.dart';

import '../../helpers/pump_app.dart';

const MemberEntity _sara = MemberEntity(
  id: 'sara',
  displayName: 'Sara Owner',
  signInName: 'sara',
  roleKey: RoleKey.owner,
  isActive: true,
  hasPin: true,
  mustChangePassword: false,
);
const MemberEntity _mona = MemberEntity(
  id: 'mona',
  displayName: 'Mona Ali',
  signInName: 'mona.ali',
  roleKey: RoleKey.receptionist,
  isActive: true,
  hasPin: true,
  mustChangePassword: false,
);

class _FakeStaffRepo implements StaffRepo {
  List<MemberEntity> members = <MemberEntity>[_sara, _mona];
  Failure? fail;
  final List<String> calls = <String>[];

  Either<Failure, Unit> _result() =>
      fail == null ? const Right<Failure, Unit>(unit) : Left<Failure, Unit>(fail!);

  @override
  Stream<Either<Failure, List<MemberEntity>>> watchStaff() =>
      Stream<Either<Failure, List<MemberEntity>>>.value(
        Right<Failure, List<MemberEntity>>(members),
      );

  @override
  Future<Either<Failure, Unit>> createMember({required CreateStaffParams params}) async {
    calls.add('create:${params.signInName}:${params.roleKey.value}');
    return _result();
  }

  @override
  Future<Either<Failure, Unit>> resetPassword({required ResetPasswordParams params}) async {
    calls.add('reset:${params.memberId}');
    return _result();
  }

  @override
  Future<Either<Failure, Unit>> setActive({required SetActiveParams params}) async {
    if (!params.isActive && (params.reason ?? '').trim().isEmpty) {
      return const Left<Failure, Unit>(
        ValidationFailure(field: 'reason', messageKey: 'common.validation.reason_required'),
      );
    }
    calls.add('active:${params.memberId}:${params.isActive}:${params.reason}');
    return _result();
  }

  @override
  Future<Either<Failure, Unit>> setRole({required SetRoleParams params}) async {
    calls.add('role:${params.memberId}:${params.roleKey.value}');
    return _result();
  }
}

class _FakeClinicRepo implements ClinicSettingsRepo {
  final List<int?> saved = <int?>[];

  @override
  Stream<Either<Failure, ClinicEntity?>> watchClinic() =>
      Stream<Either<Failure, ClinicEntity?>>.value(
        const Right<Failure, ClinicEntity?>(
          ClinicEntity(id: 'o', name: 'Nile Dental', idleLockMinutes: 5),
        ),
      );

  @override
  Future<Either<Failure, Unit>> setIdleLockMinutes({required SetIdleLockParams params}) async {
    saved.add(params.minutes);
    final int? m = params.minutes;
    if (m == null || m < 1 || m > 30) {
      return const Left<Failure, Unit>(
        ValidationFailure(
          field: 'idleMinutes',
          messageKey: 'settings.validation.idle_minutes_range',
        ),
      );
    }
    return const Right<Failure, Unit>(unit);
  }
}

class _FakeSyncRepo implements SyncRepo {
  _FakeSyncRepo(this.state);

  final SyncState state;

  @override
  Stream<Either<Failure, SyncStatusEntity>> watchStatus() =>
      Stream<Either<Failure, SyncStatusEntity>>.value(
        Right<Failure, SyncStatusEntity>(SyncStatusEntity(state: state)),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Staff and clinic settings screens (T090).
void main() {
  late _FakeStaffRepo staff;
  late _FakeClinicRepo clinic;

  setUp(() {
    staff = _FakeStaffRepo();
    clinic = _FakeClinicRepo();
  });

  StaffActionCubit action() => StaffActionCubit(
    createUsecase: CreateStaffMemberUsecase(repo: staff),
    resetUsecase: ResetStaffPasswordUsecase(repo: staff),
    setActiveUsecase: SetStaffActiveUsecase(repo: staff),
    setRoleUsecase: SetStaffRoleUsecase(repo: staff),
  );

  Future<void> pumpStaff(
    WidgetTester tester, {
    SyncState sync = SyncState.upToDate,
    Locale locale = const Locale('en'),
  }) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Material(
            child: BlocProvider<StaffListCubit>(
              create: (_) =>
                  StaffListCubit(watchStaffUsecase: WatchStaffUsecase(repo: staff))..watch(),
              child: StaffScreen(createAction: action),
            ),
          ),
        ),
      ],
    );
    await pumpApp(
      tester,
      router: router,
      locale: locale,
      providers: <BlocProvider<dynamic>>[
        BlocProvider<SyncStatusCubit>(
          create: (_) => SyncStatusCubit(
            watchSyncStatusUsecase: WatchSyncStatusUsecase(repo: _FakeSyncRepo(sync)),
          )..watch(),
        ),
      ],
    );
  }

  Future<void> type(WidgetTester tester, String key, String text) async {
    await tester.enterText(find.byKey(ValueKey<String>(key)), text);
    await tester.pump();
  }

  testWidgets('the list shows each member with role and state', (WidgetTester tester) async {
    staff.members = <MemberEntity>[
      _sara,
      _mona,
      const MemberEntity(
        id: 'old',
        displayName: 'Old Staff',
        signInName: 'old.staff',
        roleKey: RoleKey.receptionist,
        isActive: false,
        hasPin: false,
        mustChangePassword: false,
      ),
    ];
    await pumpStaff(tester);
    expect(find.text('Sara Owner'), findsOneWidget);
    expect(find.textContaining('Receptionist · mona.ali'), findsOneWidget);
    expect(find.text('Turned off'), findsOneWidget);
  });

  testWidgets('add a member sends the typed values', (WidgetTester tester) async {
    await pumpStaff(tester);
    await tester.tap(find.byKey(const ValueKey<String>('staff_add')));
    await tester.pumpAndSettle();
    await type(tester, 'staff_name', 'Hala Samir');
    await type(tester, 'staff_sign_in', 'hala.samir');
    await type(tester, 'temporary_password', 'a-good-password');
    await tester.tap(find.byKey(const ValueKey<String>('staff_add_save')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(staff.calls, <String>['create:hala.samir:receptionist']);
    expect(find.text('Member added.'), findsOneWidget);
  });

  testWidgets('a taken sign-in name is said beside the field and the sheet stays', (
    WidgetTester tester,
  ) async {
    staff.fail = const SignInNameTakenFailure();
    await pumpStaff(tester);
    await tester.tap(find.byKey(const ValueKey<String>('staff_add')));
    await tester.pumpAndSettle();
    await type(tester, 'staff_name', 'Hala Samir');
    await type(tester, 'staff_sign_in', 'mona.ali');
    await type(tester, 'temporary_password', 'a-good-password');
    await tester.tap(find.byKey(const ValueKey<String>('staff_add_save')));
    await tester.pumpAndSettle();
    expect(find.text('This sign-in name is already used. Choose another.'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('staff_add_save')), findsOneWidget);
  });

  testWidgets('reset a password', (WidgetTester tester) async {
    await pumpStaff(tester);
    await tester.tap(find.byKey(const ValueKey<String>('member_mona')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('member_reset')));
    await tester.pumpAndSettle();
    await type(tester, 'temporary_password', 'a-temp-password');
    await tester.tap(find.byKey(const ValueKey<String>('reset_save')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(staff.calls, <String>['reset:mona']);
    expect(find.text('Password reset.'), findsOneWidget);
  });

  testWidgets('turning an account off needs a reason', (WidgetTester tester) async {
    await pumpStaff(tester);
    await tester.tap(find.byKey(const ValueKey<String>('member_mona')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('member_disable')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('disable_save')));
    await tester.pumpAndSettle();
    expect(find.text('Write the reason (up to 200 characters).'), findsOneWidget);
    expect(staff.calls, isEmpty);
    await type(tester, 'disable_reason', 'Left the clinic');
    await tester.tap(find.byKey(const ValueKey<String>('disable_save')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(staff.calls, <String>['active:mona:false:Left the clinic']);
    expect(find.text('Account turned off.'), findsOneWidget);
  });

  testWidgets('the last owner cannot be turned off: the notice says why', (
    WidgetTester tester,
  ) async {
    staff.fail = const LastOwnerFailure();
    await pumpStaff(tester);
    await tester.tap(find.byKey(const ValueKey<String>('member_sara')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('member_disable')));
    await tester.pumpAndSettle();
    await type(tester, 'disable_reason', 'Leaving');
    await tester.tap(find.byKey(const ValueKey<String>('disable_save')));
    await tester.pumpAndSettle();
    expect(find.text('The clinic must keep at least one active owner.'), findsOneWidget);
  });

  testWidgets('the role can be changed', (WidgetTester tester) async {
    await pumpStaff(tester);
    await tester.tap(find.byKey(const ValueKey<String>('member_mona')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('role_picker')),
        matching: find.text('Owner'),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('member_role_save')));
    await tester.pumpAndSettle();
    expect(staff.calls, <String>['role:mona:owner']);
  });

  testWidgets('offline: the list stays, actions are disabled, one hint says why', (
    WidgetTester tester,
  ) async {
    await pumpStaff(tester, sync: SyncState.offline);
    expect(find.text('Mona Ali'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('staff_offline_hint')), findsOneWidget);
    expect(
      find.text('Changing staff needs the internet. You can still see the list.'),
      findsOneWidget,
    );
    final AppButtonFinder add = AppButtonFinder(tester);
    expect(add.isDisabled('staff_add'), isTrue);
  });

  testWidgets('in Arabic the screen reads in Arabic', (WidgetTester tester) async {
    await pumpStaff(tester, locale: const Locale('ar'));
    expect(find.text('الفريق'), findsOneWidget);
    expect(find.text('إضافة عضو'), findsOneWidget);
  });

  Future<void> pumpSettings(WidgetTester tester, {required bool both}) {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Material(
            child: SettingsScreen(canManageStaff: both, canEditClinic: both),
          ),
        ),
      ],
    );
    return pumpApp(tester, router: router);
  }

  testWidgets('Settings hides Staff and Clinic from those without the permission', (
    WidgetTester tester,
  ) async {
    await pumpSettings(tester, both: false);
    expect(find.byKey(const ValueKey<String>('settings_staff')), findsNothing);
    expect(find.byKey(const ValueKey<String>('settings_clinic')), findsNothing);
    expect(find.byKey(const ValueKey<String>('settings_this_pc')), findsOneWidget);
  });

  testWidgets('Settings shows Staff and Clinic to those with the permission', (
    WidgetTester tester,
  ) async {
    await pumpSettings(tester, both: true);
    expect(find.byKey(const ValueKey<String>('settings_staff')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('settings_clinic')), findsOneWidget);
  });

  group('clinic settings', () {
    Future<void> pumpClinic(WidgetTester tester, {SyncState sync = SyncState.upToDate}) async {
      final GoRouter router = GoRouter(
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (_, _) => Material(
              child: MultiBlocProvider(
                providers: <BlocProvider<dynamic>>[
                  BlocProvider<ClinicCubit>(
                    create: (_) =>
                        ClinicCubit(watchClinicUsecase: WatchClinicUsecase(repo: clinic))..watch(),
                  ),
                  BlocProvider<IdleSaveCubit>(
                    create: (_) => IdleSaveCubit(
                      setIdleLockMinutesUsecase: SetIdleLockMinutesUsecase(repo: clinic),
                    ),
                  ),
                ],
                child: const ClinicSettingsScreen(),
              ),
            ),
          ),
        ],
      );
      await pumpApp(
        tester,
        router: router,
        providers: <BlocProvider<dynamic>>[
          BlocProvider<SyncStatusCubit>(
            create: (_) => SyncStatusCubit(
              watchSyncStatusUsecase: WatchSyncStatusUsecase(repo: _FakeSyncRepo(sync)),
            )..watch(),
          ),
        ],
      );
    }

    testWidgets('shows the saved minutes and saves a new value', (WidgetTester tester) async {
      await pumpClinic(tester);
      expect(find.text('5'), findsOneWidget);
      await type(tester, 'idle_minutes', '12');
      await tester.tap(find.byKey(const ValueKey<String>('idle_save')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(clinic.saved, <int?>[12]);
      expect(find.textContaining('Saved.'), findsOneWidget);
    });

    testWidgets('0 and 31 are refused with the range message', (WidgetTester tester) async {
      await pumpClinic(tester);
      for (final String bad in <String>['0', '31']) {
        await type(tester, 'idle_minutes', bad);
        await tester.tap(find.byKey(const ValueKey<String>('idle_save')));
        await tester.pumpAndSettle();
        expect(find.text('Enter a whole number of minutes from 1 to 30.'), findsOneWidget);
      }
    });

    testWidgets('offline: disabled with a hint', (WidgetTester tester) async {
      await pumpClinic(tester, sync: SyncState.offline);
      expect(find.byKey(const ValueKey<String>('clinic_offline_hint')), findsOneWidget);
      expect(AppButtonFinder(tester).isDisabled('idle_save'), isTrue);
    });
  });
}

/// Reads the enabled state of an `AppButton` by key.
class AppButtonFinder {
  AppButtonFinder(this.tester);

  final WidgetTester tester;

  bool isDisabled(String key) =>
      tester.widget<AppButton>(find.byKey(ValueKey<String>(key))).onPressed == null;
}
