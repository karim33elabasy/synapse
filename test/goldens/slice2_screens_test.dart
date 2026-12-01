import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/domain/theme_mode_setting.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/domain/params/discard_issue_params.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/features/settings/domain/usecases/settings_usecases.dart';
import 'package:synapse/features/settings/presentation/clinic_settings_screen.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_cubits.dart';
import 'package:synapse/features/settings/presentation/manager/staff_cubits.dart';
import 'package:synapse/features/settings/presentation/staff_screen.dart';
import 'package:synapse/features/sync_issues/presentation/manager/issue_action_cubit.dart';
import 'package:synapse/features/sync_issues/presentation/manager/sync_issues_cubit.dart';
import 'package:synapse/features/sync_issues/presentation/needs_attention_screen.dart';

import '../helpers/fake_settings.dart';
import '../helpers/pump_app.dart';

class _IssuesRepo implements SyncRepo {
  @override
  Future<Either<Failure, Unit>> dismissIssues({required DismissIssuesRequest request}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Stream<Either<Failure, List<SyncIssueEntity>>> watchIssues({bool openOnly = true}) =>
      Stream<Either<Failure, List<SyncIssueEntity>>>.value(
        Right<Failure, List<SyncIssueEntity>>(<SyncIssueEntity>[
          SyncIssueEntity(
            id: 'i1',
            kind: 'contact_new',
            reasonCode: 'member_session_ended',
            madeAt: DateTime.utc(2026, 11, 12, 9),
            attempts: 0,
            patientCode: 'MN-A-1',
            patientName: 'Hala Samir',
            memberName: 'Mona',
          ),
          SyncIssueEntity(
            id: 'i2',
            kind: 'contact_change',
            reasonCode: 'refused_by_server',
            madeAt: DateTime.utc(2026, 11, 12, 10),
            attempts: 1,
            patientCode: 'MN-A-2',
            patientName: 'Omar Adel',
            memberName: 'Sara',
          ),
        ]),
      );

  @override
  Future<Either<Failure, Unit>> retryIssue({required String issueId}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Future<Either<Failure, Unit>> discardIssue({required DiscardIssueRequest request}) async =>
      const Right<Failure, Unit>(unit);

  @override
  Stream<Either<Failure, SyncStatusEntity>> watchStatus() => const Stream.empty();
}

/// Whole-screen pictures of slice 002's new screens (docs/DESIGN_SYSTEM.md section 13).
void main() {
  Future<void> shot(
    WidgetTester tester,
    Widget screen,
    String name,
    ({String name, Locale locale, bool dark}) combo, {
    Size size = const Size(1366, 768),
  }) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Material(
            child: Padding(padding: const EdgeInsets.all(24), child: screen),
          ),
        ),
      ],
    );
    await pumpApp(
      tester,
      router: router,
      locale: combo.locale,
      mode: combo.dark ? ThemeModeSetting.dark : ThemeModeSetting.light,
      size: size,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('images/${name}_${combo.name}.png'),
    );
  }

  for (final ({String name, Locale locale, bool dark}) combo in fourCombos) {
    testWidgets('needs attention ${combo.name}', (WidgetTester tester) async {
      final _IssuesRepo repo = _IssuesRepo();
      final SyncIssuesCubit cubit = SyncIssuesCubit(
        watchSyncIssuesUsecase: WatchSyncIssuesUsecase(repo: repo),
      )..watch();
      addTearDown(cubit.close);
      await shot(
        tester,
        BlocProvider<SyncIssuesCubit>.value(
          value: cubit,
          child: NeedsAttentionScreen(
            canDiscard: true,
            createAction: (List<String> ids) => IssueActionCubit(
              retryUsecase: RetrySyncIssueUsecase(repo: repo),
              discardUsecase: DiscardSyncIssueUsecase(repo: repo),
              issueIds: ids,
              memberId: 'sara',
            ),
          ),
        ),
        'screen_needs_attention',
        combo,
      );
    });

    testWidgets('staff ${combo.name}', (WidgetTester tester) async {
      final FakeStaffRepo repo = FakeStaffRepo();
      final StaffListCubit cubit = StaffListCubit(watchStaffUsecase: WatchStaffUsecase(repo: repo))
        ..watch();
      addTearDown(cubit.close);
      await shot(
        tester,
        BlocProvider<StaffListCubit>.value(
          value: cubit,
          child: StaffScreen(
            createAction: () => StaffActionCubit(
              createUsecase: CreateStaffMemberUsecase(repo: repo),
              resetUsecase: ResetStaffPasswordUsecase(repo: repo),
              setActiveUsecase: SetStaffActiveUsecase(repo: repo),
              setRoleUsecase: SetStaffRoleUsecase(repo: repo),
              setGenderUsecase: SetStaffGenderUsecase(repo: repo),
            ),
          ),
        ),
        'screen_staff',
        combo,
      );
    });

    testWidgets('clinic settings ${combo.name}', (WidgetTester tester) async {
      final FakeClinicRepo repo = FakeClinicRepo();
      final ClinicCubit clinic = ClinicCubit(watchClinicUsecase: WatchClinicUsecase(repo: repo))
        ..watch();
      final IdleSaveCubit save = IdleSaveCubit(
        setIdleLockMinutesUsecase: SetIdleLockMinutesUsecase(repo: repo),
      );
      addTearDown(clinic.close);
      addTearDown(save.close);
      await shot(
        tester,
        MultiBlocProvider(
          providers: <BlocProvider<dynamic>>[
            BlocProvider<ClinicCubit>.value(value: clinic),
            BlocProvider<IdleSaveCubit>.value(value: save),
          ],
          child: const ClinicSettingsScreen(),
        ),
        'screen_clinic_settings',
        combo,
      );
    });
  }

  testWidgets('staff at tablet width ar', (WidgetTester tester) async {
    final FakeStaffRepo repo = FakeStaffRepo();
    final StaffListCubit cubit = StaffListCubit(watchStaffUsecase: WatchStaffUsecase(repo: repo))
      ..watch();
    addTearDown(cubit.close);
    await shot(
      tester,
      BlocProvider<StaffListCubit>.value(
        value: cubit,
        child: StaffScreen(
          createAction: () => StaffActionCubit(
            createUsecase: CreateStaffMemberUsecase(repo: repo),
            resetUsecase: ResetStaffPasswordUsecase(repo: repo),
            setActiveUsecase: SetStaffActiveUsecase(repo: repo),
            setRoleUsecase: SetStaffRoleUsecase(repo: repo),
            setGenderUsecase: SetStaffGenderUsecase(repo: repo),
          ),
        ),
      ),
      'screen_staff_tablet',
      (name: 'ar', locale: const Locale('ar'), dark: false),
      size: const Size(800, 768),
    );
  });
}
