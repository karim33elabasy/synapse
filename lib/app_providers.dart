import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/alerts/manager/alerts_cubit.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/manager/idle_lock_cubit.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/settings/manager/theme_cubit.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/sign_in/presentation/manager/lock_cubit.dart';

/// App-wide cubits only. Everything else is provided at its route.
class AppProviders extends StatelessWidget {
  const AppProviders({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: <SingleChildWidget>[
        BlocProvider<AlertsCubit>(
          create: (_) => AlertsCubit(
            watchAlertsUsecase: getIt(),
            raiseAlertUsecase: getIt(),
            markAlertsReadUsecase: getIt(),
          )..watch(),
        ),
        BlocProvider<SessionBloc>(
          create: (_) => SessionBloc(
            watchSignedInMembersUsecase: getIt(),
            // The stamp identity follows who is unlocked; a newly unlocked member also makes
            // sure this device never reissues a patient number.
            onMemberChanged: (CurrentMember? member) {
              getIt<SessionIdentity>().setMember(member);
              if (member != null) {
                getIt<NumberingService>().reconcile();
                getIt<NumberingService>().reconcileMoney();
                // The Egyptian Arabic forms follow this member's gender.
                unawaited(_applyGender(member.memberId));
              }
            },
          )..add(const Started()),
        ),
        BlocProvider<IdleLockCubit>(
          create: (_) => IdleLockCubit(watchIdleLockMinutesUsecase: getIt())..watch(),
        ),
        BlocProvider<SyncStatusCubit>(
          create: (_) => SyncStatusCubit(watchSyncStatusUsecase: getIt())..watch(),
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
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Reads the unlocked member's gender from this PC's synced copy of `members`, then tells
/// the language which forms to use.
Future<void> _applyGender(String memberId) async {
  final DbRow? row = await getIt<AppDatabase>().getOptional(
    'SELECT gender FROM ${Tables.members} WHERE id = ?',
    <Object?>[memberId],
  );
  await LanguageSwitcher.applyMemberGender(MemberGender.fromValue(row?['gender'] as String?));
}
