import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/config/app_config.dart';
import 'package:synapse/core/config/presentation/feature_gate.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/automation/domain/rules/preset_rules.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/next_steps_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/preset_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/rule_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/template_usecases.dart';
import 'package:synapse/features/automation/presentation/automation_screen.dart';
import 'package:synapse/features/automation/presentation/flows/flow_editor_screen.dart';
import 'package:synapse/features/automation/presentation/flows/flow_numbers_screen.dart';
import 'package:synapse/features/automation/presentation/flows/flows_list.dart';
import 'package:synapse/features/automation/presentation/flows/manager/flow_editor_cubit.dart';
import 'package:synapse/features/automation/presentation/flows/manager/flow_numbers_cubit.dart';
import 'package:synapse/features/automation/presentation/flows/manager/flows_cubit.dart';
import 'package:synapse/features/automation/presentation/messages/manager/messages_cubit.dart';
import 'package:synapse/features/automation/presentation/messages/messages_screen.dart';
import 'package:synapse/features/automation/presentation/next_steps/manager/next_steps_cubit.dart';
import 'package:synapse/features/automation/presentation/next_steps/next_steps_screen.dart';
import 'package:synapse/features/automation/presentation/presets/manager/presets_cubit.dart';
import 'package:synapse/features/automation/presentation/presets/presets_screen.dart';
import 'package:synapse/features/automation/presentation/rules/manager/rules_cubit.dart';
import 'package:synapse/features/automation/presentation/rules/rules_screen.dart';
import 'package:synapse/features/settings/domain/usecases/messaging_rules_usecases.dart';
import 'package:synapse/features/settings/presentation/manager/messaging_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/messaging_rules_screen.dart';
import 'package:synapse/features/shell/presentation/no_access_screen.dart';
import 'package:synapse/features/shell/presentation/not_found_screen.dart';

/// Automation (specs/017), behind the `engine` switch and `automation.view`: the tabs Flows, Rules, Messages,
/// Presets (Synapse team only) and Next steps (each in the URL), a flow's editor and its screen of numbers, and Settings › Messaging rules (T031).
/// Part of the composition root: it reads `getIt`.
List<RouteBase> automationRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required bool Function(BuildContext context, Permission p) can,
  required CurrentMember? Function(BuildContext context) member,
}) {
  /// The Synapse team's Presets tab (US7): the hidden team member, and everyone where nothing is locked (tests).
  bool team(BuildContext c) =>
      getIt.isRegistered<ListFlowPresetsUsecase>() && (!lock || PresetRules.canUse(member(c)));

  /// The route's page, or "not found" for a member without automation.view (or before the engine is set up).
  Page<void> gated(BuildContext _, GoRouterState s, Widget Function(BuildContext ctx) build) =>
      reactivePage(page, s, (BuildContext c, Widget Function(GoRouterState, Widget) page) {
        if (lock && !can(c, Permission.automationView)) {
          return page(s, denied(c));
        }
        if (!getIt.isRegistered<WatchTemplatesUsecase>() ||
            !getIt.isRegistered<WatchFlowsUsecase>()) {
          return page(s, const NotFoundScreen());
        }
        final ValueListenable<AppConfig> config = getIt.isRegistered<AppConfigWatcher>()
            ? getIt<AppConfigWatcher>()
            : ValueNotifier<AppConfig>(const AppConfig());
        return page(
          s,
          FeatureGate(
            config: config,
            feature: AppConfig.engine,
            child: Builder(builder: build),
          ),
        );
      });

  return <RouteBase>[
    GoRoute(path: AppRoutes.automation, redirect: (_, _) => AppRoutes.automationFlows),
    GoRoute(
      path: AppRoutes.automationFlows,
      pageBuilder: (BuildContext c, GoRouterState s) => gated(
        c,
        s,
        (BuildContext ctx) => AutomationScreen(
          presets: team(ctx),
          tab: AutomationTab.flows,
          child: BlocProvider<FlowsCubit>(
            create: (BuildContext x) => FlowsCubit(
              member: lock ? member(x) : null,
              watchFlowsUsecase: getIt(),
              saveFlowSettingsUsecase: getIt(),
              setFlowStateUsecase: getIt(),
              duplicateFlowUsecase: getIt(),
              saveFlowAsPresetUsecase: getIt.isRegistered<SaveFlowAsPresetUsecase>()
                  ? getIt()
                  : null,
            )..start(),
            child: const FlowsList(),
          ),
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.automationRules,
      pageBuilder: (BuildContext c, GoRouterState s) {
        if (!getIt.isRegistered<RulesUsecases>()) {
          return page(s, const NotFoundScreen());
        }
        return gated(
          c,
          s,
          (BuildContext ctx) => AutomationScreen(
            presets: team(ctx),
            tab: AutomationTab.rules,
            child: BlocProvider<RulesCubit>(
              create: (BuildContext x) =>
                  RulesCubit(member: lock ? member(x) : null, uc: getIt<RulesUsecases>())..start(),
              child: RulesScreen(
                eventKey: s.uri.queryParameters['event'],
                itemId: s.uri.queryParameters['item'],
              ),
            ),
          ),
        );
      },
    ),
    GoRoute(
      path: AppRoutes.automationMessages,
      pageBuilder: (BuildContext c, GoRouterState s) => gated(
        c,
        s,
        (BuildContext ctx) => AutomationScreen(
          presets: team(ctx),
          tab: AutomationTab.messages,
          child: BlocProvider<MessagesCubit>(
            create: (BuildContext x) => MessagesCubit(
              member: lock ? member(x) : null,
              watchTemplatesUsecase: getIt(),
              watchTemplatesContextUsecase: getIt(),
              saveTemplateUsecase: getIt(),
              submitTemplateUsecase: getIt(),
              refreshTemplatesUsecase: getIt(),
              deleteTemplateUsecase: getIt(),
            )..start(),
            child: const MessagesScreen(),
          ),
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.automationPresets,
      pageBuilder: (BuildContext c, GoRouterState s) {
        if (!team(c)) {
          return page(s, const NotFoundScreen());
        }
        return gated(
          c,
          s,
          (BuildContext ctx) => AutomationScreen(
            presets: true,
            tab: AutomationTab.presets,
            child: BlocProvider<PresetsCubit>(
              create: (BuildContext x) =>
                  PresetsCubit(listUsecase: getIt(), previewUsecase: getIt(), applyUsecase: getIt())
                    ..load(),
              child: const PresetsScreen(),
            ),
          ),
        );
      },
    ),
    GoRoute(
      path: AppRoutes.automationNextSteps,
      pageBuilder: (BuildContext c, GoRouterState s) {
        if (!getIt.isRegistered<WatchNextStepsUsecase>()) {
          return page(s, const NotFoundScreen());
        }
        return gated(
          c,
          s,
          (BuildContext ctx) => AutomationScreen(
            presets: team(ctx),
            tab: AutomationTab.nextSteps,
            child: BlocProvider<NextStepsCubit>(
              create: (BuildContext x) => NextStepsCubit(
                canManage: !lock || can(x, Permission.automationManage),
                watchNextStepsUsecase: getIt(),
              )..start(),
              child: const NextStepsScreen(),
            ),
          ),
        );
      },
    ),
    GoRoute(
      path: AppRoutes.automationFlowNumbersPattern,
      pageBuilder: (BuildContext c, GoRouterState s) {
        final String id = s.pathParameters['flowId'] ?? '';
        return gated(
          c,
          s,
          (BuildContext ctx) => BlocProvider<FlowNumbersCubit>(
            key: ValueKey<String>('numbers_$id'),
            create: (BuildContext x) => FlowNumbersCubit(
              flowId: id,
              member: lock ? member(x) : null,
              watchFlowNumbersUsecase: getIt(),
              stopFlowRunUsecase: getIt(),
            )..start(),
            child: FlowNumbersScreen(flowId: id),
          ),
        );
      },
    ),
    GoRoute(
      path: AppRoutes.automationFlowPattern,
      pageBuilder: (BuildContext c, GoRouterState s) {
        final String id = s.pathParameters['flowId'] ?? '';
        return gated(
          c,
          s,
          (BuildContext ctx) => BlocProvider<FlowEditorCubit>(
            key: ValueKey<String>('editor_$id'),
            create: (BuildContext x) => FlowEditorCubit(
              flowId: id,
              member: lock ? member(x) : null,
              uc: getIt<FlowEditorUsecases>(),
            )..start(),
            child: const FlowEditorScreen(),
          ),
        );
      },
    ),
    GoRoute(
      path: AppRoutes.messagingRules,
      pageBuilder: (BuildContext c, GoRouterState s) {
        if (!getIt.isRegistered<WatchMessagingRulesUsecase>()) {
          return page(s, const NotFoundScreen());
        }
        return gated(
          c,
          s,
          (BuildContext ctx) => BlocProvider<MessagingRulesCubit>(
            create: (BuildContext x) => MessagingRulesCubit(
              canEdit: !lock || can(x, Permission.automationManage),
              // Decision 2: the spend line is for the clinic owner only.
              isOwner: !lock || member(x)?.roleKey == RoleKey.owner,
              watchUsecase: getIt(),
              saveUsecase: getIt(),
              pauseUsecase: getIt(),
            )..start(),
            child: const MessagingRulesScreen(),
          ),
        );
      },
    ),
  ];
}
