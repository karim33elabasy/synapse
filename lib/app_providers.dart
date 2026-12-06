import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/alerts/manager/alerts_cubit.dart';
import 'package:synapse/core/app_gate/presentation/app_gate_cubit.dart';
import 'package:synapse/core/approvals/manager/approval_alerts_bridge.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/session_datasource.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/manager/idle_lock_cubit.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/licence/domain/licence_recheck.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/settings/manager/display_size_cubit.dart';
import 'package:synapse/core/settings/manager/effects_cubit.dart';
import 'package:synapse/core/settings/manager/theme_cubit.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/core/tts/manager/tts_cubit.dart';
import 'package:synapse/core/utils/member_language.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/automation/domain/usecases/rule_usecases.dart';
import 'package:synapse/features/automation/presentation/engine_notes_alerts_bridge.dart';
import 'package:synapse/features/desk/presentation/manager/duty_alerts_bridge.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';
import 'package:synapse/features/growth/presentation/growth_alerts_bridge.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/presentation/inbox_alerts_bridge.dart';
import 'package:synapse/features/queue/presentation/manager/call_bar_cubit.dart';
import 'package:synapse/features/reports/presentation/summary_alert.dart';
import 'package:synapse/features/sign_in/presentation/manager/lock_cubit.dart';
import 'package:synapse/features/sign_in/presentation/manager/team_enter_cubit.dart';

ApprovalAlertsBridge? _approvalAlerts;
DutyAlertsBridge? _dutyAlerts;
SummaryAlertsBridge? _summaryAlerts;
InboxAlertsBridge? _inboxAlerts;
EngineNotesAlertsBridge? _engineNotes;
GrowthAlertsBridge? _growthAlerts;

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
            // Due tasks and calls ring the bell on any screen, not only on the Desk.
            unawaited(_dutyAlerts?.dispose());
            _dutyAlerts = DutyAlertsBridge(
              watchDuties: getIt(),
              raise: cubit.raise,
              clock: getIt(),
              branchId: () => getIt<CurrentIdentity>().branchId,
              messages: getIt.isRegistered<WatchConversationsUsecase>(),
            );
            // The owner's "day closed" notice (specs/015 T055).
            unawaited(_summaryAlerts?.dispose());
            _summaryAlerts = SummaryAlertsBridge(
              watchDaysClosed: getIt(),
              watchSummary: getIt(),
              seenNotices: getIt(),
              markSeen: getIt(),
              raise: cubit.raise,
              clock: getIt(),
              currency: () => getIt<ClinicRulesWatcher>().current.currency,
              routeOf: (String day, String branchId) =>
                  AppRoutes.reportOf('daily_summary', day: day, branchId: branchId),
            );
            // New WhatsApp messages (specs/016 T026).
            unawaited(_inboxAlerts?.dispose());
            _inboxAlerts = InboxAlertsBridge(
              watchUnnoticed: getIt(),
              markNoticed: getIt(),
              watchNotices: getIt(),
              raise: cubit.raise,
              clock: getIt(),
            );
            // The notes of rules and flow steps for this member or their role (specs/017 T036).
            unawaited(_engineNotes?.dispose());
            _engineNotes = getIt.isRegistered<WatchEngineNotesUsecase>()
                ? EngineNotesAlertsBridge(
                    watchNotes: getIt(),
                    raise: cubit.raise,
                    clock: getIt(),
                    lang: () => Intl.getCurrentLocale().split(RegExp('[-_]')).first,
                  )
                : null;
            // The Growth alerts of the member's audiences (specs/019 T034).
            unawaited(_growthAlerts?.dispose());
            _growthAlerts = getIt.isRegistered<WatchGrowthAlertsUsecase>()
                ? GrowthAlertsBridge(
                    watchAlerts: getIt(),
                    raise: cubit.raise,
                    clock: getIt(),
                    currency: () => getIt<ClinicRulesWatcher>().current.currency,
                  )
                : null;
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
              _dutyAlerts?.setMember(member);
              unawaited(_summaryAlerts?.setMember(member));
              unawaited(_inboxAlerts?.setMember(member));
              unawaited(_engineNotes?.setMember(member));
              unawaited(_growthAlerts?.setMember(member));
              // An unlock or a member switch works the licence out again.
              getIt<LicenceRecheck>().trigger();
              if (member != null) {
                getIt<NumberingService>().reconcile();
                getIt<NumberingService>().reconcileMoney();
                // This member's own language, and the Egyptian Arabic forms by their gender.
                if (getIt.isRegistered<MemberLanguage>()) {
                  unawaited(getIt<MemberLanguage>().follow(member.memberId));
                }
              }
            },
          )..add(const Started()),
        ),
        BlocProvider<LicenceCubit>(create: (_) => getIt<LicenceCubit>()..start()),
        // The version gate and the offline lease (only in a build that syncs).
        if (getIt.isRegistered<AppGateCubit>())
          BlocProvider<AppGateCubit>.value(value: getIt<AppGateCubit>()..start()),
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
            announceCallUsecase: getIt(),
          )..start(),
        ),
        // The PC's announcer: loads the offline voices once, then every call is said aloud.
        BlocProvider<TtsCubit>(
          lazy: false,
          create: (_) => TtsCubit(
            watchSettingsUsecase: getIt(),
            saveSettingsUsecase: getIt(),
            watchStatusUsecase: getIt(),
            startUsecase: getIt(),
            downloadUsecase: getIt(),
            installFromFileUsecase: getIt(),
            speakUsecase: getIt(),
            previewUsecase: getIt(),
            stopUsecase: getIt(),
            watchCorrectionsUsecase: getIt(),
            saveCorrectionUsecase: getIt(),
            removeCorrectionUsecase: getIt(),
            cancelDownloadUsecase: getIt(),
            autoDownloadUsecase: getIt(),
          )..watch(load: true),
        ),
        BlocProvider<ThemeCubit>(
          create: (_) =>
              ThemeCubit(watchThemeModeUsecase: getIt(), setThemeModeUsecase: getIt())..watch(),
        ),
        // How big the whole interface is drawn on this PC (Settings › This PC).
        BlocProvider<DisplaySizeCubit>(
          create: (_) =>
              DisplaySizeCubit(watchDisplaySizeUsecase: getIt(), setDisplaySizeUsecase: getIt())
                ..watch(),
        ),
        // Visual effects and reduce motion of this PC (specs/020).
        BlocProvider<EffectsCubit>(
          create: (_) => EffectsCubit(
            watchEffectsSettingUsecase: getIt(),
            setEffectsSettingUsecase: getIt(),
            watchReduceMotionUsecase: getIt(),
            setReduceMotionUsecase: getIt(),
            watchAutoEffectsUsecase: getIt(),
            saveAutoEffectsUsecase: getIt(),
          )..watch(),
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
          createTeamEnter: () => TeamEnterCubit(listClinicsUsecase: getIt(), enterUsecase: getIt()),
        ),
        child: child,
      ),
    );
  }
}
