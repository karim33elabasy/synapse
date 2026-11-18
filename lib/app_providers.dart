import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/alerts/manager/alerts_cubit.dart';
import 'package:synapse/core/approvals/manager/approval_alerts_bridge.dart';
import 'package:synapse/core/auth/data/session_datasource.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/manager/idle_lock_cubit.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/licence/domain/licence_recheck.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/settings/manager/theme_cubit.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/queue/presentation/manager/call_bar_cubit.dart';
import 'package:synapse/features/sign_in/presentation/manager/lock_cubit.dart';

ApprovalAlertsBridge? _approvalAlerts;

/// App-wide cubits only. Everything else is provided at its route.
class AppProviders extends StatelessWidget {
  const AppProviders({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: <SingleChildWidget>[
        BlocProvider<AlertsCubit>(
          create: (_) {
            final AlertsCubit cubit = AlertsCubit(
              watchAlertsUsecase: getIt(),
              raiseAlertUsecase: getIt(),
              markAlertsReadUsecase: getIt(),
            )..watch();
            // Approval requests reach the bell through the same cubit. A rebuilt provider
            // (hot restart, tests) stops the old bridge first so its timer and stream end.
            unawaited(_approvalAlerts?.dispose());
            _approvalAlerts = ApprovalAlertsBridge(
              repo: getIt(),
              raise: cubit.raise,
              policy: () => getIt<ClinicRulesWatcher>().current.approval,
              dayChangeHour: () => getIt<ClinicRulesWatcher>().current.dayChangeHour,
              timezone: () => getIt<ClinicRulesWatcher>().current.timezone,
            );
            return cubit;
          },
        ),
        BlocProvider<SessionBloc>(
          create: (_) => SessionBloc(
            watchSignedInMembersUsecase: getIt(),
            watchMember: (String id) =>
                LocalSessionDatasource.watchCurrent(getIt<AppDatabase>(), id),
            // The stamp identity follows who is unlocked; a newly unlocked member also makes
            // sure this device never reissues a patient number.
            onMemberChanged: (CurrentMember? member) {
              getIt<SessionIdentity>().setMember(member);
              _approvalAlerts?.setMember(member);
              // An unlock or a member switch works the licence out again.
              getIt<LicenceRecheck>().trigger();
              if (member != null) {
                getIt<NumberingService>().reconcile();
                getIt<NumberingService>().reconcileMoney();
                // The Egyptian Arabic forms follow this member's gender.
                unawaited(_applyGender(member.memberId));
              }
            },
          )..add(const Started()),
        ),
        BlocProvider<LicenceCubit>(create: (_) => getIt<LicenceCubit>()..start()),
        BlocProvider<IdleLockCubit>(
          create: (_) => IdleLockCubit(watchIdleLockMinutesUsecase: getIt())..watch(),
        ),
        BlocProvider<SyncStatusCubit>(
          create: (_) => SyncStatusCubit(watchSyncStatusUsecase: getIt())..watch(),
        ),
        // The call bar is shared by the Desk and the Queue: a call made on one shows on the other.
        BlocProvider<CallBarCubit>(
          create: (_) => CallBarCubit(
            clock: getIt(),
            loadCallInfoUsecase: getIt(),
            watchClinicRulesUsecase: getIt(),
          )..start(),
        ),
        BlocProvider<ThemeCubit>(
          create: (_) =>
              ThemeCubit(watchThemeModeUsecase: getIt(), setThemeModeUsecase: getIt())..watch(),
        ),
      ],
      child: RepositoryProvider<LockCubitFactory>.value(
        value: LockCubitFactory(
          (void Function(CurrentMember member) onUnlocked) => LockCubit(
            unlockUsecase: getIt(),
            signInUsecase: getIt(),
            setPinUsecase: getIt(),
            changeOwnPasswordUsecase: getIt(),
            watchRegistrationUsecase: getIt(),
            onUnlocked: onUnlocked,
            signOutUsecase: getIt(),
          ),
        ),
        child: child,
      ),
    );
  }
}

/// The gender of the member who is working decides the Egyptian Arabic forms. It is read from this PC's synced
/// staff list, or from what was saved at sign-in when the list has not arrived yet, and it is followed live:
/// an owner who sets the gender in Settings changes the wording at once, with no new unlock.
StreamSubscription<List<DbRow>>? _genderSub;

Future<void> _applyGender(String memberId) async {
  await _genderSub?.cancel();
  _genderSub = getIt<AppDatabase>()
      .watch(
        'SELECT COALESCE(m.gender, s.gender) AS gender FROM ${Tables.memberSessions} s '
        'LEFT JOIN ${Tables.members} m ON m.id = s.id WHERE s.id = ?',
        parameters: <Object?>[memberId],
      )
      .listen((List<DbRow> rows) {
        final String? value = rows.isEmpty ? null : rows.first['gender'] as String?;
        unawaited(LanguageSwitcher.applyMemberGender(MemberGender.fromValue(value)));
      }, onError: (Object _) {});
}
