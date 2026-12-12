import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/approvals/manager/approvals_inbox_cubit.dart';
import 'package:synapse/core/approvals/presentation/approvals_inbox.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/manager/registration_gate.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/config/app_config.dart';
import 'package:synapse/core/config/app_env.dart';
import 'package:synapse/core/config/presentation/feature_gate.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/practice_sandbox.dart';
import 'package:synapse/core/documents/document_printer.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_mapper.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/core/help/help_mode.dart';
import 'package:synapse/core/licence/domain/clinic_day.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/licence/domain/usecases/check_reminder.dart';
import 'package:synapse/core/licence/domain/usecases/mark_reminded.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/licence/presentation/read_only_page.dart';
import 'package:synapse/core/licence/presentation/widgets/grace_reminder_dialog.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/online_preset_remote.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/router/ad_cash_routes.dart';
import 'package:synapse/core/router/ads_routes.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/router/automation_routes.dart';
import 'package:synapse/core/router/doctor_pay_route.dart';
import 'package:synapse/core/router/growth_routes.dart';
import 'package:synapse/core/router/growth_weekly_routes.dart';
import 'package:synapse/core/router/inbox_routes.dart';
import 'package:synapse/core/router/instalments_wiring.dart';
import 'package:synapse/core/router/money_glance_routes.dart';
import 'package:synapse/core/router/money_routes.dart';
import 'package:synapse/core/router/quick_expense_route.dart';
import 'package:synapse/core/router/reports_routes.dart';
import 'package:synapse/core/router/sites_routes.dart';
import 'package:synapse/core/router/vendors_routes.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/sync/data/clinic_watch.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/dental_scope.dart';
import 'package:synapse/core/utils/dev_tools.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/utils/member_language.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_watch_builder.dart';
import 'package:synapse/features/ad_cash/domain/usecases/ads_share_usecases.dart';
import 'package:synapse/features/ai_agent/data/ai_agent_remote.dart';
import 'package:synapse/features/ai_agent/presentation/ai_agent_cubit.dart';
import 'package:synapse/features/ai_agent/presentation/ai_agent_screen.dart';
import 'package:synapse/features/ai_agent/presentation/channels_cubit.dart';
import 'package:synapse/features/ai_agent/presentation/channels_screen.dart';
import 'package:synapse/features/ai_agent/presentation/comments_screen.dart';
import 'package:synapse/features/audit/presentation/audit_screen.dart';
import 'package:synapse/features/audit/presentation/cubit/audit_cubit.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/rule_usecases.dart';
import 'package:synapse/features/automation/presentation/entry/flow_entry_cubit.dart';
import 'package:synapse/features/automation/presentation/flows/flow_problem_count.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/billing/data/visit_cancel_service.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/billing/presentation/documents/receipt_pdf.dart';
import 'package:synapse/features/billing/presentation/manager/patient_money_cubit.dart';
import 'package:synapse/features/billing/presentation/manager/record_visit_cubit.dart';
import 'package:synapse/features/billing/presentation/manager/review_cubit.dart';
import 'package:synapse/features/billing/presentation/review_open_count.dart';
import 'package:synapse/features/billing/presentation/review_screen.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/usecases/appointment_story_usecase.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/booking/presentation/calendar_screen.dart';
import 'package:synapse/features/booking/presentation/manager/book_cubit.dart';
import 'package:synapse/features/booking/presentation/manager/calendar_cubit.dart';
import 'package:synapse/features/booking/presentation/manager/past_visit_cubit.dart';
import 'package:synapse/features/call_items/presentation/manager/absence_calls_cubit.dart';
import 'package:synapse/features/cash/data/datasources/local_cash_datasource.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/usecases/cash_usecases.dart';
import 'package:synapse/features/cash/presentation/cash_days_screen.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/cash/presentation/documents/closing_pdf.dart';
import 'package:synapse/features/cash/presentation/manager/cash_day_cubit.dart';
import 'package:synapse/features/cash/presentation/widgets/open_day_dialog.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/presentation/catalog_screen.dart';
import 'package:synapse/features/catalog/presentation/diagnoses_dialog.dart';
import 'package:synapse/features/catalog/presentation/manager/bulk_change_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/catalog_list_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/choose_specialties_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/manage_catalog_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/price_entry_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/service_detail_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/what_price_cubit.dart';
import 'package:synapse/features/catalog/presentation/price_entry_screen.dart';
import 'package:synapse/features/catalog/presentation/service_sheet.dart';
import 'package:synapse/features/catalog/presentation/what_price_dialog.dart';
import 'package:synapse/features/conflicts/domain/booking_conflict.dart';
import 'package:synapse/features/conflicts/domain/conflicts_repository.dart';
import 'package:synapse/features/conflicts/presentation/conflict_sheet.dart';
import 'package:synapse/features/conflicts/presentation/manager/conflict_cubit.dart';
import 'package:synapse/features/desk/data/open_conflicts_count.dart';
import 'package:synapse/features/desk/data/web_reply_source.dart';
import 'package:synapse/features/desk/presentation/desk_page.dart';
import 'package:synapse/features/desk/presentation/manager/desk_cubit.dart';
import 'package:synapse/features/desk/presentation/manager/desk_message_actions.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_sheets.dart'
    show showCompleteOnArrival;
import 'package:synapse/features/desk/presentation/widgets/web_reply_sheet.dart';
import 'package:synapse/features/dev_gallery/domain/usecases/sample_data_usecases.dart';
import 'package:synapse/features/dev_gallery/presentation/gallery_screen.dart';
import 'package:synapse/features/dev_gallery/presentation/manager/sample_data_cubit.dart';
import 'package:synapse/features/dev_gallery/presentation/speech_test_screen.dart';
import 'package:synapse/features/devices/presentation/devices_cubit.dart';
import 'package:synapse/features/devices/presentation/devices_screen.dart';
import 'package:synapse/features/doctor_day/presentation/absence_actions.dart';
import 'package:synapse/features/doctor_day/presentation/absence_screen.dart';
import 'package:synapse/features/doctor_day/presentation/doctor_day_actions.dart';
import 'package:synapse/features/doctor_day/presentation/manager/absence_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/manager/patient_money_steps_cubit.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/patient_money_steps.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/settings/pay_plan_page.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/doctor_profile_screen.dart';
import 'package:synapse/features/doctors/presentation/doctors_screen.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_cubits.dart';
import 'package:synapse/features/expenses/data/local_expenses_datasource.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expense_filter.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';
import 'package:synapse/features/expenses/presentation/expense_form_sheet.dart';
import 'package:synapse/features/expenses/presentation/expenses_screen.dart';
import 'package:synapse/features/expenses/presentation/manager/expense_settings_cubit.dart';
import 'package:synapse/features/expenses/presentation/manager/expenses_cubit.dart';
import 'package:synapse/features/expenses/presentation/manager/month_cubit.dart';
import 'package:synapse/features/expenses/presentation/month_screen.dart';
import 'package:synapse/features/expenses/presentation/quick_expense_factory.dart';
import 'package:synapse/features/expenses/presentation/settings/expense_settings_screen.dart';
import 'package:synapse/features/expenses/presentation/widgets/due_strip.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_photo_panel.dart';
import 'package:synapse/features/guide/domain/guide_usecases.dart';
import 'package:synapse/features/guide/presentation/manager/guided_steps_settings_cubit.dart';
import 'package:synapse/features/guide/presentation/manager/help_cubit.dart';
import 'package:synapse/features/guide/presentation/manager/next_steps_cubit.dart';
import 'package:synapse/features/guide/presentation/settings/guided_steps_settings_screen.dart';
import 'package:synapse/features/guide/presentation/widgets/help_scope.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/rating_usecases.dart';
import 'package:synapse/features/inbox/presentation/inbox_waiting_count.dart';
import 'package:synapse/features/instalments/data/instalments_datasource.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';
import 'package:synapse/features/instalments/presentation/instalments_factory.dart';
import 'package:synapse/features/my_panel/presentation/change_password_sheet.dart';
import 'package:synapse/features/my_panel/presentation/manager/change_password_cubit.dart';
import 'package:synapse/features/my_panel/presentation/manager/my_panel_cubit.dart';
import 'package:synapse/features/my_panel/presentation/my_panel_screen.dart';
import 'package:synapse/features/my_panel/presentation/sign_out_flow.dart';
import 'package:synapse/features/patient_files/data/patient_files_datasource.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_cubit.dart';
import 'package:synapse/features/patients/data/datasources/person_card_datasource.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';
import 'package:synapse/features/patients/domain/repo/patient_filter_repo.dart';
import 'package:synapse/features/patients/domain/repo/person_crm_repo.dart';
import 'package:synapse/features/patients/domain/usecases/journey_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/lead_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_usecases.dart';
import 'package:synapse/features/patients/presentation/manager/came_from_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/follow_up_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/join_family_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/journeys_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/lead_match_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/link_lead_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/merge_cubits.dart';
import 'package:synapse/features/patients/presentation/manager/name_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/national_id_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_ads_share_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_alerts_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_flows_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_messages_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_profile_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_reach_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_views_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/person_card_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/person_crm_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/phone_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/profile_extras_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/set_guardian_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/timeline_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patient_cubits.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/patient_profile_screen.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/patients_screen.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_sheet.dart';
import 'package:synapse/features/queue/data/datasources/queue_room_writer.dart';
import 'package:synapse/features/queue/domain/entities/undo_outcome.dart';
import 'package:synapse/features/queue/presentation/manager/queue_cubit.dart';
import 'package:synapse/features/queue/presentation/manager/walk_in_cubit.dart';
import 'package:synapse/features/queue/presentation/queue_factory.dart';
import 'package:synapse/features/queue/presentation/queue_screen.dart';
import 'package:synapse/features/roles/presentation/cubit/roles_cubit.dart';
import 'package:synapse/features/roles/presentation/role_editor_page.dart';
import 'package:synapse/features/roles/presentation/roles_screen.dart';
import 'package:synapse/features/room/presentation/manager/room_cubit.dart';
import 'package:synapse/features/room/presentation/room_page.dart';
import 'package:synapse/features/settings/domain/usecases/messaging_rules_usecases.dart';
import 'package:synapse/features/settings/domain/usecases/settings_usecases.dart';
import 'package:synapse/features/settings/presentation/approval_policy_screen.dart';
import 'package:synapse/features/settings/presentation/booking_policies/booking_policies_screen.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';
import 'package:synapse/features/settings/presentation/clinic_settings_screen.dart';
import 'package:synapse/features/settings/presentation/licence_page.dart';
import 'package:synapse/features/settings/presentation/manager/approval_policy_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_cubits.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/licence_page_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/messages_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/patient_lists_cubits.dart';
import 'package:synapse/features/settings/presentation/manager/registration_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/sign_out_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/staff_cubits.dart';
import 'package:synapse/features/settings/presentation/messages_settings_screen.dart';
import 'package:synapse/features/settings/presentation/money_settings_screen.dart';
import 'package:synapse/features/settings/presentation/patient_rules_page.dart';
import 'package:synapse/features/settings/presentation/payers_page.dart';
import 'package:synapse/features/settings/presentation/pronunciation_screen.dart';
import 'package:synapse/features/settings/presentation/settings_screen.dart';
import 'package:synapse/features/settings/presentation/staff_screen.dart';
import 'package:synapse/features/settings/presentation/this_pc_screen.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';
import 'package:synapse/features/setup/presentation/setup_auto_open.dart';
import 'package:synapse/features/setup/presentation/setup_banner.dart';
import 'package:synapse/features/setup/presentation/setup_screen.dart';
import 'package:synapse/features/shell/presentation/app_scaffold_shell.dart';
import 'package:synapse/features/shell/presentation/coming_soon_screen.dart';
import 'package:synapse/features/shell/presentation/no_access_screen.dart';
import 'package:synapse/features/shell/presentation/not_found_screen.dart';
import 'package:synapse/features/shell/presentation/widgets/sync_status_slot.dart';
import 'package:synapse/features/sign_in/presentation/change_pin_sheet.dart';
import 'package:synapse/features/sign_in/presentation/manager/change_pin_cubit.dart';
import 'package:synapse/features/sign_in/presentation/manager/register_pc_cubit.dart';
import 'package:synapse/features/sign_in/presentation/manager/sign_in_cubit.dart';
import 'package:synapse/features/sign_in/presentation/practice_data_screen.dart';
import 'package:synapse/features/sign_in/presentation/register_args.dart';
import 'package:synapse/features/sign_in/presentation/register_pc_screen.dart';
import 'package:synapse/features/sign_in/presentation/sign_in_screen.dart';
import 'package:synapse/features/sign_in/presentation/switch_user.dart';
import 'package:synapse/features/support/presentation/manager/support_cubit.dart';
import 'package:synapse/features/support/presentation/support_screen.dart';
import 'package:synapse/features/sync_issues/presentation/manager/issue_action_cubit.dart';
import 'package:synapse/features/sync_issues/presentation/manager/sync_issues_cubit.dart';
import 'package:synapse/features/sync_issues/presentation/needs_attention_screen.dart';
import 'package:synapse/features/tags/domain/usecases/tags_usecases.dart';
import 'package:synapse/features/tags/domain/usecases/temperature_settings_usecases.dart';
import 'package:synapse/features/tags/presentation/manager/person_tags_cubit.dart';
import 'package:synapse/features/tags/presentation/manager/tags_settings_cubit.dart';
import 'package:synapse/features/tags/presentation/manager/temperature_settings_cubit.dart';
import 'package:synapse/features/tags/presentation/tags_settings_screen.dart';
import 'package:synapse/features/tags/presentation/temperature_settings_screen.dart';
import 'package:synapse/features/tasks/presentation/manager/tasks_cubit.dart';
import 'package:synapse/features/tasks/presentation/tasks_screen.dart';
import 'package:synapse/features/treatment_plans/data/lab_cases.dart';
import 'package:synapse/features/treatment_plans/data/plan_visit_ticks.dart';
import 'package:synapse/features/treatment_plans/data/treatment_plans_datasource.dart';
import 'package:synapse/features/treatment_plans/presentation/treatment_plans_cubit.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendors_usecases.dart';
import 'package:synapse/features/vendors/presentation/vendor_payables_card.dart';
import 'package:synapse/features/visits/domain/entities/visit_entities.dart';
import 'package:synapse/features/visits/presentation/documents/visit_slip_pdf.dart';
import 'package:url_launcher/url_launcher.dart';

/// All routes sit inside one shell (rail and top bar). This file is part of the
/// composition root: it is the only place besides `app_providers.dart` that reads `getIt`.
/// The clinic's national-ID rule, mode and label, read when a profile opens.
NationalIdPolicy _nationalIdPolicy(BuildContext c) {
  final ClinicRules rules = getIt<ClinicRulesWatcher>().current;
  final CountryProfile profile = CountryProfile.of(rules.country);
  return NationalIdPolicy(
    rule: profile.nationalId,
    mode: rules.patients.nationalIdCheck,
    label: rules.patients.labelFor(c.locale.languageCode, profile),
    isEgypt: rules.country == 'EG',
  );
}

abstract class AppRouter {
  /// [gate] says whether this PC belongs to a clinic. Without one (tests of single screens)
  /// there is no gating; the app passes the real one from the locator.
  static GoRouter create({
    String initialLocation = AppRoutes.root,
    RegistrationGate? gate,
    bool lock = false,
  }) {
    final RegistrationGate? registration =
        gate ?? (getIt.isRegistered<RegistrationGate>() ? getIt<RegistrationGate>() : null);
    return GoRouter(
      initialLocation: initialLocation,
      refreshListenable: registration,
      redirect: (BuildContext context, GoRouterState state) {
        if (lock) {
          final String? toRoom = roomOnlyRedirect(_sessionMember(context), state.uri.path);
          if (toRoom != null) {
            return toRoom;
          }
        }
        if (registration == null || !registration.isKnown) {
          return null;
        }
        final bool onWelcome = state.uri.path.startsWith(AppRoutes.welcome);
        if (!registration.isRegistered && !onWelcome) {
          return AppRoutes.welcome;
        }
        if (registration.isRegistered && onWelcome) {
          return AppRoutes.root;
        }
        return null;
      },
      routes: <RouteBase>[
        GoRoute(
          path: AppRoutes.welcome,
          pageBuilder: (_, GoRouterState s) => _page(
            s,
            BlocProvider<SignInCubit>(
              create: (_) => SignInCubit(signInUsecase: getIt(), discardSignInUsecase: getIt()),
              child: SignInScreen(closedNotice: getIt<ClinicClosedNotice>()),
            ),
          ),
          routes: <RouteBase>[
            GoRoute(
              path: 'register-pc',
              redirect: (_, GoRouterState s) => s.extra is String ? null : AppRoutes.welcome,
              pageBuilder: (_, GoRouterState s) => _page(
                s,
                BlocProvider<RegisterPcCubit>(
                  create: (_) => _registerPcCubit(),
                  child: RegisterPcScreen(memberId: s.extra! as String),
                ),
              ),
            ),
            GoRoute(
              path: 'practice-data',
              redirect: (_, GoRouterState s) => s.extra is RegisterArgs ? null : AppRoutes.welcome,
              pageBuilder: (_, GoRouterState s) => _page(
                s,
                BlocProvider<RegisterPcCubit>(
                  create: (_) => _registerPcCubit(),
                  child: PracticeDataScreen(args: s.extra! as RegisterArgs),
                ),
              ),
            ),
          ],
        ),
        ShellRoute(
          builder: (BuildContext context, GoRouterState state, Widget child) {
            return MultiRepositoryProvider(
              providers: <SingleChildWidget>[
                RepositoryProvider<ClockService>.value(value: getIt()),
                RepositoryProvider<PatientsFactory>.value(value: patientsFactory()),
                RepositoryProvider<QueueFactory>.value(
                  value: QueueFactory(
                    canManage: lock && _can(context, Permission.queueManage),
                    createWalkInCubit: () => WalkInCubit(
                      branchId: getIt<CurrentIdentity>().branchId,
                      member: lock ? _currentMember(context) : null,
                      clock: getIt(),
                      watchPatientsUsecase: getIt(),
                      watchDoctorsUsecase: getIt(),
                      watchBookingSettingsUsecase: getIt(),
                      watchDoctorBusyUsecase: getIt(),
                      addWalkInUsecase: getIt(),
                      watchDoctorHoursUsecase: getIt(),
                      adviseVisitKindUsecase: getIt(),
                      watchDayChoicesUsecase: getIt(),
                      watchWaitingCountsUsecase: getIt(),
                      watchDepartmentsUsecase: getIt.isRegistered<WatchDepartmentsUsecase>()
                          ? getIt()
                          : null,
                      watchClinicRulesUsecase: getIt(),
                      watchBranchesUsecase: getIt(),
                    ),
                  ),
                ),
                RepositoryProvider<BookingFactory>.value(
                  value: BookingFactory(
                    canBook: lock && _can(context, Permission.appointmentsManage),
                    createBookCubit: () => _bookCubit(context, lock),
                    approvals: lock && getIt.isRegistered<ApprovalAsker>()
                        ? getIt<ApprovalAsker>()
                        : null,
                    createPatientAppointmentsCubit:
                        getIt.isRegistered<WatchPatientAppointmentsUsecase>()
                        ? () => PatientAppointmentsCubit(
                            watchPatientAppointmentsUsecase: getIt(),
                            member: lock ? _currentMember(context) : null,
                            answerRequestUsecase: getIt.isRegistered<AnswerRequestUsecase>()
                                ? getIt()
                                : null,
                          )
                        : null,
                    createAppointmentStoryCubit: getIt.isRegistered<WatchAppointmentStoryUsecase>()
                        ? () => AppointmentStoryCubit(watchAppointmentStoryUsecase: getIt())
                        : null,
                    // Without the lock screen (tests) there is no session: no money, as every other key here.
                    canSeeMoney:
                        lock &&
                        (_can(context, Permission.billingCollect) ||
                            _can(context, Permission.reportsView)),
                    // «تسجيل زيارة فاتت» (phase 2): visits.record_past, at this PC's branch.
                    createPastVisitCubit:
                        lock &&
                            _can(context, Permission.visitsRecordPast) &&
                            getIt<CurrentIdentity>().branchId.isNotEmpty
                        ? () => PastVisitCubit(
                            watchDoctors: getIt(),
                            record: getIt(),
                            clock: getIt(),
                            member: _currentMember(context),
                            branchId: getIt<CurrentIdentity>().branchId,
                          )
                        : null,
                  ),
                ),
                RepositoryProvider<BillingFactory>.value(value: _billingFactory(context, lock)),
                // specs/032 §D: instalment plans (profile, treatment plans, Desk, Money at a glance).
                if (buildInstalmentsFactory(
                      context,
                      lock: lock,
                      member: lock ? _currentMember(context) : null,
                      canWrite: !lock || (context.read<LicenceCubit?>()?.state.canWrite ?? true),
                    )
                    case final InstalmentsFactory f)
                  RepositoryProvider<InstalmentsFactory>.value(value: f),
                RepositoryProvider<CashFactory>.value(value: _cashFactory(context, lock)),
                RepositoryProvider<QuickExpenseFactory>.value(
                  value: buildQuickExpenseFactory(
                    member: lock ? _currentMember(context) : null,
                    canWrite: lock && (context.read<LicenceCubit?>()?.state.canWrite ?? true),
                    canOpenDay: lock && _can(context, Permission.cashManage),
                  ),
                ),
                RepositoryProvider<DoctorPayFactory>.value(
                  value: buildDoctorPayFactory(
                    member: lock ? _currentMember(context) : null,
                    canWrite: !lock || (context.read<LicenceCubit?>()?.state.canWrite ?? true),
                    approvals: lock && getIt.isRegistered<ApprovalAsker>()
                        ? getIt<ApprovalAsker>()
                        : null,
                  ),
                ),
                RepositoryProvider<GlobalSearchFactory>.value(
                  value: GlobalSearchFactory(
                    () => WatchPatientsCubit(watchPatientsUsecase: getIt(), limit: 8),
                  ),
                ),
              ],
              child: _helpScope(
                context,
                lock: lock,
                child: _graceReminder(
                  lock: lock,
                  child: SetupAutoOpen(
                    watchUsecase:
                        lock &&
                            _can(context, Permission.settingsClinic) &&
                            getIt.isRegistered<WatchSetupStatusUsecase>()
                        ? getIt()
                        : null,
                    finishUsecase: getIt.isRegistered<FinishSetupUsecase>() ? getIt() : null,
                    child: AppScaffoldShell(
                      location: state.uri.path,
                      registration: registration,
                      openConflicts: lock ? _openConflicts() : null,
                      inboxWaiting: lock ? _inboxWaiting() : null,
                      reviewOpen: lock && _can(context, Permission.billingReview)
                          ? _reviewOpen()
                          : null,
                      automationProblems: lock ? _automationProblems() : null,
                      userName: lock ? _userName(context) : null,
                      onLock: lock
                          ? () => context.read<SessionBloc>().add(const LockRequested())
                          : null,
                      onSwitchUser: lock ? () => switchUser(context) : null,
                      onOpenPanel: lock ? () => context.go(AppRoutes.myPanel) : null,
                      onSignOut: lock
                          ? () => confirmSignOutOfThisPc(
                              context,
                              usecase: getIt(),
                              memberId: _memberId(context),
                            )
                          : null,
                      child: _updateGate(
                        SetupBanner(
                          location: state.uri.path,
                          watchUsecase:
                              lock &&
                                  _can(context, Permission.settingsClinic) &&
                                  getIt.isRegistered<WatchSetupStatusUsecase>()
                              ? getIt()
                              : null,
                          finishUsecase: getIt.isRegistered<SetSetupDismissedUsecase>()
                              ? getIt()
                              : null,
                          access: _setupAccess(context, lock),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
          routes: <RouteBase>[
            GoRoute(
              path: AppRoutes.root,
              redirect: (BuildContext c, _) =>
                  lock && _currentMember(c)?.roleKey == RoleKey.receptionist
                  ? AppRoutes.desk
                  : AppRoutes.patients,
            ),
            GoRoute(
              path: AppRoutes.room,
              pageBuilder: (BuildContext c, GoRouterState s) {
                // specs/031 W-06: an assistant works in the room of the doctor they assist.
                final String? doctorId = _currentMember(c)?.roomDoctorId;
                // specs/031 F-08: lab cases for who records visits (the doctor and the assistant).
                final DateTime today = ClinicTime.at(
                  getIt<ClockService>().now(),
                  ClinicTime.clinicZone,
                ).date;
                final Stream<List<LabCase>>? labs =
                    (!lock || _can(c, Permission.visitsRecord)) && getIt.isRegistered<AppDatabase>()
                    ? LabCases.watch(
                        getIt(),
                        today:
                            '${today.year.toString().padLeft(4, '0')}-'
                            '${today.month.toString().padLeft(2, '0')}-'
                            '${today.day.toString().padLeft(2, '0')}',
                        doctorId: doctorId,
                      )
                    : null;
                return _page(
                  s,
                  doctorId == null
                      ? RoomPage(linked: false, labCases: labs, today: today)
                      : BlocProvider<RoomCubit>(
                          create: (_) => RoomCubit(
                            doctorId: doctorId,
                            branchId: getIt<CurrentIdentity>().branchId,
                            clock: getIt(),
                            repo: getIt(),
                            // "Next in" from the room only with queue.manage (else "Ready for next").
                            member: lock ? _currentMember(c) : null,
                            roomStepUsecase: getIt(),
                          )..start(),
                          child: RoomPage(labCases: labs, today: today),
                        ),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.desk,
              pageBuilder: (BuildContext c, GoRouterState s) => _page(
                s,
                Builder(
                  builder: (BuildContext c) {
                    if (lock &&
                        !_can(c, Permission.appointmentsManage) &&
                        !_can(c, Permission.queueManage)) {
                      return denied(
                        c,
                        roles: const <PageFor>[
                          PageFor.owner,
                          PageFor.receptionist,
                          PageFor.branchManager,
                        ],
                      );
                    }
                    final PatientsFactory? pf = readOptional<PatientsFactory>(c);
                    return BlocProvider<DeskCubit>(
                      create: (_) => DeskCubit(
                        branchId: getIt<CurrentIdentity>().branchId,
                        member: lock ? _currentMember(c) : null,
                        clock: getIt(),
                        repo: getIt(),
                        policy: getIt(),
                        arriveUsecase: getIt(),
                        cancelUsecase: getIt(),
                        confirmCallUsecase: getIt(),
                        rescheduleUsecase: getIt(),
                        watchFreeTimesUsecase: getIt(),
                        setTicketStageUsecase: getIt(),
                        notHereUsecase: getIt(),
                        lastStepUsecase: getIt(),
                        undoLastStepUsecase: getIt(),
                        undoLast: lock ? _undoLast : null,
                        memberId: getIt<CurrentIdentity>().memberId,
                        watchDutiesUsecase: getIt(),
                        markTaskUsecase: getIt(),
                        recordReminderCallUsecase: getIt(),
                        recordCallTryUsecase: getIt(),
                        watchMoneyTasksUsecase: getIt(),
                        finishMoneyTaskUsecase: getIt(),
                        closePastDaysUsecase: getIt(),
                        markArrivedUsecase: getIt(),
                        messageActions: getIt.isRegistered<WatchConversationsUsecase>()
                            ? DeskMessageActions(
                                recordOutcome: getIt(),
                                setDoNotMessage: getIt(),
                                setWaState: getIt(),
                                answerPendingPhone: getIt(),
                                openWhatsapp: getIt(),
                                finishManual: getIt(),
                                markRatingChecked: getIt.isRegistered<MarkRatingCheckedUsecase>()
                                    ? getIt()
                                    : null,
                              )
                            : null,
                      )..start(),
                      child: DeskPage(
                        clock: getIt(),
                        branchName: getIt<CurrentIdentity>().branchCode,
                        syncSlot: const SyncStatusSlot(compact: true),
                        branchId: getIt<CurrentIdentity>().branchId,
                        cancelReasons: () => getIt<ClinicRulesWatcher>().current.cancelReasons,
                        offerWebReply: (BuildContext ctx, WebReplyRequest r) {
                          final LocalDeviceSettingsDatasource prefs = LocalDeviceSettingsDatasource(
                            db: getIt(),
                          );
                          return offerWebReply(
                            ctx,
                            request: r,
                            replies: getIt<ClinicRulesWatcher>().current.webReplies,
                            source: WebReplySource(db: getIt()),
                            readSetting: prefs.readValue,
                            writeSetting: prefs.writeValue,
                          );
                        },
                        createNextSteps: () {
                          late final NextStepsCubit cubit;
                          cubit = NextStepsCubit(
                            loadFlows: getIt(),
                            watchMarks: getIt(),
                            watchSettings: getIt(),
                            watchOthers: getIt(),
                            markUsecase: MarkStepUsecase(
                              repo: getIt(),
                              requiredSteps: () => cubit.requiredSteps,
                            ),
                            watchToday: getIt(),
                            watchMoney: getIt(),
                            watchPractice: getIt(),
                            practising: PracticeSandbox.active.value,
                            watchExpenseTemplates: getIt(),
                            watchRecordedTemplates: getIt(),
                            watchExpenseCategories: getIt(),
                            watchDoctorBalances: getIt(),
                            watchDoctorsWithoutPlan: getIt(),
                            now: () => getIt<ClockService>().now(),
                          );
                          return cubit;
                        },
                        openConflict: (BuildContext ctx, BookingConflict conflict) =>
                            _openConflict(ctx, conflict, lock),
                        loadPatient: pf == null
                            ? null
                            : (String id) async {
                                await for (final Either<Failure, PatientEntity> r
                                    in getIt<WatchPatientUsecase>()(params: id)) {
                                  return r.fold((_) => null, (PatientEntity p) => p);
                                }
                                return null;
                              },
                      ),
                    );
                  },
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.approvals,
              pageBuilder: (BuildContext c, GoRouterState s) => _page(
                s,
                Builder(
                  builder: (BuildContext c) {
                    if (lock &&
                        (!_can(c, Permission.adminApproveRequests) ||
                            getIt<ClinicRulesWatcher>().current.approval.mode ==
                                ApprovalMode.pinOnly)) {
                      return denied(
                        c,
                        roles: const <PageFor>[PageFor.owner, PageFor.branchManager],
                      );
                    }
                    return BlocProvider<ApprovalsInboxCubit>(
                      create: (_) => ApprovalsInboxCubit(
                        watch: getIt(),
                        approve: getIt(instanceName: 'approve'),
                        reject: getIt(instanceName: 'reject'),
                      ),
                      child: ApprovalsInbox(
                        myDiscountLimitPct: _currentMember(c)?.limits.canApproveUpToPct ?? 0,
                      ),
                    );
                  },
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.tasks,
              pageBuilder: (BuildContext c, GoRouterState s) => _page(
                s,
                Builder(
                  builder: (BuildContext c) {
                    if (lock && !_can(c, Permission.tasksManage)) {
                      return denied(
                        c,
                        roles: const <PageFor>[
                          PageFor.owner,
                          PageFor.receptionist,
                          PageFor.branchManager,
                        ],
                      );
                    }
                    final DateTime today = ClinicTime.at(
                      getIt<ClockService>().now(),
                      ClinicTime.clinicZone,
                    ).date;
                    final DateTime since = today.subtract(const Duration(days: 30));
                    return BlocProvider<TasksCubit>(
                      create: (_) => TasksCubit(
                        member: lock ? _currentMember(c) : null,
                        since:
                            '${since.year.toString().padLeft(4, '0')}-'
                            '${since.month.toString().padLeft(2, '0')}-'
                            '${since.day.toString().padLeft(2, '0')}',
                        watchRoutines: getIt(),
                        watchTasks: getIt(),
                        watchPeople: getIt(),
                        saveTaskUsecase: getIt(),
                        saveRoutineUsecase: getIt(),
                        setRoutineActiveUsecase: getIt(),
                        cancelTaskUsecase: getIt(),
                        overdueReplies: getIt.isRegistered<WatchOverdueRepliesUsecase>()
                            ? getIt<WatchOverdueRepliesUsecase>()(
                                params: const NoParams(),
                              ).map((Either<Failure, int> r) => r.fold((_) => 0, (int n) => n))
                            : null,
                      )..start(),
                      child: TasksScreen(today: today, branchId: getIt<CurrentIdentity>().branchId),
                    );
                  },
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.cashDays,
              pageBuilder: (BuildContext c, GoRouterState s) =>
                  _page(s, CashDaysScreen(cash: _cashFactory(c, lock))),
            ),
            GoRoute(
              path: AppRoutes.expenses,
              pageBuilder: (BuildContext c, GoRouterState s) => _page(
                s,
                SessionBuilder(
                  builder: (BuildContext c) {
                    final CurrentMember? member = lock ? _currentMember(c) : null;
                    if (lock && !ExpenseRules.canRecord(member)) {
                      return denied(c, roles: const <PageFor>[PageFor.owner, PageFor.accountant]);
                    }
                    final ClinicRules rules = getIt<ClinicRulesWatcher>().current;
                    final ({ExpenseFilter filter, ExpensePeriod period})? start = _expensesStart(
                      s.uri.queryParameters,
                      _clinicToday(),
                    );
                    return BlocProvider<ExpensesCubit>(
                      // A new filter from the month page makes a new list.
                      key: ValueKey<String>(s.uri.toString()),
                      create: (_) => ExpensesCubit(
                        member: member,
                        today: _clinicToday,
                        weekStart: rules.weekStart,
                        watchExpenses: getIt(),
                        watchCategories: getIt(),
                        watchAccounts: getIt(),
                        watchOpenDay: getIt(),
                        watchBranches: getIt(),
                        reverseUsecase: getIt(),
                        initial: start?.filter,
                        initialPeriod: start?.period ?? ExpensePeriod.today,
                      )..start(),
                      child: ExpensesScreen(
                        currency: rules.currency,
                        reverseReasons: rules.expenseReverseReasons,
                        showMonth: !lock || _canOverseeMoney(member),
                        onAdd: (BuildContext ctx) => openExpenseForm(ctx),
                        dueStrip: ExpenseDueStrip(canRecord: ExpenseRules.canRecord(member)),
                        photoBuilder: (Expense e) => ExpensePhotoPanel(
                          expense: e,
                          uploads: getIt<UploadQueue>(),
                          watchAttachment: getIt<LocalExpensesDatasource>().watchAttachment,
                          attach: lock && ExpenseRules.canRecord(member)
                              ? (String id, String path) async {
                                  await getIt<LocalExpensesDatasource>().attachPhoto(
                                    id,
                                    path,
                                    getIt<ClockService>().now().toUtc().toIso8601String(),
                                  );
                                  getIt<UploadQueue>().kick();
                                }
                              : null,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.expensesMonth,
              pageBuilder: (BuildContext c, GoRouterState s) => _page(
                s,
                SessionBuilder(
                  builder: (BuildContext c) {
                    if (lock && !_canOverseeMoney(_currentMember(c))) {
                      return denied(c, roles: const <PageFor>[PageFor.owner, PageFor.accountant]);
                    }
                    return BlocProvider<MonthCubit>(
                      create: (_) => MonthCubit(
                        today: _clinicToday(),
                        watchMonthRows: getIt(),
                        watchCategories: getIt(),
                        watchRecordVat: getIt(),
                        watchBranches: getIt(),
                        watchShares: getIt(),
                      )..start(),
                      child: MonthScreen(
                        currency: getIt<ClinicRulesWatcher>().current.currency,
                        payables: VendorPayablesCard(
                          currency: CurrencyCode.of(getIt<ClinicRulesWatcher>().current.currency),
                          owedMinor: getIt<WatchVendorTotalsUsecase>()(params: const NoParams())
                              .map(
                                (Either<Failure, Map<String, VendorTotals>> r) => r
                                    .getOrElse(() => const <String, VendorTotals>{})
                                    .values
                                    .fold<int>(
                                      0,
                                      (int a, VendorTotals t) =>
                                          a + (t.owedMinor > 0 ? t.owedMinor : 0),
                                    ),
                              ),
                          onOpen: () => c.go(AppRoutes.vendors),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.reports,
              pageBuilder: (BuildContext c, GoRouterState s) => _page(
                s,
                Builder(
                  builder: (BuildContext c) {
                    if (lock && !ReportsRoutes.canSee(_currentMember(c))) {
                      return denied(
                        c,
                        roles: const <PageFor>[
                          PageFor.owner,
                          PageFor.accountant,
                          PageFor.branchManager,
                        ],
                      );
                    }
                    return ReportsRoutes.home(
                      c,
                      today: _clinicToday(),
                      adToCash: canOpenAdToCash((Permission p) => !lock || _can(c, p)),
                      growth: GrowthRoutes.listed((Permission p) => !lock || _can(c, p)),
                      weekly: GrowthRoutes.canOpenMoney((Permission p) => !lock || _can(c, p)),
                    );
                  },
                ),
              ),
            ),
            // Before `/reports/:id`, which would take `ad-to-cash` or `growth` as a report id.
            ...adToCashRoutes(lock: lock, page: _page, can: _can, today: _clinicToday),
            ...growthRoutes(lock: lock, page: _page, can: _can, today: _clinicToday),
            ...sitesRoutes(lock: lock, page: _page, can: _can, member: _currentMember),
            ...vendorsRoutes(lock: lock, page: _page, member: _currentMember, today: _clinicToday),
            ...moneyGlanceRoutes(
              lock: lock,
              page: _page,
              member: _currentMember,
              today: _clinicToday,
            ),
            ...growthWeeklyRoutes(lock: lock, page: _page, can: _can),
            GoRoute(
              path: AppRoutes.reportPage,
              pageBuilder: (BuildContext c, GoRouterState s) => _page(
                s,
                Builder(
                  builder: (BuildContext c) {
                    // Reports.view reads every report; a cashier (cash.manage) reads the Cash days report only.
                    if (lock &&
                        !ReportsRoutes.canSee(_currentMember(c)) &&
                        !(s.pathParameters['id'] == 'cash_days' &&
                            _can(c, Permission.cashManage))) {
                      return denied(
                        c,
                        roles: const <PageFor>[
                          PageFor.owner,
                          PageFor.accountant,
                          PageFor.branchManager,
                        ],
                      );
                    }
                    return ReportsRoutes.page(c, s, today: _clinicToday);
                  },
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.patientsNew,
              redirect: (_, GoRouterState s) {
                return Uri(
                  path: AppRoutes.patients,
                  queryParameters: <String, String>{'new': '1', ...s.uri.queryParameters},
                ).toString();
              },
            ),
            GoRoute(
              path: AppRoutes.patients,
              pageBuilder: (_, GoRouterState s) {
                final Map<String, String> q = s.uri.queryParameters;
                return _page(
                  s,
                  MultiBlocProvider(
                    providers: <SingleChildWidget>[
                      BlocProvider<WatchPatientsCubit>(
                        create: (_) => WatchPatientsCubit(
                          watchPatientsUsecase: getIt(),
                          watchFilteredUsecase: getIt(),
                        ),
                      ),
                      BlocProvider<PatientViewsCubit>(
                        create: (_) => PatientViewsCubit(
                          watchViewsUsecase: getIt(),
                          saveViewsUsecase: getIt(),
                          loadOptionsUsecase: getIt(),
                          watchLeadCountUsecase: getIt.isRegistered<WatchLeadCountUsecase>()
                              ? getIt()
                              : null,
                          watchReadyCountsUsecase: getIt.isRegistered<WatchReadyCountsUsecase>()
                              ? getIt()
                              : null,
                        ),
                      ),
                      // "Enter into a flow…" for the people listed (specs/017 T035).
                      if (getIt.isRegistered<EnterFlowManyUsecase>())
                        BlocProvider<FlowEntryCubit>(
                          create: (BuildContext c) => FlowEntryCubit(
                            canEnter:
                                !lock ||
                                _can(c, Permission.automationManage) ||
                                _can(c, Permission.inboxReply),
                            activeFlowsUsecase: getIt(),
                            enterFlowManyUsecase: getIt(),
                            watchOnlineUsecase: getIt(),
                          )..start(),
                        ),
                    ],
                    child: Builder(
                      builder: (BuildContext c) => PatientsScreen(
                        canMerge: lock && _can(c, Permission.patientsMerge),
                        registerRequest: q['new'] == '1'
                            ? RegisterRequest(name: q['name'], phone: q['phone'])
                            : null,
                      ),
                    ),
                  ),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.patientProfile,
              pageBuilder: (_, GoRouterState s) {
                return _page(
                  s,
                  MultiBlocProvider(
                    providers: <SingleChildWidget>[
                      BlocProvider<WatchPatientCubit>(
                        create: (_) => WatchPatientCubit(watchPatientUsecase: getIt()),
                      ),
                      BlocProvider<WatchFamilyCubit>(
                        create: (_) => WatchFamilyCubit(watchFamilyMembersUsecase: getIt()),
                      ),
                      BlocProvider<WatchFamilyBalancesCubit>(
                        create: (_) =>
                            WatchFamilyBalancesCubit(watchFamilyBalancesUsecase: getIt()),
                      ),
                      BlocProvider<WatchHistoryCubit>(
                        create: (_) => WatchHistoryCubit(watchPatientHistoryUsecase: getIt()),
                      ),
                      BlocProvider<PatientProfileCubit>(
                        create: (_) => PatientProfileCubit(watchPatientProfileUsecase: getIt()),
                      ),
                      BlocProvider<TimelineCubit>(
                        create: (BuildContext c) => c.read<PatientsFactory>().createTimelineCubit(),
                      ),
                    ],
                    child: _patientGrowth(
                      contactId: s.pathParameters['id'] ?? '',
                      lock: lock,
                      child: _patientFlows(
                        s.pathParameters['id'] ?? '',
                        lock: lock,
                        child: _patientMessages(
                          s.pathParameters['id'] ?? '',
                          show: (BuildContext c) => !lock || _can(c, Permission.inboxView),
                          reply: (BuildContext c) => !lock || _can(c, Permission.inboxReply),
                          child: Builder(
                            builder: (BuildContext c) => PatientProfileScreen(
                              key: ValueKey<String>(s.pathParameters['id'] ?? ''),
                              patientId: s.pathParameters['id'] ?? '',
                              canSeeAlerts: _can(c, Permission.patientsAlertsView),
                              canEditAlerts: _can(c, Permission.patientsEdit),
                              canTag:
                                  _can(c, Permission.patientsEdit) ||
                                  _can(c, Permission.tagsManage),
                              canMerge: _can(c, Permission.patientsMerge),
                              canPlan: _can(c, Permission.visitsRecord),
                              canFiles:
                                  _can(c, Permission.patientsFiles) &&
                                  (_can(c, Permission.patientsEdit) ||
                                      _can(c, Permission.visitsRecord)),
                              canCreate: _can(c, Permission.patientsCreate),
                              canManagePayers: _can(c, Permission.settingsClinic),
                              payerKinds: <PayerKind>[
                                for (final String k
                                    in getIt<ClinicRulesWatcher>().current.patients.payerKinds)
                                  ?PayerKind.fromValue(k),
                              ],
                              canViewAudit: _can(c, Permission.adminViewAuditLog),
                              recheckMonths: getIt<ClinicRulesWatcher>()
                                  .current
                                  .patients
                                  .pregnancyRecheckMonths,
                              hijri: getIt<ClinicRulesWatcher>().current.patients.hijri,
                              idPolicy: _nationalIdPolicy(c),
                              mergedFromCode: s.uri.queryParameters['from'],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.settings,
              pageBuilder: (BuildContext c, GoRouterState s) => _page(
                s,
                Builder(
                  builder: (BuildContext c) {
                    final bool staff = lock && _can(c, Permission.staffManage);
                    if (staff && getIt.isRegistered<WatchStaffUsecase>()) {
                      // Reads the staff list once ahead, so Users opens with it at once.
                      unawaited(
                        getIt<WatchStaffUsecase>()(params: const NoParams()).first.then((_) {}),
                      );
                    }
                    return SettingsScreen(
                      canManageStaff: staff,
                      canEditRoles: lock && _can(c, Permission.rolesEdit),
                      canManageDevices: lock && _can(c, Permission.devicesManage),
                      canEditClinic: lock && _can(c, Permission.settingsClinic),
                      // Deciders, and (read only) the people whose own entries wait for a decision.
                      canReview: lock && _canSeeReview(c),
                      canCashDaysReport:
                          lock &&
                          _can(c, Permission.cashManage) &&
                          !_can(c, Permission.reportsView),
                      canViewAudit: lock && _can(c, Permission.adminViewAuditLog),
                      canBookingSettings: lock && _can(c, Permission.bookingSettings),
                      canExpenses: lock && _canExpenses(c),
                      canMessages: lock && _canMessages(c),
                      canTags: lock && _can(c, Permission.tagsManage),
                      canMessagingRules:
                          lock &&
                          _can(c, Permission.automationView) &&
                          getIt.isRegistered<WatchMessagingRulesUsecase>() &&
                          (!getIt.isRegistered<AppConfigWatcher>() ||
                              getIt<AppConfigWatcher>().value.isOn(AppConfig.engine)),
                      canAds: lock && canOpenAdsSettings((Permission p) => _can(c, p)),
                      canSites: lock && SitesRoutes.listed((Permission p) => _can(c, p)),
                    );
                  },
                ),
              ),
              routes: <RouteBase>[
                GoRoute(
                  path: 'catalog',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    Builder(
                      builder: (BuildContext c) => BlocProvider<CatalogListCubit>(
                        create: (_) => CatalogListCubit(
                          watchServicesUsecase: getIt(),
                          watchDepartmentsUsecase: getIt(),
                          watchNeedingPriceCountUsecase: getIt(),
                        )..watch(),
                        child: CatalogScreen(
                          canManage: lock && _can(c, Permission.catalogManage),
                          diagnoses: _diagnosesPort(c, lock),
                          createChooseCubit: () => ChooseSpecialtiesCubit(
                            loadPresetUsecase: getIt(),
                            watchServicesUsecase: getIt(),
                            applyPresetUsecase: getIt(),
                            member: lock ? _currentMember(c) : null,
                          ),
                          createBulkCubit: () => BulkChangeCubit(
                            planUsecase: getIt(),
                            applyUsecase: getIt(),
                            member: lock ? _currentMember(c) : null,
                          ),
                          createDetailCubit: (String itemId) => ServiceDetailCubit(
                            watchOverridesUsecase: getIt(),
                            watchBranchesUsecase: getIt(),
                            watchDoctorsUsecase: getIt(),
                            setBranchPriceUsecase: getIt(),
                            watchHistoryUsecase: getIt(),
                            setPriceUsecase: getIt(),
                            watchCurrencyUsecase: getIt(),
                            setActiveUsecase: getIt(),
                            itemId: itemId,
                            member: lock ? _currentMember(c) : null,
                            watchChargeRules: getIt(),
                            setChargeRule: getIt(),
                          ),
                          createManageCubit: () => ManageCatalogCubit(
                            saveServiceUsecase: getIt(),
                            saveDepartmentUsecase: getIt(),
                            setServiceActiveUsecase: getIt(),
                            setDepartmentActiveUsecase: getIt(),
                            setDepartmentFollowUpUsecase: getIt(),
                            setConsultPriceUsecase: getIt(),
                          ),
                          createPriceCubit: () => PriceEntryCubit(
                            watchServicesUsecase: getIt(),
                            watchCurrencyUsecase: getIt(),
                            setClinicPriceUsecase: getIt(),
                            member: lock ? _currentMember(c) : null,
                          ),
                          member: lock ? _currentMember(c) : null,
                        ),
                      ),
                    ),
                  ),
                ),
                GoRoute(
                  path: 'catalog/what-price',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    Builder(
                      builder: (BuildContext c) => BlocProvider<WhatPriceCubit>(
                        create: (_) => WhatPriceCubit(
                          watchServicesUsecase: getIt(),
                          watchBranchesUsecase: getIt(),
                          watchDoctorsUsecase: getIt(),
                          watchRulesUsecase: getIt(),
                          watchCurrencyUsecase: getIt(),
                          resolveUsecase: getIt(),
                          setClinicPriceUsecase: getIt(),
                          member: lock ? _currentMember(c) : null,
                        )..watch(),
                        child: WhatPriceScreen(
                          canManage: lock && _can(c, Permission.catalogManage),
                        ),
                      ),
                    ),
                  ),
                ),
                GoRoute(
                  path: 'catalog/price-entry',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.catalogManage)) {
                          return denied(c);
                        }
                        return BlocProvider<PriceEntryCubit>(
                          create: (_) => PriceEntryCubit(
                            watchServicesUsecase: getIt(),
                            watchCurrencyUsecase: getIt(),
                            setClinicPriceUsecase: getIt(),
                            member: lock ? _currentMember(c) : null,
                          )..watch(),
                          child: const PriceEntryScreen(),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'staff',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.staffManage)) {
                          return denied(c);
                        }
                        return MultiBlocProvider(
                          providers: <BlocProvider<dynamic>>[
                            BlocProvider<StaffListCubit>(
                              create: (_) => StaffListCubit(watchStaffUsecase: getIt())..watch(),
                            ),
                            BlocProvider<RolesCubit>(
                              // Loaded with the page, so "Add a member" has every role at once.
                              lazy: false,
                              create: (_) =>
                                  RolesCubit(watch: getIt(), copy: getIt(), delete: getIt()),
                            ),
                          ],
                          child: StaffScreen(
                            withRoles: true,
                            onOpenTasks: !lock || _can(c, Permission.tasksManage)
                                ? () => c.go(AppRoutes.tasks)
                                : null,
                            createAction: () => StaffActionCubit(
                              createUsecase: getIt(),
                              resetUsecase: getIt(),
                              setActiveUsecase: getIt(),
                              setRoleUsecase: getIt(),
                              setGenderUsecase: getIt(),
                              setMemberRoleUsecase: getIt(),
                              setDoctorUsecase: getIt(),
                              setAssistsDoctorUsecase: getIt(),
                              setPermissionsUsecase: getIt(),
                              signInLockedUsecase: getIt(),
                              unlockSignInUsecase: getIt(),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'clinic',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.settingsClinic)) {
                          return denied(c);
                        }
                        return MultiBlocProvider(
                          providers: <SingleChildWidget>[
                            BlocProvider<ClinicCubit>(
                              create: (_) => ClinicCubit(watchClinicUsecase: getIt())..watch(),
                            ),
                            BlocProvider<IdleSaveCubit>(
                              create: (_) => IdleSaveCubit(setIdleLockMinutesUsecase: getIt()),
                            ),
                            BlocProvider<StorageUsageCubit>(
                              create: (_) =>
                                  StorageUsageCubit(getStorageUsageUsecase: getIt())..load(),
                            ),
                            if (getIt.isRegistered<SaveClinicRulesUsecase>())
                              BlocProvider<ClinicRulesCubit>(
                                create: (_) => ClinicRulesCubit(
                                  member: lock ? _currentMember(c) : null,
                                  watchClinicRulesUsecase: getIt(),
                                  saveClinicRulesUsecase: getIt(),
                                )..start(),
                              ),
                          ],
                          child: const ClinicSettingsScreen(),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'messages',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_canMessages(c)) {
                          return denied(c);
                        }
                        final CurrentMember? member = lock ? _currentMember(c) : null;
                        return BlocProvider<MessagesSettingsCubit>(
                          create: (_) => MessagesSettingsCubit(
                            member: member,
                            watchConnectionUsecase: getIt(),
                            watchNoticesUsecase: getIt(),
                            saveLimitsUsecase: getIt(),
                            setNoticesUsecase: getIt(),
                            sendTestUsecase: getIt(),
                            refreshHealthUsecase: getIt(),
                            watchMetaUsecase: getIt(),
                            connectMetaUsecase: getIt(),
                          )..start(),
                          child: const MessagesSettingsScreen(),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'devices',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.devicesManage)) {
                          return denied(c);
                        }
                        return BlocProvider<DevicesCubit>(
                          create: (_) => DevicesCubit(
                            listUsecase: getIt(),
                            renameUsecase: getIt(),
                            removeUsecase: getIt(),
                          )..load(),
                          child: DevicesScreen(
                            thisDeviceId: _thisDeviceId(),
                            now: () => getIt<ClockService>().now(),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'roles',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.rolesEdit)) {
                          return denied(c);
                        }
                        return BlocProvider<RolesCubit>(
                          create: (_) => RolesCubit(watch: getIt(), copy: getIt(), delete: getIt()),
                          child: const RolesScreen(),
                        );
                      },
                    ),
                  ),
                  routes: <RouteBase>[
                    GoRoute(
                      path: ':id',
                      pageBuilder: (_, GoRouterState s) => _page(
                        s,
                        SessionBuilder(
                          builder: (BuildContext c) {
                            if (lock && !_can(c, Permission.rolesEdit)) {
                              return denied(c);
                            }
                            return RoleEditorPage(
                              key: ValueKey<String>(s.pathParameters['id']!),
                              roleId: s.pathParameters['id']!,
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'audit',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.adminViewAuditLog)) {
                          return denied(c);
                        }
                        return BlocProvider<AuditCubit>(
                          create: (_) => AuditCubit(watch: getIt(), members: getIt())..start(),
                          child: const AuditScreen(),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'booking',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.bookingSettings)) {
                          return denied(c);
                        }
                        return BlocProvider<BookingPoliciesCubit>(
                          create: (_) => BookingPoliciesCubit(
                            repo: getIt<PolicyRepository>(),
                            db: getIt(),
                            branchScope: _currentMember(c)?.limits.branches.ids,
                            presets: getIt.isRegistered<OnlinePresetRemote>()
                                ? getIt<OnlinePresetRemote>()
                                : null,
                          ),
                          child: BookingPoliciesScreen(
                            canOnline: lock && _can(c, Permission.bookingOnlineSettings),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'policy',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.settingsClinic)) {
                          return denied(c);
                        }
                        return BlocProvider<ApprovalPolicyCubit>(
                          create: (_) => ApprovalPolicyCubit(
                            member: lock ? _currentMember(c) : null,
                            watchRules: getIt(),
                            saveRules: getIt(),
                          ),
                          child: const ApprovalPolicyScreen(),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'patient-rules',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.settingsClinic)) {
                          return denied(c);
                        }
                        return BlocProvider<ClinicRulesCubit>(
                          create: (_) => ClinicRulesCubit(
                            member: lock ? _currentMember(c) : null,
                            watchClinicRulesUsecase: getIt(),
                            saveClinicRulesUsecase: getIt(),
                          )..start(),
                          child: const PatientRulesPage(),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'payers',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.settingsClinic)) {
                          return denied(c);
                        }
                        return BlocProvider<PayersAdminCubit>(
                          create: (_) => PayersAdminCubit(
                            watchAllPayersUsecase: getIt(),
                            savePayerUsecase: getIt(),
                            payerUseUsecase: getIt(),
                          )..watch(),
                          child: const PayersPage(),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'tags',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if ((lock && !_can(c, Permission.tagsManage)) ||
                            !getIt.isRegistered<WatchTagCatalogueUsecase>()) {
                          return denied(c);
                        }
                        return BlocProvider<TagsSettingsCubit>(
                          create: (_) => TagsSettingsCubit(
                            member: lock ? _currentMember(c) : null,
                            watchTagCatalogueUsecase: getIt(),
                            saveTagUsecase: getIt(),
                            setTagArchivedUsecase: getIt(),
                            loadTagSpecialtiesUsecase: getIt(),
                          )..start(),
                          child: const TagsSettingsScreen(),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'temperature',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if ((lock && !_can(c, Permission.tagsManage)) ||
                            !getIt.isRegistered<WatchEngagementSettingsUsecase>()) {
                          return denied(c);
                        }
                        return BlocProvider<TemperatureSettingsCubit>(
                          create: (_) => TemperatureSettingsCubit(
                            canEdit: !lock || _can(c, Permission.tagsManage),
                            watchUsecase: getIt(),
                            previewUsecase: getIt(),
                            saveUsecase: getIt(),
                            watchAiUsecase: getIt(),
                            saveAiUsecase: getIt(),
                          )..start(),
                          child: const TemperatureSettingsScreen(),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'guided-steps',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    Builder(
                      // Everyone may look; only `settings.clinic` may change it (specs/013 US6).
                      builder: (BuildContext c) => BlocProvider<GuidedStepsSettingsCubit>(
                        create: (_) => GuidedStepsSettingsCubit(
                          member: lock ? _currentMember(c) : null,
                          loadFlowsUsecase: getIt(),
                          watchGuideSettingsUsecase: getIt(),
                          saveClinicRulesUsecase: getIt(),
                        )..start(),
                        child: GuidedStepsSettingsScreen(
                          canEdit: !lock || _can(c, Permission.settingsClinic),
                        ),
                      ),
                    ),
                  ),
                ),
                GoRoute(
                  path: 'money',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.settingsClinic)) {
                          return denied(c);
                        }
                        return BlocProvider<MoneySettingsCubit>(
                          create: (_) => MoneySettingsCubit(
                            member: lock ? _currentMember(c) : null,
                            watchMoney: getIt(),
                            watchRules: getIt(),
                            watchMethods: getIt(),
                            watchRoles: getIt(),
                            saveRules: getIt(),
                            saveMethod: getIt(),
                            reorderMethods: getIt(),
                            saveRole: getIt(),
                            watchCash: getIt(),
                            watchAccounts: getIt(),
                            saveAccount: getIt(),
                            uploadLogoUsecase: getIt(),
                            setDestination: getIt(),
                          ),
                          child: const MoneySettingsScreen(),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'expenses',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    Builder(
                      builder: (BuildContext c) {
                        if (lock && !_canExpenses(c)) {
                          return denied(
                            c,
                            roles: const <PageFor>[PageFor.owner, PageFor.accountant],
                          );
                        }
                        final CurrentMember? m = lock ? _currentMember(c) : null;
                        return BlocProvider<ExpenseSettingsCubit>(
                          create: (_) => ExpenseSettingsCubit(
                            member: m,
                            branchId: getIt<CurrentIdentity>().branchId,
                            now: () => getIt<ClockService>().now().toLocal(),
                            watchCategories: getIt(),
                            saveCategoryUsecase: getIt(),
                            reorderUsecase: getIt(),
                            watchTemplates: getIt(),
                            watchRecorded: getIt(),
                            saveTemplateUsecase: getIt(),
                            watchAccounts: getIt(),
                            watchRecordVat: getIt(),
                            watchRules: getIt(),
                            saveRules: getIt(),
                          )..start(),
                          child: ExpenseSettingsScreen(
                            canManage: !lock || _can(c, Permission.expensesManage),
                            canManageCategories: !lock || _can(c, Permission.expensesCategories),
                            canEditClinic: !lock || _can(c, Permission.settingsClinic),
                            now: () => getIt<ClockService>().now().toLocal(),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'review',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_canSeeReview(c)) {
                          return denied(c);
                        }
                        return FutureBuilder<String>(
                          future: getIt<LoadClinicCurrencyUsecase>()(
                            params: const NoParams(),
                          ).then((Either<Failure, String> r) => r.getOrElse(() => 'EGP')),
                          builder: (BuildContext c, AsyncSnapshot<String> snap) {
                            if (!snap.hasData) {
                              return const SizedBox.shrink();
                            }
                            return BlocProvider<ReviewCubit>(
                              create: (_) => ReviewCubit(
                                member: lock ? _currentMember(c) : null,
                                watchFlags: getIt(),
                                decide: getIt(),
                                currency: snap.data!,
                                canDecide: !lock || _can(c, Permission.billingReview),
                              ),
                              child: const ReviewScreen(),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'licence',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    Builder(
                      builder: (BuildContext c) {
                        final bool details = !lock || _can(c, Permission.settingsClinic);
                        return BlocProvider<LicencePageCubit>(
                          create: (_) => LicencePageCubit(watchHistory: getIt())..watch(),
                          child: LicencePage(canSeeDetails: details),
                        );
                      },
                    ),
                  ),
                ),
                // specs/028: the AI agent (read by inbox.view, changed by settings.clinic), the Meta channels
                // (settings.clinic) and the comments page (inbox.view; replies need inbox.reply).
                GoRoute(
                  path: 'ai-agent',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_canMessages(c)) {
                          return denied(c);
                        }
                        return BlocProvider<AiAgentCubit>(
                          create: (_) => AiAgentCubit(
                            remote: AiAgentRemote(pool: getIt(), identity: getIt()),
                            canEdit: !lock || _can(c, Permission.settingsClinic),
                          )..load(),
                          child: AiAgentScreen(onBack: () => c.go(AppRoutes.settings)),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'channels',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_can(c, Permission.settingsClinic)) {
                          return denied(c);
                        }
                        return BlocProvider<ChannelsCubit>(
                          create: (_) => ChannelsCubit(
                            remote: AiAgentRemote(pool: getIt(), identity: getIt()),
                            openUrl: (Uri u) => launchUrl(u, mode: LaunchMode.externalApplication),
                            canEdit: true,
                          )..load(),
                          child: ChannelsScreen(onBack: () => c.go(AppRoutes.settings)),
                        );
                      },
                    ),
                  ),
                ),
                GoRoute(
                  path: 'comments',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    SessionBuilder(
                      builder: (BuildContext c) {
                        if (lock && !_canMessages(c)) {
                          return denied(c);
                        }
                        return BlocProvider<CommentsCubit>(
                          create: (_) => CommentsCubit(
                            remote: AiAgentRemote(pool: getIt(), identity: getIt()),
                            canReply: !lock || _can(c, Permission.inboxReply),
                            canEditRules: !lock || _can(c, Permission.settingsClinic),
                          )..load(),
                          child: CommentsScreen(onBack: () => c.go(AppRoutes.settings)),
                        );
                      },
                    ),
                  ),
                ),
                // Help and support: every signed-in member (the Synapse team's public contact details).
                GoRoute(
                  path: 'support',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    Builder(
                      builder: (BuildContext c) => BlocProvider<SupportCubit>(
                        create: (_) =>
                            SupportCubit(watchSupportUsecase: getIt(), openSupportUsecase: getIt())
                              ..watch(),
                        child: SupportScreen(onBack: () => c.go(AppRoutes.settings)),
                      ),
                    ),
                  ),
                ),
                GoRoute(
                  path: 'this-pc',
                  pageBuilder: (_, GoRouterState s) => _page(
                    s,
                    MultiBlocProvider(
                      providers: <SingleChildWidget>[
                        BlocProvider<RegistrationCubit>(
                          create: (_) =>
                              RegistrationCubit(watchRegistrationUsecase: getIt())..watch(),
                        ),
                        if (lock)
                          BlocProvider<SignOutCubit>(
                            create: (BuildContext c) =>
                                SignOutCubit(signOutUsecase: getIt(), memberId: _memberId(c)),
                          ),
                      ],
                      child: ThisPcScreen(showSignOut: lock),
                    ),
                  ),
                ),
                // How names are said by this PC's announcer (TtsCubit is app-wide).
                GoRoute(
                  path: 'pronunciation',
                  pageBuilder: (BuildContext c, GoRouterState s) =>
                      _page(s, PronunciationScreen(canEdit: _can(c, Permission.ttsWords))),
                ),
              ],
            ),
            GoRoute(
              path: AppRoutes.myPanel,
              pageBuilder: (_, GoRouterState s) => _page(
                s,
                Builder(
                  builder: (BuildContext c) {
                    if (!lock) {
                      return const SizedBox.shrink();
                    }
                    final String memberId = _memberId(c);
                    return MultiBlocProvider(
                      providers: <SingleChildWidget>[
                        BlocProvider<MyPanelCubit>(
                          create: (_) => MyPanelCubit(
                            memberId: memberId,
                            watchProfileUsecase: getIt(),
                            setMyGenderUsecase: getIt(),
                            onGenderSaved: (String id, MemberGender g) =>
                                getIt<MemberLanguage>().setOwnGender(id, g),
                          )..watch(),
                        ),
                        BlocProvider<SignOutCubit>(
                          create: (_) => SignOutCubit(signOutUsecase: getIt(), memberId: memberId),
                        ),
                      ],
                      child: MyPanelScreen(
                        registration: registration,
                        showSignOut: true,
                        onSwitchUser: () => switchUser(c),
                        onChangePin: () => showChangePinSheet(
                          c,
                          createCubit: () =>
                              ChangePinCubit(setPinUsecase: getIt(), memberId: memberId),
                        ),
                        onChangePassword: () => showChangePasswordSheet(
                          c,
                          createCubit: () => ChangePasswordCubit(
                            changeOwnPasswordUsecase: getIt(),
                            memberId: memberId,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.syncAttention,
              pageBuilder: (_, GoRouterState s) => _page(
                s,
                BlocProvider<SyncIssuesCubit>(
                  create: (BuildContext c) => SyncIssuesCubit(
                    watchSyncIssuesUsecase: getIt(),
                    dismissUsecase: getIt<DismissSyncIssuesUsecase>(),
                    // Without the lock layer (development, plain tests) nobody is signed in.
                    memberId: lock ? _memberId(c) : '',
                  )..watch(),
                  child: Builder(
                    builder: (BuildContext c) {
                      final SessionState? session = lock ? c.read<SessionBloc>().state : null;
                      final bool canDiscard =
                          session is SessionUnlocked && session.member.can(Permission.syncDiscard);
                      return NeedsAttentionScreen(
                        canDiscard: canDiscard,
                        createAction: (List<String> issueIds) => IssueActionCubit(
                          retryUsecase: getIt(),
                          discardUsecase: getIt(),
                          dismissUsecase: getIt<DismissSyncIssuesUsecase>(),
                          issueIds: issueIds,
                          memberId: lock ? _memberId(c) : '',
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.gallery,
              // Readiness F2: development builds only (debug, or SYNAPSE_DEV_TOOLS=true).
              redirect: (_, _) => DevTools.enabled ? null : AppRoutes.root,
              pageBuilder: (_, GoRouterState s) {
                return _page(
                  s,
                  BlocProvider<SampleDataCubit>(
                    create: (_) => SampleDataCubit(
                      loadUsecase: getIt(),
                      clearUsecase: getIt(),
                      fillUsecase: getIt.isRegistered<FillTestClinicUsecase>() ? getIt() : null,
                    ),
                    child: const GalleryScreen(),
                  ),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.speechTest,
              redirect: (_, _) => DevTools.enabled ? null : AppRoutes.root,
              pageBuilder: (_, GoRouterState s) => _page(s, const SpeechTestScreen()),
            ),
            // Doctors (specs/003 T091-T094): the list, and one doctor's profile.
            GoRoute(
              path: AppRoutes.doctors,
              pageBuilder: (_, GoRouterState s) => _page(
                s,
                Builder(
                  builder: (BuildContext c) => BlocProvider<DepartmentsCubit>(
                    create: (_) => DepartmentsCubit(watchUsecase: getIt())..watch(),
                    child: BlocProvider<DoctorsListCubit>(
                      create: (_) => DoctorsListCubit(watchUsecase: getIt())..watch(),
                      child: DoctorsScreen(actions: _doctorActions(c, lock)),
                    ),
                  ),
                ),
              ),
            ),
            // A doctor's pay arrangement (specs/015 T020): the owner or doctors.manage edit it.
            GoRoute(
              path: AppRoutes.doctorPay,
              pageBuilder: (_, GoRouterState s) => _page(
                s,
                Builder(
                  builder: (BuildContext c) => PayPlanPage(
                    doctorId: s.pathParameters['id'] ?? '',
                    canEdit: !lock || _can(c, Permission.doctorsManage),
                  ),
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.doctorAbsence,
              pageBuilder: (_, GoRouterState s) => _page(
                s,
                Builder(
                  builder: (BuildContext c) => BlocProvider<AbsenceCubit>(
                    create: (_) => AbsenceCubit(
                      actions: _absenceActions(c, lock),
                      absenceId: s.pathParameters['id'] ?? '',
                    )..watch(),
                    child: AbsenceScreen(openCalls: s.uri.queryParameters['calls'] == '1'),
                  ),
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.doctorProfile,
              pageBuilder: (_, GoRouterState s) {
                final String id = s.pathParameters['id'] ?? '';
                return _page(
                  s,
                  Builder(
                    builder: (BuildContext c) => BlocProvider<DepartmentsCubit>(
                      create: (_) => DepartmentsCubit(watchUsecase: getIt())..watch(),
                      child: BlocProvider<DoctorProfileCubit>(
                        create: (_) => DoctorProfileCubit(
                          watchDoctorUsecase: getIt(),
                          watchOfferedUsecase: getIt(),
                          watchServicesUsecase: getIt(),
                          watchCurrencyUsecase: getIt(),
                          watchOwnPricesUsecase: getIt(),
                        )..watch(id),
                        child: DoctorProfileScreen(
                          doctorId: id,
                          actions: _doctorActions(c, lock),
                          openHours: s.uri.queryParameters['tab'] == 'hours',
                          branchId: getIt<CurrentIdentity>().branchId,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            GoRoute(
              path: AppRoutes.setup,
              pageBuilder: (BuildContext c, GoRouterState s) => _page(
                s,
                Builder(
                  builder: (BuildContext c) {
                    final SetupAccess access = _setupAccess(c, lock);
                    return MultiBlocProvider(
                      providers: <SingleChildWidget>[
                        BlocProvider<SetupCubit>(
                          create: (_) => SetupCubit(
                            watchUsecase: getIt(),
                            dismissUsecase: getIt(),
                            setPageUsecase: getIt(),
                            acceptUsecase: getIt(),
                            finishUsecase: getIt(),
                            setKindUsecase: getIt(),
                          )..watch(),
                        ),
                        // The guide's own pages save through the same cubits as the settings screens.
                        if (access.clinic && getIt.isRegistered<SaveClinicRulesUsecase>())
                          BlocProvider<ClinicRulesCubit>(
                            create: (_) => ClinicRulesCubit(
                              member: lock ? _currentMember(c) : null,
                              watchClinicRulesUsecase: getIt(),
                              saveClinicRulesUsecase: getIt(),
                            )..start(),
                          ),
                        if (access.clinic && getIt.isRegistered<SaveClinicRulesUsecase>())
                          BlocProvider<MoneySettingsCubit>(
                            create: (_) => MoneySettingsCubit(
                              member: lock ? _currentMember(c) : null,
                              watchMoney: getIt(),
                              watchRules: getIt(),
                              watchMethods: getIt(),
                              watchRoles: getIt(),
                              saveRules: getIt(),
                              saveMethod: getIt(),
                              reorderMethods: getIt(),
                              saveRole: getIt(),
                              watchCash: getIt(),
                              watchAccounts: getIt(),
                              saveAccount: getIt(),
                              uploadLogoUsecase: getIt(),
                              setDestination: getIt(),
                            ),
                          ),
                        if (access.booking && getIt.isRegistered<PolicyRepository>())
                          BlocProvider<BookingPoliciesCubit>(
                            create: (_) => BookingPoliciesCubit(
                              repo: getIt<PolicyRepository>(),
                              db: getIt(),
                              branchScope: _currentMember(c)?.limits.branches.ids,
                            ),
                          ),
                      ],
                      child: SetupScreen(
                        access: access,
                        initialPage: SetupPage.byName(s.uri.queryParameters['page']),
                      ),
                    );
                  },
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.calendar,
              pageBuilder: (BuildContext c, GoRouterState s) => _page(
                s,
                BlocProvider<CalendarCubit>(
                  create: (_) => _calendarCubit(c, lock)..start(),
                  child: CalendarScreen(
                    canManage: lock && _can(c, Permission.appointmentsManage),
                    openConflictOf: (BuildContext ctx, String id) =>
                        _openConflictOfAppointment(ctx, id, lock),
                  ),
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.queue,
              pageBuilder: (BuildContext c, GoRouterState s) => _page(
                s,
                BlocProvider<QueueCubit>(
                  // `?doctor=<id>` (from a Desk card) opens that doctor's line.
                  create: (_) {
                    final QueueCubit q = _queueCubit(c, lock)..start();
                    // An assistant (or a doctor) opens the line of their own doctor (specs/031 W-06).
                    final String doctor =
                        s.uri.queryParameters['doctor'] ?? _currentMember(c)?.roomDoctorId ?? '';
                    if (doctor.isNotEmpty) {
                      q.chooseDoctor(doctor);
                    }
                    return q;
                  },
                  child: QueueScreen(
                    canManage: lock && _can(c, Permission.queueManage),
                    completeBeforeArrival: (BuildContext ctx, String contactId) async {
                      PatientEntity? p;
                      await for (final Either<Failure, PatientEntity> r
                          in getIt<WatchPatientUsecase>()(params: contactId)) {
                        p = r.fold((_) => null, (PatientEntity x) => x);
                        break;
                      }
                      if (p == null || !p.needsCompletion || !ctx.mounted) {
                        return true;
                      }
                      return showCompleteOnArrival(ctx, patient: p, clock: getIt());
                    },
                    initialTab: (s.uri.queryParameters['doctor'] ?? '').isEmpty
                        ? QueueTab.arrivals
                        : QueueTab.queue,
                  ),
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.readOnly,
              pageBuilder: (_, GoRouterState s) => _page(s, const ReadOnlyPage()),
            ),
            ...moneyRoutes(lock: lock, page: _page, member: _currentMember),
            ...automationRoutes(lock: lock, page: _page, can: _can, member: _currentMember),
            ...adsRoutes(lock: lock, page: _page, can: _can),
            ...inboxRoutes(
              lock: lock,
              // `/inbox` and `/inbox/<id>` are one page, so the list stays while conversations open.
              page: (GoRouterState s, Widget child) =>
                  _page(s, child, key: const ValueKey<String>('inbox')),
              can: _can,
              book: (BuildContext c, InboxPerson p) => unawaited(
                openBookSheet(
                  c,
                  patient: PatientSummaryEntity(
                    id: p.contactId,
                    code: p.code ?? '',
                    fullName: p.name,
                    phone: p.phone,
                    updatedAt: getIt<ClockService>().now(),
                  ),
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.comingSoon,
              pageBuilder: (_, GoRouterState s) {
                final String section = s.pathParameters['section'] ?? '';
                if (!AppRoutes.soonSections.contains(section)) {
                  return _page(s, const NotFoundScreen());
                }
                return _page(s, ComingSoonScreen(section: section));
              },
            ),
          ],
        ),
      ],
      errorPageBuilder: (BuildContext context, GoRouterState state) {
        return _page(
          state,
          AppScaffoldShell(
            location: state.uri.path,
            child: NotFoundScreen(
              // An unknown address under /reports/ falls back to the Reports hub (QA2 F54).
              inReports: NotFoundScreen.isReportsPath(state.uri.path),
            ),
          ),
        );
      },
    );
  }

  /// The profile's "Came from" and "Journeys" (specs/016 US2), and its temperature, WhatsApp
  /// state and "Do not message" (US4), when the growth part is set up; "Share with Meta" (specs/023)
  /// for `reports.money_ads`.
  static Widget _patientGrowth({
    required String contactId,
    required bool lock,
    required Widget child,
  }) {
    final PatientsFactory f = patientsFactory();
    final CameFromCubit Function()? cameFrom = f.createCameFromCubit;
    final JourneysCubit Function()? journeys = f.createJourneysCubit;
    final bool reach =
        getIt.isRegistered<WatchInboxPersonUsecase>() && getIt.isRegistered<SetWaStateUsecase>();
    final Widget shared = _patientAdsShare(contactId, lock: lock, child: child);
    if (cameFrom == null || journeys == null) {
      return shared;
    }
    return MultiBlocProvider(
      providers: <SingleChildWidget>[
        BlocProvider<CameFromCubit>(create: (_) => cameFrom()),
        BlocProvider<JourneysCubit>(create: (_) => journeys()),
        if (reach)
          BlocProvider<PatientReachCubit>(
            create: (_) => PatientReachCubit(
              watchInboxPersonUsecase: getIt(),
              setDoNotMessageUsecase: getIt(),
              setWaStateUsecase: getIt(),
            ),
          ),
      ],
      child: shared,
    );
  }

  /// The profile's "Share with Meta" (specs/023 US1): only for members who hold `reports.money_ads`.
  static Widget _patientAdsShare(String contactId, {required bool lock, required Widget child}) {
    if (!getIt.isRegistered<WatchAdsShareUsecase>()) {
      return child;
    }
    return Builder(
      builder: (BuildContext c) => !lock || _can(c, Permission.reportsMoneyAds)
          ? BlocProvider<PatientAdsShareCubit>(
              create: (_) => PatientAdsShareCubit(
                contactId: contactId,
                watchUsecase: getIt(),
                setUsecase: getIt(),
              )..start(),
              child: child,
            )
          : child,
    );
  }

  /// The profile's "Flows" section (specs/017 T026): runs for `automation.view`, else the count.
  static Widget _patientFlows(String contactId, {required bool lock, required Widget child}) {
    if (!getIt.isRegistered<WatchPersonFlowsUsecase>()) {
      return child;
    }
    return Builder(
      builder: (BuildContext c) => BlocProvider<PatientFlowsCubit>(
        create: (_) => PatientFlowsCubit(
          contactId: contactId,
          canView: !lock || _can(c, Permission.automationView),
          canEnter: !lock || _can(c, Permission.automationManage) || _can(c, Permission.inboxReply),
          canStop:
              !lock || _can(c, Permission.automationManage) || _can(c, Permission.patientsEdit),
          watchPersonFlowsUsecase: getIt(),
          watchOnlineUsecase: getIt(),
          activeFlowsUsecase: getIt(),
          enterFlowUsecase: getIt(),
          stopFlowRunUsecase: getIt(),
        )..start(),
        child: child,
      ),
    );
  }

  /// The profile's "Messages" section, for members who see the Inbox (specs/016 T028).
  static Widget _patientMessages(
    String contactId, {
    required bool Function(BuildContext c) show,
    required bool Function(BuildContext c) reply,
    required Widget child,
  }) {
    if (!getIt.isRegistered<WatchPersonMessagesUsecase>()) {
      return child;
    }
    return Builder(
      builder: (BuildContext c) => !show(c)
          ? child
          : BlocProvider<PatientMessagesCubit>(
              create: (_) => PatientMessagesCubit(
                watchPersonMessagesUsecase: getIt(),
                watchPersonConversationUsecase: getIt(),
                // specs/016 T048: "Send by hand" for who may reply.
                manual: reply(c)
                    ? PatientManualActions(
                        watchManualLeft: getIt(),
                        startManual: getIt(),
                        openWhatsapp: getIt(),
                        finishManual: getIt(),
                        takeManualNote: getIt.isRegistered<TakeManualNoteUsecase>()
                            ? getIt()
                            : null,
                      )
                    : null,
              )..watch(contactId),
              child: child,
            ),
    );
  }

  /// "To review": `billing.review` decides; the others who take money read their own entries (QA fix B, F24).
  static bool _canSeeReview(BuildContext c) =>
      _can(c, Permission.billingReview) ||
      _can(c, Permission.billingCollect) ||
      _can(c, Permission.cashManage) ||
      _can(c, Permission.expensesRecord) ||
      _can(c, Permission.doctorsPay);

  static ReviewOpenCount? _reviewCount;

  /// The rail badge of Settings (QA fix B, F31): the "To review" entries still open, for members who decide them.
  static ValueListenable<int>? _reviewOpen() {
    if (!getIt.isRegistered<WatchReviewFlagsUsecase>()) {
      return null;
    }
    return _reviewCount ??= ReviewOpenCount(getIt<WatchReviewFlagsUsecase>());
  }

  static OpenConflictsCount? _conflicts;
  static InboxWaitingCount? _waiting;

  static FlowProblemCount? _flowProblems;

  /// The rail badge of Automation (specs/017 T021): flows that need attention.
  static ValueListenable<int>? _automationProblems() {
    if (!getIt.isRegistered<WatchFlowProblemCountUsecase>()) {
      return null;
    }
    return _flowProblems ??= FlowProblemCount(getIt<WatchFlowProblemCountUsecase>());
  }

  static ValueListenable<int>? _inboxWaiting() {
    if (!getIt.isRegistered<WatchWaitingCountUsecase>()) {
      return null;
    }
    return _waiting ??= InboxWaitingCount(getIt<WatchWaitingCountUsecase>());
  }

  /// "Please update" when this version is below the lowest allowed one (online: blocks; offline:
  /// a banner, so the desk keeps working).
  static Widget _updateGate(Widget child) {
    if (!getIt.isRegistered<AppConfigWatcher>() || !getIt.isRegistered<AppDatabase>()) {
      return child;
    }
    // The watch is opened by the mounted gate, never here: this widget is reused when the shell
    // above it changes shape, and a stream made here would then be listened to twice.
    return AppWatchBuilder<bool>(
      watch: () => getIt<AppDatabase>().watchConnection().map((ConnectionStatus s) => s.connected),
      builder: (BuildContext context, AsyncSnapshot<bool> online) => UpdateGate(
        config: getIt<AppConfigWatcher>(),
        appVersion: AppEnv.appVersion,
        online: online.data ?? false,
        child: child,
      ),
    );
  }

  static ValueListenable<int>? _openConflicts() {
    if (!getIt.isRegistered<AppDatabase>()) {
      return null;
    }
    return _conflicts ??= OpenConflictsCount(
      getIt<AppDatabase>(),
      getIt<CurrentIdentity>().branchId,
    );
  }

  /// The once-a-day "licence is ending" reminder, after a member unlocks (needs a session).
  /// The member's Help switch for the signed-in session (specs/013 US5).
  static Widget _helpScope(BuildContext context, {required bool lock, required Widget child}) {
    if (!lock || !getIt.isRegistered<WatchHelpUsecase>()) {
      return child;
    }
    return BlocSelector<SessionBloc, SessionState, String>(
      selector: (SessionState s) => s is SessionUnlocked ? s.member.memberId : '',
      builder: (BuildContext _, String memberId) => HelpScope(
        memberId: memberId,
        create: () => HelpCubit(
          watchHelpUsecase: getIt(),
          setHelpUsecase: getIt(),
          noteHelpDayUsecase: getIt(),
          helpNoteShownUsecase: getIt(),
          helpMode: getIt<HelpMode>(),
        ),
        child: child,
      ),
    );
  }

  static Widget _graceReminder({required bool lock, required Widget child}) {
    if (!lock || !getIt.isRegistered<CheckReminder>()) {
      return child;
    }
    return GraceReminderListener(
      check: getIt<CheckReminder>(),
      mark: getIt<MarkReminded>(),
      today: () => ClinicDay.of(
        getIt<TrustedClock>().now(),
        ClinicTime.clinicZone,
        getIt<ClinicRulesWatcher>().current.dayChangeHour,
      ),
      child: child,
    );
  }

  static String? _userName(BuildContext context) {
    final SessionState s = context.watch<SessionBloc>().state;
    return s is SessionUnlocked ? s.member.displayName : null;
  }

  /// Opens the conflict sheet for [conflict] (specs/010 US6).
  static Future<void> _openConflict(BuildContext ctx, BookingConflict conflict, bool lock) async {
    final List<Reason> reasons = (await getIt<WatchClinicRulesUsecase>()(
      params: const NoParams(),
    ).first).fold((_) => const <Reason>[], (ClinicRules r) => r.cancelReasons);
    if (!ctx.mounted) {
      return;
    }
    final ConflictCubit cubit = ConflictCubit(
      conflict: conflict,
      member: lock ? _currentMember(ctx) : null,
      repo: getIt(),
      cancelUsecase: getIt(),
    );
    await cubit.load();
    if (!ctx.mounted) {
      await cubit.close();
      return;
    }
    await showConflictSheet(ctx, cubit: cubit, cancelReasons: reasons);
    await cubit.close();
  }

  /// The open conflict of one appointment, if any, opened in the sheet.
  static Future<bool> _openConflictOfAppointment(
    BuildContext ctx,
    String appointmentId,
    bool lock,
  ) async {
    final List<BookingConflict> list = await getIt<ConflictsRepository>()
        .watchForAppointment(appointmentId)
        .first;
    if (list.isEmpty || !ctx.mounted) {
      return false;
    }
    await _openConflict(ctx, list.first, lock);
    return true;
  }

  static CalendarCubit _calendarCubit(BuildContext context, bool lock) => CalendarCubit(
    branchId: getIt<CurrentIdentity>().branchId,
    member: lock ? _currentMember(context) : null,
    clock: getIt(),
    watchClinicRulesUsecase: getIt(),
    watchDoctorsUsecase: getIt(),
    watchDayCalendarUsecase: getIt(),
    watchDoctorWeekUsecase: getIt(),
    watchConfirmListUsecase: getIt(),
    watchBookingSettingsUsecase: getIt(),
    watchFreeTimesUsecase: getIt(),
    watchDoctorHoursUsecase: getIt(),
    rescheduleUsecase: getIt(),
    cancelUsecase: getIt(),
    markNoShowUsecase: getIt(),
    recordConfirmCallUsecase: getIt(),
    arriveUsecase: getIt(),
    answerRequestUsecase: getIt.isRegistered<AnswerRequestUsecase>() ? getIt() : null,
  );

  static QueueCubit _queueCubit(BuildContext context, bool lock) => QueueCubit(
    branchId: getIt<CurrentIdentity>().branchId,
    member: lock ? _currentMember(context) : null,
    clock: getIt(),
    watchClinicRulesUsecase: getIt(),
    watchArrivalsUsecase: getIt(),
    watchQueueUsecase: getIt(),
    watchQueueMovesUsecase: getIt(),
    watchDoctorsUsecase: getIt(),
    policy: getIt(),
    reconcileTicketsUsecase: getIt(),
    arriveUsecase: getIt(),
    undoArrivalUsecase: getIt(),
    callNextUsecase: getIt(),
    setTicketStageUsecase: getIt(),
    moveTicketUsecase: getIt(),
    setUrgentUsecase: getIt(),
    roomStepUsecase: getIt(),
    undoRoomUsecase: getIt(),
    watchDayBoardUsecase: getIt(),
    notHereUsecase: getIt(),
    lastStepUsecase: getIt(),
    undoLastStepUsecase: getIt(),
    undoLast: lock ? _undoLast : null,
  );

  static BookCubit _bookCubit(BuildContext context, bool lock) => BookCubit(
    watchPatientsUsecase: getIt(),
    watchServicesUsecase: getIt(),
    watchDoctorsUsecase: getIt(),
    watchAllServiceRulesUsecase: getIt(),
    watchBranchesUsecase: getIt(),
    watchClinicRulesUsecase: getIt(),
    watchBookingSettingsUsecase: getIt(),
    watchFreeTimesUsecase: getIt(),
    watchDayChoicesUsecase: getIt(),
    adviseVisitKindUsecase: getIt(),
    watchDepartmentsUsecase: getIt.isRegistered<WatchDepartmentsUsecase>() ? getIt() : null,
    bookAppointmentUsecase: getIt(),
    watchResolvedPolicyUsecase: getIt(),
    watchDoctorPeriodsUsecase: getIt(),
    bookPeriodUsecase: getIt(),
    watchDoctorDayUsecase: getIt(),
    watchWaitingCountsUsecase: getIt(),
    clock: getIt(),
    member: lock ? _currentMember(context) : null,
  );

  static BillingFactory _billingFactory(BuildContext context, bool lock) {
    final CurrentMember? member = lock ? _currentMember(context) : null;
    return BillingFactory(
      openCashDay: lock && _can(context, Permission.cashManage)
          ? (BuildContext ctx) async => (await showOpenDayDialog(ctx)) == OpenDayOutcome.opened
          : null,
      isCashDayOpen: () async => (await getIt<WatchOpenDayUsecase>()(
        params: const NoParams(),
      ).first).fold((Failure _) => true, (CashDayView? d) => d != null),
      drawerExpectedMinor: () async => (await getIt<WatchOpenDayUsecase>()(
        params: const NoParams(),
      ).first).fold((Failure _) => null, (CashDayView? d) => d?.expectedMinor),
      isOwner: member != null && ExpenseRules.isOwner(member),
      recordReminder: (String contactId, int owedMinor, String? appointmentId) async {
        await getIt<RecordBalanceReminderUsecase>()(
          params: (contactId: contactId, owedMinor: owedMinor, appointmentId: appointmentId),
        );
      },
      // Readiness D3: the sheet opens with visits.record (clinical, services, no invoice) or
      // billing.issue (services and the invoice); only billing.issue issues it.
      canRecord:
          lock &&
          (_can(context, Permission.visitsRecord) || _can(context, Permission.billingIssue)),
      canCollect: lock && _can(context, Permission.billingCollect),
      canVoid: lock && _can(context, Permission.billingVoid),
      cancelVisit:
          lock && _can(context, Permission.billingVoid) && getIt.isRegistered<VisitCancelService>()
          ? getIt<VisitCancelService>().cancel
          : null,
      canRefund: lock && _can(context, Permission.billingRefund),
      approvals: lock && getIt.isRegistered<ApprovalAsker>() ? getIt<ApprovalAsker>() : null,
      moneySteps: (String contactId) => PatientMoneySteps(
        key: ValueKey<String>('money_steps_$contactId'),
        create: () => PatientMoneyStepsCubit(
          contactId: contactId,
          member: member,
          watch: getIt(),
          finish: getIt(),
          drop: getIt(),
        ),
      ),
      createRecordVisitCubit: (RecordVisitArgs args, int roundMinor) => RecordVisitCubit(
        args: args,
        member: member,
        roundMinor: roundMinor,
        watchOffered: getIt(),
        watchRules: getIt(),
        loadLimit: getIt(),
        watchDiagnoses: getIt(),
        watchMethods: getIt(),
        watchBalance: getIt(),
        watchMoney: getIt(),
        resolvePrice: getIt(),
        record: getIt(),
        saveDiagnosis: getIt(),
        approvals: lock && getIt.isRegistered<ApprovalAsker>() ? getIt<ApprovalAsker>() : null,
        watchDoctors: getIt(),
        autoCharges: getIt(),
        advise: getIt(),
        today: () => ClinicTime.at(getIt<ClockService>().now(), ClinicTime.clinicZone).date,
        // specs/031 F-07: "From the plan" (the doctor's role holds the plans; others see nothing to pick).
        loadPlanSteps: getIt.isRegistered<AppDatabase>()
            ? (String contactId) => PlanVisitTicks.openSteps(getIt(), contactId)
            : null,
        // specs/031 W-11: the teeth chart only where teeth make sense.
        loadDental: getIt.isRegistered<AppDatabase>()
            ? () => DentalScope.load(getIt<AppDatabase>())
            : null,
      ),
      watchPatientDiagnoses: (String contactId) =>
          getIt<WatchPatientDiagnosesUsecase>()(params: contactId).map(
            (Either<Failure, List<PatientDiagnosis>> r) =>
                r.getOrElse(() => const <PatientDiagnosis>[]),
          ),
      loadCheckout: (String doctorId, String? appointmentId) async =>
          (await getIt<LoadCheckoutFollowUpUsecase>()(
            params: (doctorId: doctorId, appointmentId: appointmentId),
          )).fold<CheckoutFollowUp?>((_) => null, (CheckoutFollowUp v) => v),
      bookNext:
          (
            BuildContext ctx, {
            required String contactId,
            required String doctorId,
            int? followUpDays,
          }) async {
            final PatientEntity? p = (await getIt<WatchPatientUsecase>()(
              params: contactId,
            ).first).fold<PatientEntity?>((_) => null, (PatientEntity v) => v);
            if (p == null || !ctx.mounted) {
              return;
            }
            final DateTime today = ClinicTime.at(
              getIt<ClockService>().now(),
              ClinicTime.clinicZone,
            ).date;
            await openBookSheet(
              ctx,
              patient: PatientSummaryEntity(
                id: p.id,
                code: p.code,
                fullName: p.fullName,
                phone: p.phone,
                updatedAt: p.updatedAt,
                birthDate: p.birthDate,
              ),
              doctorId: doctorId,
              day: followUpDays == null ? null : today.add(Duration(days: followUpDays)),
              kind: followUpDays == null ? null : AppointmentKind.followUp,
            );
          },
      createPatientMoneyCubit: (String contactId, String currency) => PatientMoneyCubit(
        contactId: contactId,
        member: member,
        watchMoney: getIt(),
        watchMethods: getIt(),
        watchRules: getIt(),
        collectUsecase: getIt(),
        depositUsecase: getIt(),
        voidUsecase: getIt(),
        refundUsecase: getIt(),
        currency: currency,
      ),
      loadMoneySettings: () async => (await getIt<LoadMoneySettingsUsecase>()(
        params: const NoParams(),
      )).getOrElse(MoneySettings.new),
      loadCurrency: () async => (await getIt<LoadClinicCurrencyUsecase>()(
        params: const NoParams(),
      )).getOrElse(() => 'EGP'),
      loadBookedItem: (String appointmentId) async =>
          (await getIt<LoadBookedItemUsecase>()(params: appointmentId)).getOrElse(() => null),
      loadRecorded: getIt.isRegistered<LocalBillingDatasource>()
          ? getIt<LocalBillingDatasource>().recordedServices
          : null,
      printSlip: (String appointmentId) async {
        final VisitSlipEntity? slip = (await getIt<BuildVisitSlipUsecase>()(
          params: appointmentId,
        )).fold<VisitSlipEntity?>((_) => null, (VisitSlipEntity e) => e);
        if (slip == null) {
          return false;
        }
        final MoneySettings money = (await getIt<LoadMoneySettingsUsecase>()(
          params: const NoParams(),
        )).getOrElse(MoneySettings.new);
        final String lang = context.mounted ? context.locale.languageCode : 'en';
        final Uint8List bytes = await VisitSlipPdf.build(slip, language: lang, a4: money.paperA4);
        return _printOrExplain(context.mounted ? context : null, bytes, name: appointmentId);
      },
      printReceipt: (String receiptNo, {bool copy = false}) async {
        final ReceiptEntity? r = (await getIt<BuildReceiptUsecase>()(
          params: receiptNo,
        )).fold((_) => null, (ReceiptEntity e) => e);
        if (r == null) {
          return false;
        }
        final String lang = context.mounted ? context.locale.languageCode : 'en';
        final Uint8List bytes = await ReceiptPdf.build(
          r,
          language: lang,
          copy: copy,
          instalmentNote: await instalmentNoteForReceipt(receiptNo, r.currency),
        );
        return _printOrExplain(context.mounted ? context : null, bytes, name: receiptNo);
      },
    );
  }

  static DiagnosesPort _diagnosesPort(BuildContext c, bool lock) {
    final CurrentMember? member = lock ? _currentMember(c) : null;
    final String lang = c.locale.languageCode;
    return DiagnosesPort(
      watch: () => getIt<WatchAllDiagnosesUsecase>()(params: const NoParams()).map(
        (Either<Failure, List<DiagnosisItem>> r) => <DiagnosisRow>[
          for (final DiagnosisItem d in r.getOrElse(() => const <DiagnosisItem>[]))
            DiagnosisRow(
              id: d.id,
              nameAr: d.nameAr,
              nameEn: d.nameEn,
              label: d.nameFor(lang),
              isActive: d.isActive,
            ),
        ],
      ),
      save: (String? id, String ar, String en, bool active) async =>
          (await getIt<SaveDiagnosisUsecase>()(
            params: (
              member: member,
              params: SaveDiagnosisParams(id: id, nameAr: ar, nameEn: en, isActive: active),
            ),
          )).fold((Failure f) => f.messageKey, (_) => null),
    );
  }

  /// Ctrl+Z on the Desk and the Queue tab: the member's last desk action on this PC (review E item 11).
  static Future<UndoOutcome> _undoLast() =>
      QueueRoomWriter(db: getIt(), clock: getIt(), identity: getIt<CurrentIdentity>()).undoLast();

  static CashFactory _cashFactory(BuildContext context, bool lock) {
    final CurrentMember? member = lock ? _currentMember(context) : null;
    return CashFactory(
      canManage: lock && _can(context, Permission.cashManage),
      canOversee: lock && _can(context, Permission.cashOversee),
      canCashIn: lock && _can(context, Permission.cashCashIn),
      cashIn: (int amount, String source, String reason) async {
        try {
          await getIt<LocalCashDatasource>().cashIn(
            amountMinor: amount,
            source: source,
            reason: reason,
          );
          return null;
        } catch (e, trace) {
          return FailureMapper.map(e, trace).messageKey;
        }
      },
      watchUnassigned: () => getIt<LocalCashDatasource>().watchUnassigned(),
      watchCashInsToConfirm: () => getIt<LocalCashDatasource>().watchCashInsToConfirm(),
      confirmCashIn: (String id, {required bool ok}) =>
          getIt<LocalCashDatasource>().confirmCashIn(id, ok: ok),
      createCubit: () => CashDayCubit(
        member: member,
        watchOpenDay: getIt(),
        watchSettings: getIt(),
        watchAccounts: getIt(),
        previousClosingUsecase: getIt(),
        openUsecase: getIt(),
        closeUsecase: getIt(),
        closeOtherUsecase: getIt(),
        transferUsecase: getIt(),
        reverseUsecase: getIt(),
      ),
      loadCurrency: () async => (await getIt<LoadClinicCurrencyUsecase>()(
        params: const NoParams(),
      )).getOrElse(() => 'EGP'),
      watchDays: (bool allPcs) => getIt<WatchCashDaysUsecase>()(
        params: allPcs,
      ).map((Either<Failure, List<CashDayView>> r) => r.getOrElse(() => const <CashDayView>[])),
      loadDay: (String dayId) async =>
          (await getIt<LoadCashDayUsecase>()(params: dayId)).getOrElse(() => null),
      loadAccountTotals: getIt.isRegistered<LoadAccountTotalsUsecase>()
          ? () => getIt<LoadAccountTotalsUsecase>()(
              params: (member: member, params: const NoParams()),
            )
          : null,
      printClosing: (String dayId) async {
        final ClosingReport? r = (await getIt<BuildClosingReportUsecase>()(
          params: dayId,
        )).fold<ClosingReport?>((_) => null, (ClosingReport e) => e);
        if (r == null) {
          return false;
        }
        final String lang = context.mounted ? context.locale.languageCode : 'en';
        final Uint8List bytes = await ClosingPdf.build(r, language: lang);
        return _printOrExplain(context.mounted ? context : null, bytes, name: dayId);
      },
    );
  }

  /// The unlocked member, or `null` when there is no session in scope yet.
  static CurrentMember? _sessionMember(BuildContext context) {
    try {
      final SessionState s = context.read<SessionBloc>().state;
      return s is SessionUnlocked ? s.member : null;
    } catch (_) {
      return null;
    }
  }

  /// Where a room-only member must go instead of [path]; `null` when [path] is fine.
  /// A doctor or assistant may still open one patient's file from the room (history, treatment plans, the
  /// visit), and their own panel (PIN, password); the patient list and everything else stays closed.
  static String? roomOnlyRedirect(CurrentMember? member, String path) {
    if (member == null || !member.isRoomOnly || path == AppRoutes.room) {
      return null;
    }
    final bool file =
        member.can(Permission.patientsView) &&
        path.startsWith('${AppRoutes.patients}/') &&
        path != AppRoutes.patientsNew;
    if (file || path == AppRoutes.myPanel) {
      return null;
    }
    return AppRoutes.room;
  }

  /// The clinic's calendar date now.
  static DateTime _clinicToday() =>
      ClinicTime.at(getIt<ClockService>().now(), ClinicTime.clinicZone).date;

  /// The month page (specs/014 US5): `cash.oversee`, and always the owner.
  static bool _canOverseeMoney(CurrentMember? m) => m != null && m.can(Permission.cashOversee);

  /// The list's starting filter from the month page's link (`category`, `month` as `yyyy-MM`,
  /// `branch`); null opens today's expenses.
  static ({ExpenseFilter filter, ExpensePeriod period})? _expensesStart(
    Map<String, String> q,
    DateTime today,
  ) {
    final List<String> ym = (q['month'] ?? '').split('-');
    final int? y = ym.length == 2 ? int.tryParse(ym[0]) : null;
    final int? m = ym.length == 2 ? int.tryParse(ym[1]) : null;
    if (y == null || m == null || m < 1 || m > 12) {
      return null;
    }
    final bool thisMonth = y == today.year && m == today.month;
    return (
      filter: ExpenseFilter(
        fromDay: ExpenseFilter.day(DateTime(y, m)),
        toDay: ExpenseFilter.day(thisMonth ? today : DateTime(y, m + 1, 0)),
        categoryId: q['category'],
        branchId: q['branch'],
      ),
      period: thisMonth ? ExpensePeriod.month : ExpensePeriod.custom,
    );
  }

  /// Settings › Expenses is offered to whoever records, manages or oversees money (read-only
  /// without `expenses.manage`, specs/014 US2).
  static bool _canExpenses(BuildContext c) =>
      _can(c, Permission.expensesRecord) ||
      _can(c, Permission.expensesManage) ||
      _can(c, Permission.expensesCategories) ||
      _can(c, Permission.cashOversee) ||
      _can(c, Permission.settingsClinic);

  /// Settings › Messages: the connection and limits (`settings.clinic`) or my own notices (`inbox.view`).
  static bool _canMessages(BuildContext c) =>
      _can(c, Permission.settingsClinic) || _can(c, Permission.inboxView);

  /// This PC's id ('' before it is registered).
  static String _thisDeviceId() {
    try {
      return getIt<CurrentIdentity>().deviceId;
    } on Object {
      return '';
    }
  }

  static CurrentMember? _currentMember(BuildContext context) {
    final SessionState s = context.read<SessionBloc>().state;
    return s is SessionUnlocked ? s.member : null;
  }

  static DoctorActions _doctorActions(BuildContext c, bool lock) => DoctorActions(
    canManageDoctors: lock && _can(c, Permission.doctorsManage),
    canManagePrices: lock && _can(c, Permission.catalogManage),
    member: lock ? _currentMember(c) : null,
    addSpecialty: lock && _can(c, Permission.catalogManage)
        ? (BuildContext ctx) => showSpecialtyDialog(
            ctx,
            member: _currentMember(c),
            languageCode: ctx.locale.languageCode,
            currency: CurrencyCode.of(getIt<ClinicRulesWatcher>().current.currency),
            createCubit: () => ManageCatalogCubit(
              saveServiceUsecase: getIt(),
              saveDepartmentUsecase: getIt(),
              setServiceActiveUsecase: getIt(),
              setDepartmentActiveUsecase: getIt(),
              setDepartmentFollowUpUsecase: getIt(),
              setConsultPriceUsecase: getIt(),
            ),
          )
        : null,
    saveUsecase: getIt(),
    setActiveUsecase: getIt(),
    setRuleUsecase: getIt(),
    setPriceUsecase: getIt(),
    savePeriodUsecase: getIt(),
    endPeriodUsecase: getIt(),
    copyPeriodUsecase: getIt(),
    saveDatedScheduleUsecase: getIt(),
    watchSchedulesUsecase: getIt(),
    watchPeriodsUsecase: getIt(),
    watchCalendarUsecase: getIt(),
    watchBranchesUsecase: getIt(),
    watchTodayUsecase: getIt(),
    watchBranchWeekUsecase: getIt(),
    watchSyncStatusUsecase: getIt(),
    setFollowUpUsecase: getIt(),
    canBookingSettings: lock && _can(c, Permission.bookingSettings),
    canOnlineSettings: lock && _can(c, Permission.bookingOnlineSettings),
    onlinePresets: getIt.isRegistered<OnlinePresetRemote>() ? getIt<OnlinePresetRemote>() : null,
    canSeePay: lock && (_can(c, Permission.doctorsManage) || _can(c, Permission.doctorsPay)),
    policies: getIt.isRegistered<PolicyRepository>() ? getIt<PolicyRepository>() : null,
    watchChargeRules: getIt(),
    setChargeRule: getIt(),
    clinicFollowUp: () {
      final BookingSettings b = getIt<ClinicRulesWatcher>().current.booking;
      return FollowUpPolicy(
        mode: FollowUpMode.fromValue(b.followUpMode) ?? FollowUpMode.auto,
        days: b.followUpDays,
        fee: FollowUpFee.fromValue(b.followUpFee) ?? FollowUpFee.free,
        maxFree: b.followUpMaxFree,
      );
    },
    dayActions: DoctorDayActions(
      member: lock ? _currentMember(c) : null,
      canManage: lock && _can(c, Permission.appointmentsManage),
      canRecordAbsence: lock && _can(c, Permission.doctorsAbsence),
      clock: getIt(),
      watchBoard: getIt(),
      setStatus: getIt(),
      watchAffected: getIt(),
      nextPlaces: getIt(),
      apply: getIt(),
      dayChoices: getIt(),
      openCalls: getIt(),
      watchCalls: getIt(),
      recordCall: getIt(),
      setStatuses: getIt(),
      paidFor: getIt(),
      settleMoney: getIt(),
      listPrice: getIt(),
      watchDoctors: getIt(),
      approvals: lock && getIt.isRegistered<ApprovalAsker>() ? getIt<ApprovalAsker>() : null,
      saveMoneyTask: getIt(),
      finishMoneyTask: getIt(),
      absence: _absenceActions(c, lock),
    ),
  );

  /// The absence form and screen (specs/011 US1).
  static AbsenceActions _absenceActions(BuildContext c, bool lock) => AbsenceActions(
    member: lock ? _currentMember(c) : null,
    clock: getIt(),
    record: getIt(),
    watchAbsence: getIt(),
    watchAffected: getIt(),
    watchOfDoctor: getIt(),
    periods: getIt(),
    watchDoctors: getIt(),
    decide: getIt(),
    sameForAll: getIt(),
    undo: getIt(),
    substitutes: getIt(),
    nextPlaces: getIt(),
    price: getIt(),
    change: getIt(),
    end: getIt(),
    saveShift: getIt(),
    previewShift: getIt(),
    hours: getIt(),
    paidFor: getIt(),
    settleMoney: getIt(),
    calls: CallListActions(
      member: lock ? _currentMember(c) : null,
      watchCalls: getIt(),
      mark: getIt(),
      rules: getIt(),
    ),
  );

  /// What the member working now may set up; the setup guide leaves the other pages out.
  static SetupAccess _setupAccess(BuildContext context, bool lock) {
    if (!lock) {
      return const SetupAccess();
    }
    return SetupAccess(
      clinic: _can(context, Permission.settingsClinic),
      catalog: _can(context, Permission.catalogManage),
      doctors: _can(context, Permission.doctorsManage),
      booking: _can(context, Permission.bookingSettings),
      staff: _can(context, Permission.staffManage),
      book: _can(context, Permission.appointmentsManage),
    );
  }

  static bool _can(BuildContext context, Permission p) {
    final SessionState s = context.read<SessionBloc>().state;
    if (s is! SessionUnlocked || !s.member.can(p)) {
      return false;
    }
    // A read-only licence takes every write permission away (slice 008, FR-020).
    if (Permission.writes.contains(p)) {
      final LicenceCubit? licence = context.read<LicenceCubit?>();
      if (licence != null && !licence.state.canWrite) {
        return false;
      }
    }
    return true;
  }

  static String _memberId(BuildContext context) {
    final SessionState s = context.read<SessionBloc>().state;
    return s is SessionUnlocked ? s.member.memberId : '';
  }

  static RegisterPcCubit _registerPcCubit() => RegisterPcCubit(
    fetchBranchesUsecase: getIt(),
    registerDeviceUsecase: getIt(),
    hasPracticeDataUsecase: getIt(),
  );

  static PatientsFactory patientsFactory() {
    return PatientsFactory(
      nationalIdPolicy: _nationalIdPolicy,
      createNameMatchesCubit: () => NameMatchesCubit(watchPatientsUsecase: getIt()),
      heardFromOptions: () => getIt<ClinicRulesWatcher>().current.patients.heardFrom,
      createPatientCubit: () =>
          PatientCubit(registerPatientUsecase: getIt(), updatePatientUsecase: getIt()),
      createPhoneMatchesCubit: ({String? exceptPatientId}) =>
          PhoneMatchesCubit(findPatientsByPhoneUsecase: getIt(), exceptPatientId: exceptPatientId),
      createNationalIdMatchesCubit: ({String? exceptPatientId}) => NationalIdMatchesCubit(
        findPatientsByNationalIdUsecase: getIt(),
        exceptPatientId: exceptPatientId,
      ),
      createJoinFamilyCubit: () => JoinFamilyCubit(joinFamilyUsecase: getIt()),
      createSearchCubit: () => WatchPatientsCubit(watchPatientsUsecase: getIt(), limit: 6),
      createSetGuardianCubit: () => SetGuardianCubit(setGuardianUsecase: getIt()),
      createAlertsCubit: () => PatientAlertsCubit(
        addAlertUsecase: getIt(),
        editAlertUsecase: getIt(),
        removeAlertUsecase: getIt(),
        keepPregnancyUsecase: getIt(),
      ),
      createPayersCubit: () => WatchPayersCubit(watchPayersUsecase: getIt()),
      createExtrasCubit: () => ProfileExtrasCubit(
        setPayerUsecase: getIt(),
        savePayerUsecase: getIt(),
        setConsentUsecase: getIt(),
      ),
      createMergePreviewCubit: () => MergePreviewCubit(previewMergeUsecase: getIt()),
      // Leads and journeys (specs/016 US2); left out where they are not registered (tests).
      createLeadMatchCubit: getIt.isRegistered<FindLeadOnPhoneUsecase>()
          ? () => LeadMatchCubit(findLeadOnPhoneUsecase: getIt(), similarLeadsUsecase: getIt())
          : null,
      createJourneysCubit: getIt.isRegistered<WatchJourneysUsecase>()
          ? () => JourneysCubit(
              watchJourneysUsecase: getIt(),
              loadJourneySubjectsUsecase: getIt(),
              openJourneyUsecase: getIt(),
              setJourneyStageUsecase: getIt(),
            )
          : null,
      createCameFromCubit: getIt.isRegistered<WatchCameFromUsecase>()
          ? () => CameFromCubit(watchCameFromUsecase: getIt(), watchLeadLinkWaitingUsecase: getIt())
          : null,
      createLinkLeadCubit: getIt.isRegistered<LinkLeadUsecase>()
          ? () => LinkLeadCubit(linkLeadUsecase: getIt(), linkGoesNowUsecase: getIt())
          : null,
      createPersonTagsCubit: getIt.isRegistered<WatchPersonTagsUsecase>()
          ? (String contactId) => PersonTagsCubit(
              contactId: contactId,
              watchPersonTagsUsecase: getIt(),
              watchTagCatalogueUsecase: getIt(),
              tagPersonUsecase: getIt(),
              untagPersonUsecase: getIt(),
            )
          : null,
      createMergeCubit: () => MergeCubit(mergePatientsUsecase: getIt()),
      // The person model (specs/031); left out where it is not registered (tests).
      createPersonCrmCubit: getIt.isRegistered<PersonCrmRepo>()
          ? () => PersonCrmCubit(repo: getIt())
          : null,
      createPhonePeopleCubit: getIt.isRegistered<PersonCrmRepo>()
          ? () => PhonePeopleCubit(repo: getIt())
          : null,
      createDuplicatesCubit: getIt.isRegistered<PersonCrmRepo>()
          ? () => DuplicatesCubit(repo: getIt())
          : null,
      createFollowUpCubit: getIt.isRegistered<PatientFilterRepo>()
          ? () => FollowUpCubit(repo: getIt(), clock: getIt())
          : null,
      createPersonCardCubit: getIt.isRegistered<PersonCardDatasource>()
          ? () => PersonCardCubit(
              source: getIt(),
              // specs/032: instalments on the card (the rows reach only money roles' PCs).
              instalments: getIt.isRegistered<InstalmentsDatasource>()
                  ? (String id) => getIt<InstalmentsDatasource>().watchForContact(id).map((
                      List<InstalmentPlan> plans,
                    ) {
                      final InstalmentDigest d = InstalmentDigest.of(plans);
                      return (overdue: d.overdueMinor, next: d.nextAmountMinor, on: d.nextDueOn);
                    })
                  : null,
            )
          : null,
      createTreatmentPlansCubit: getIt.isRegistered<TreatmentPlansDatasource>()
          ? () => TreatmentPlansCubit(source: getIt())
          : null,
      createPatientFilesCubit: getIt.isRegistered<PatientFilesDatasource>()
          ? () => PatientFilesCubit(source: getIt())
          : null,
      // The saved filter is a convenience: without a local database (tests) it is skipped.
      createTimelineCubit: () => TimelineCubit(
        loadTimelinePageUsecase: getIt(),
        readSavedFilter: () async => getIt.isRegistered<AppDatabase>()
            ? LocalDeviceSettingsDatasource(db: getIt()).readValue(TimelineCubit.settingsKey)
            : null,
        saveFilter: (String v) async {
          if (getIt.isRegistered<AppDatabase>()) {
            await LocalDeviceSettingsDatasource(
              db: getIt(),
            ).writeValue(TimelineCubit.settingsKey, v);
          }
        },
      ),
    );
  }

  static Page<void> _page(GoRouterState state, Widget child, {LocalKey? key}) {
    return NoTransitionPage<void>(
      key: key ?? state.pageKey,
      child: _LanguageKeyed(child: child),
    );
  }
}

/// Recreates the page below it after a language switch (see [LanguageSwitcher]),
/// so const screens do not keep words from the old language.
class _LanguageKeyed extends StatelessWidget {
  const _LanguageKeyed({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: LanguageSwitcher.generation,
      builder: (BuildContext context, int generation, Widget? _) {
        return KeyedSubtree(key: ValueKey<int>(generation), child: child);
      },
    );
  }
}

/// Prints through [DocumentPrinter]; when the licence is suspended it says why instead.
Future<bool> _printOrExplain(BuildContext? context, Uint8List bytes, {required String name}) async {
  final DocumentPrinter printer = getIt<DocumentPrinter>();
  if (!printer.canPrint()) {
    if (context != null && context.mounted) {
      AppToast.show(context, message: LicenceStrings.printOff.tr(), tone: AppTone.warning);
    }
    return false;
  }
  return printer.print(bytes, name: name);
}
