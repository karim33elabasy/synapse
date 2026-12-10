import 'dart:async';
import 'dart:io' show Directory;

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/intl.dart' show Intl;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;
import 'package:synapse/core/alerts/data/alerts_repo_impl.dart';
import 'package:synapse/core/alerts/data/alerts_service.dart';
import 'package:synapse/core/alerts/domain/alerts_repo.dart';
import 'package:synapse/core/alerts/domain/alerts_usecases.dart';
import 'package:synapse/core/app_gate/data/app_gate_local_datasource.dart';
import 'package:synapse/core/app_gate/data/app_gate_remote.dart';
import 'package:synapse/core/app_gate/data/app_gate_repository_impl.dart';
import 'package:synapse/core/app_gate/data/app_updater_impl.dart';
import 'package:synapse/core/app_gate/data/install_source_probe_impl.dart';
import 'package:synapse/core/app_gate/data/lease_verifier_impl.dart';
import 'package:synapse/core/app_gate/domain/app_gate_repository.dart';
import 'package:synapse/core/app_gate/domain/app_updater.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/app_gate/domain/gate_recheck.dart';
import 'package:synapse/core/app_gate/domain/usecases/app_gate_usecases.dart';
import 'package:synapse/core/app_gate/domain/usecases/watch_app_gate.dart';
import 'package:synapse/core/app_gate/presentation/app_gate_cubit.dart';
import 'package:synapse/core/approvals/data/approvals_local.dart';
import 'package:synapse/core/approvals/data/approvals_repo_impl.dart';
import 'package:synapse/core/approvals/data/pin_lock.dart';
import 'package:synapse/core/approvals/domain/approval_rules.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/repo/approvals_repo.dart';
import 'package:synapse/core/approvals/domain/usecases/approvals_usecases.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/data/device_datasource.dart';
import 'package:synapse/core/auth/data/device_remote.dart';
import 'package:synapse/core/auth/data/device_repo_impl.dart';
import 'package:synapse/core/auth/data/idle_lock_repo_impl.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/auth/data/pin_hasher.dart';
import 'package:synapse/core/auth/data/security_events_writer.dart';
import 'package:synapse/core/auth/data/session_datasource.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/data/session_remote.dart';
import 'package:synapse/core/auth/data/session_repo_impl.dart';
import 'package:synapse/core/auth/data/team_enter_remote.dart';
import 'package:synapse/core/auth/data/team_enter_repo_impl.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/repo/device_repo.dart';
import 'package:synapse/core/auth/domain/repo/idle_lock_repo.dart';
import 'package:synapse/core/auth/domain/repo/session_repo.dart';
import 'package:synapse/core/auth/domain/repo/team_enter_repo.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/auth/domain/usecases/idle_lock_usecases.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/auth/domain/usecases/team_enter_usecases.dart';
import 'package:synapse/core/auth/manager/registration_gate.dart';
import 'package:synapse/core/clock/clock_health.dart';
import 'package:synapse/core/clock/run_waits.dart';
import 'package:synapse/core/config/app_config.dart';
import 'package:synapse/core/config/app_env.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/database_opener.dart';
import 'package:synapse/core/db/power_sync_app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/documents/document_printer.dart';
import 'package:synapse/core/documents/logo_cache.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/core/help/help_mode.dart';
import 'package:synapse/core/licence/data/licence_clock_debug.dart';
import 'package:synapse/core/licence/data/licence_local_datasource.dart';
import 'package:synapse/core/licence/data/licence_repository_impl.dart';
import 'package:synapse/core/licence/data/licence_write_guard.dart';
import 'package:synapse/core/licence/domain/licence_recheck.dart';
import 'package:synapse/core/licence/domain/licence_repository.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/licence/domain/usecases/check_reminder.dart';
import 'package:synapse/core/licence/domain/usecases/mark_reminded.dart';
import 'package:synapse/core/licence/domain/usecases/open_renewal_contact.dart';
import 'package:synapse/core/licence/domain/usecases/record_server_contact.dart';
import 'package:synapse/core/licence/domain/usecases/tick_trusted_clock.dart';
import 'package:synapse/core/licence/domain/usecases/watch_licence.dart';
import 'package:synapse/core/licence/domain/usecases/watch_licence_history.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_repo.dart';
import 'package:synapse/core/region/clinic_rules_repo_impl.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/online_preset_remote.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/region/policy_repository_impl.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/settings/data/device_settings_repo_impl.dart';
import 'package:synapse/core/settings/domain/device_settings_repo.dart';
import 'package:synapse/core/settings/domain/display_size_usecases.dart';
import 'package:synapse/core/settings/domain/effects_usecases.dart';
import 'package:synapse/core/settings/domain/theme_usecases.dart';
import 'package:synapse/core/sync/data/clinic_watch.dart';
import 'package:synapse/core/sync/data/issue_replayer.dart';
import 'package:synapse/core/sync/data/server_time_service.dart';
import 'package:synapse/core/sync/data/synapse_connector.dart';
import 'package:synapse/core/sync/data/sync_controller.dart';
import 'package:synapse/core/sync/data/sync_credentials.dart';
import 'package:synapse/core/sync/data/sync_issues_store.dart';
import 'package:synapse/core/sync/data/sync_repo_impl.dart';
import 'package:synapse/core/sync/data/upload_remote.dart';
import 'package:synapse/core/sync/domain/repo/sync_repo.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/tts/data/announcer.dart';
import 'package:synapse/core/tts/data/audio_out.dart';
import 'package:synapse/core/tts/data/engine/tts_engine_factory.dart';
import 'package:synapse/core/tts/data/model_store.dart';
import 'package:synapse/core/tts/data/tts_local_datasource.dart';
import 'package:synapse/core/tts/data/tts_repo_impl.dart';
import 'package:synapse/core/tts/domain/tts_repo.dart';
import 'package:synapse/core/tts/domain/tts_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/clinic_hours_watcher.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/member_language.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/core/utils/region_language.dart';
import 'package:synapse/core/utils/secure_store.dart';
import 'package:synapse/core/utils/trusted_clock_service.dart';
import 'package:synapse/features/ad_cash/data/ad_cash_repo_impl.dart';
import 'package:synapse/features/ad_cash/data/ads_manager_remote.dart';
import 'package:synapse/features/ad_cash/data/ads_manager_repo_impl.dart';
import 'package:synapse/features/ad_cash/data/ads_share_repo_impl.dart';
import 'package:synapse/features/ad_cash/data/local_ad_cash_datasource.dart';
import 'package:synapse/features/ad_cash/data/local_ads_share_datasource.dart';
import 'package:synapse/features/ad_cash/domain/repo/ad_cash_repo.dart';
import 'package:synapse/features/ad_cash/domain/repo/ads_manager_repo.dart';
import 'package:synapse/features/ad_cash/domain/repo/ads_share_repo.dart';
import 'package:synapse/features/ad_cash/domain/usecases/ad_cash_usecases.dart';
import 'package:synapse/features/ad_cash/domain/usecases/ads_share_usecases.dart';
import 'package:synapse/features/audit/data/audit_local.dart';
import 'package:synapse/features/audit/domain/usecases/audit_usecases.dart';
import 'package:synapse/features/automation/data/automation_remote.dart';
import 'package:synapse/features/automation/data/flows_remote.dart';
import 'package:synapse/features/automation/data/flows_repo_impl.dart';
import 'package:synapse/features/automation/data/local_flow_runs_datasource.dart';
import 'package:synapse/features/automation/data/local_flows_datasource.dart';
import 'package:synapse/features/automation/data/local_next_steps_datasource.dart';
import 'package:synapse/features/automation/data/local_rules_datasource.dart';
import 'package:synapse/features/automation/data/local_templates_datasource.dart';
import 'package:synapse/features/automation/data/next_steps_repo_impl.dart';
import 'package:synapse/features/automation/data/presets_remote.dart';
import 'package:synapse/features/automation/data/presets_repo_impl.dart';
import 'package:synapse/features/automation/data/rules_repo_impl.dart';
import 'package:synapse/features/automation/data/templates_repo_impl.dart';
import 'package:synapse/features/automation/domain/repo/flows_repo.dart';
import 'package:synapse/features/automation/domain/repo/next_steps_repo.dart';
import 'package:synapse/features/automation/domain/repo/presets_repo.dart';
import 'package:synapse/features/automation/domain/repo/rules_repo.dart';
import 'package:synapse/features/automation/domain/repo/templates_repo.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/next_steps_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/preset_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/rule_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/template_usecases.dart';
import 'package:synapse/features/billing/data/billing_remote.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/billing/data/repo/billing_repo_impl.dart';
import 'package:synapse/features/billing/data/visit_cancel_service.dart';
import 'package:synapse/features/billing/domain/repo/billing_repo.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/booking/data/datasources/appointment_story_datasource.dart';
import 'package:synapse/features/booking/data/datasources/local_booking_datasource.dart';
import 'package:synapse/features/booking/data/repo/appointment_story_repo_impl.dart';
import 'package:synapse/features/booking/data/repo/booking_repo_impl.dart';
import 'package:synapse/features/booking/domain/repo/booking_repo.dart';
import 'package:synapse/features/booking/domain/usecases/appointment_story_usecase.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/booking/presentation/clash_watcher.dart';
import 'package:synapse/features/call_items/data/call_items_repo_impl.dart';
import 'package:synapse/features/call_items/data/local_call_items_datasource.dart';
import 'package:synapse/features/call_items/domain/call_items_repo.dart';
import 'package:synapse/features/call_items/domain/call_items_usecases.dart';
import 'package:synapse/features/cash/data/datasources/account_money_remote.dart';
import 'package:synapse/features/cash/data/datasources/local_cash_datasource.dart';
import 'package:synapse/features/cash/data/repo/cash_repo_impl.dart';
import 'package:synapse/features/cash/domain/repo/cash_repo.dart';
import 'package:synapse/features/cash/domain/usecases/cash_usecases.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_datasource.dart';
import 'package:synapse/features/catalog/data/datasources/local_catalog_setup_datasource.dart';
import 'package:synapse/features/catalog/data/datasources/local_charge_rules_datasource.dart';
import 'package:synapse/features/catalog/data/datasources/preset_source.dart';
import 'package:synapse/features/catalog/data/repo/catalog_repo_impl.dart';
import 'package:synapse/features/catalog/data/repo/catalog_setup_repo_impl.dart';
import 'package:synapse/features/catalog/data/repo/charge_rules_repo_impl.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_setup_repo.dart';
import 'package:synapse/features/catalog/domain/repo/charge_rules_repo.dart';
import 'package:synapse/features/catalog/domain/repo/preset_repo.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_setup_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/charge_rules_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/manage_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/resolve_price_usecase.dart';
import 'package:synapse/features/catalog/domain/usecases/set_branch_price_usecase.dart';
import 'package:synapse/features/conflicts/data/conflicts_repository_impl.dart';
import 'package:synapse/features/conflicts/data/local_conflicts_datasource.dart';
import 'package:synapse/features/conflicts/domain/conflicts_repository.dart';
import 'package:synapse/features/desk/data/desk_repository_impl.dart';
import 'package:synapse/features/desk/data/duties_repository_impl.dart';
import 'package:synapse/features/desk/data/local_desk_datasource.dart';
import 'package:synapse/features/desk/data/local_duties_datasource.dart';
import 'package:synapse/features/desk/domain/desk_repository.dart';
import 'package:synapse/features/desk/domain/duties_repository.dart';
import 'package:synapse/features/dev_gallery/data/datasources/sample_data_datasource.dart';
import 'package:synapse/features/dev_gallery/data/datasources/test_clinic_datasource.dart';
import 'package:synapse/features/dev_gallery/data/repo/sample_data_repo_impl.dart';
import 'package:synapse/features/dev_gallery/domain/repo/sample_data_repo.dart';
import 'package:synapse/features/dev_gallery/domain/usecases/sample_data_usecases.dart';
import 'package:synapse/features/devices/data/devices_repo_impl.dart';
import 'package:synapse/features/devices/domain/devices_repo.dart';
import 'package:synapse/features/devices/domain/devices_usecases.dart';
import 'package:synapse/features/doctor_day/data/absence_change_writer.dart';
import 'package:synapse/features/doctor_day/data/absence_repo_impl.dart';
import 'package:synapse/features/doctor_day/data/doctor_day_repo_impl.dart';
import 'package:synapse/features/doctor_day/data/local_absence_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_absence_decisions_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_doctor_day_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_money_tasks_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_shift_change_datasource.dart';
import 'package:synapse/features/doctor_day/data/local_substitutes_datasource.dart';
import 'package:synapse/features/doctor_day/data/money_tasks_repo_impl.dart';
import 'package:synapse/features/doctor_day/domain/repo/absence_repo.dart';
import 'package:synapse/features/doctor_day/domain/repo/doctor_day_repo.dart';
import 'package:synapse/features/doctor_day/domain/repo/money_tasks_repo.dart';
import 'package:synapse/features/doctor_day/domain/usecases/absence_usecases.dart';
import 'package:synapse/features/doctor_day/domain/usecases/doctor_day_usecases.dart';
import 'package:synapse/features/doctor_day/domain/usecases/money_task_usecases.dart';
import 'package:synapse/features/doctor_pay/data/doctor_pay_lookup_impl.dart';
import 'package:synapse/features/doctor_pay/data/doctor_pay_repo_impl.dart';
import 'package:synapse/features/doctor_pay/data/local_doctor_pay_datasource.dart';
import 'package:synapse/features/doctor_pay/data/pay_links_repo_impl.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_lookup.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_repo.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_usecases.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';
import 'package:synapse/features/doctor_pay/domain/rules/doctor_pay_calculator.dart';
import 'package:synapse/features/doctors/data/datasources/local_doctors_datasource.dart';
import 'package:synapse/features/doctors/data/repo/doctors_repo_impl.dart';
import 'package:synapse/features/doctors/domain/repo/doctors_repo.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/expenses/data/expenses_repo_impl.dart';
import 'package:synapse/features/expenses/data/local_expenses_datasource.dart';
import 'package:synapse/features/expenses/domain/expenses_repo.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/growth/data/dashboard_assembler.dart';
import 'package:synapse/features/growth/data/growth_remote.dart';
import 'package:synapse/features/growth/data/growth_repo_impl.dart';
import 'package:synapse/features/growth/data/local_dashboard_datasource.dart';
import 'package:synapse/features/growth/data/local_growth_datasource.dart';
import 'package:synapse/features/growth/data/local_suggestions_datasource.dart';
import 'package:synapse/features/growth/data/local_weekly_datasource.dart';
import 'package:synapse/features/growth/data/suggestions_repo_impl.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/repo/growth_repo.dart';
import 'package:synapse/features/growth/domain/repo/suggestions_repo.dart';
import 'package:synapse/features/growth/domain/usecases/dashboard_usecases.dart';
import 'package:synapse/features/growth/domain/usecases/growth_usecases.dart';
import 'package:synapse/features/growth/domain/usecases/roas_usecases.dart';
import 'package:synapse/features/growth/domain/usecases/suggestion_usecases.dart';
import 'package:synapse/features/guide/data/guide_datasource.dart';
import 'package:synapse/features/guide/data/guide_repo_impl.dart';
import 'package:synapse/features/guide/data/help_remote.dart';
import 'package:synapse/features/guide/data/local_today_datasource.dart';
import 'package:synapse/features/guide/data/today_repo_impl.dart';
import 'package:synapse/features/guide/domain/guide_repo.dart';
import 'package:synapse/features/guide/domain/guide_usecases.dart';
import 'package:synapse/features/guide/domain/today_repo.dart';
import 'package:synapse/features/guide/domain/today_usecases.dart';
import 'package:synapse/features/inbox/data/inbox_media_store.dart';
import 'package:synapse/features/inbox/data/inbox_remote.dart';
import 'package:synapse/features/inbox/data/inbox_repo_impl.dart';
import 'package:synapse/features/inbox/data/local_inbox_datasource.dart';
import 'package:synapse/features/inbox/data/local_person_datasource.dart';
import 'package:synapse/features/inbox/data/local_rating_datasource.dart';
import 'package:synapse/features/inbox/data/rating_remote.dart';
import 'package:synapse/features/inbox/data/rating_repo_impl.dart';
import 'package:synapse/features/inbox/domain/repo/inbox_repo.dart';
import 'package:synapse/features/inbox/domain/repo/rating_repo.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/rating_usecases.dart';
import 'package:synapse/features/instalments/data/instalments_datasource.dart';
import 'package:synapse/features/money_glance/data/local_money_glance_datasource.dart';
import 'package:synapse/features/money_glance/data/money_glance_repo_impl.dart';
import 'package:synapse/features/money_glance/domain/money_glance_repo.dart';
import 'package:synapse/features/my_panel/data/my_panel_repo_impl.dart';
import 'package:synapse/features/my_panel/domain/my_panel_repo.dart';
import 'package:synapse/features/my_panel/domain/my_profile.dart';
import 'package:synapse/features/patient_files/data/patient_files_datasource.dart';
import 'package:synapse/features/patients/data/datasources/local_journeys_datasource.dart';
import 'package:synapse/features/patients/data/datasources/local_leads_datasource.dart';
import 'package:synapse/features/patients/data/datasources/local_merge_datasource.dart';
import 'package:synapse/features/patients/data/datasources/local_patient_filter_datasource.dart';
import 'package:synapse/features/patients/data/datasources/local_patients_datasource.dart';
import 'package:synapse/features/patients/data/datasources/local_profile_datasource.dart';
import 'package:synapse/features/patients/data/datasources/local_timeline_datasource.dart';
import 'package:synapse/features/patients/data/datasources/main_merge_datasource.dart';
import 'package:synapse/features/patients/data/datasources/main_patients_datasource.dart';
import 'package:synapse/features/patients/data/datasources/main_profile_datasource.dart';
import 'package:synapse/features/patients/data/datasources/main_timeline_datasource.dart';
import 'package:synapse/features/patients/data/datasources/person_card_datasource.dart';
import 'package:synapse/features/patients/data/datasources/person_crm_datasource.dart';
import 'package:synapse/features/patients/data/repo/journeys_repo_impl.dart';
import 'package:synapse/features/patients/data/repo/leads_repo_impl.dart';
import 'package:synapse/features/patients/data/repo/merge_repo_impl.dart';
import 'package:synapse/features/patients/data/repo/patient_filter_repo_impl.dart';
import 'package:synapse/features/patients/data/repo/patients_repo_impl.dart';
import 'package:synapse/features/patients/data/repo/person_crm_repo_impl.dart';
import 'package:synapse/features/patients/data/repo/profile_repo_impl.dart';
import 'package:synapse/features/patients/data/repo/timeline_repo_impl.dart';
import 'package:synapse/features/patients/domain/repo/journeys_repo.dart';
import 'package:synapse/features/patients/domain/repo/leads_repo.dart';
import 'package:synapse/features/patients/domain/repo/merge_repo.dart';
import 'package:synapse/features/patients/domain/repo/patient_filter_repo.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';
import 'package:synapse/features/patients/domain/repo/person_crm_repo.dart';
import 'package:synapse/features/patients/domain/repo/profile_repo.dart';
import 'package:synapse/features/patients/domain/repo/timeline_repo.dart';
import 'package:synapse/features/patients/domain/usecases/family_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/find_patients_by_national_id_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/find_patients_by_phone_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/journey_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/lead_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/merge_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/patient_filter_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/register_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/timeline_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/update_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_profile_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';
import 'package:synapse/features/queue/data/datasources/local_call_info_datasource.dart';
import 'package:synapse/features/queue/data/datasources/local_queue_datasource.dart';
import 'package:synapse/features/queue/data/repo/call_info_repo_impl.dart';
import 'package:synapse/features/queue/data/repo/queue_repo_impl.dart';
import 'package:synapse/features/queue/domain/repo/call_info_repo.dart';
import 'package:synapse/features/queue/domain/repo/queue_repo.dart';
import 'package:synapse/features/queue/domain/usecases/call_usecases.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';
import 'package:synapse/features/reports/data/local_reports_datasource.dart';
import 'package:synapse/features/reports/data/reports_repo_impl.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';
import 'package:synapse/features/roles/data/datasources/local_roles_datasource.dart';
import 'package:synapse/features/roles/data/repo/roles_repo_impl.dart';
import 'package:synapse/features/roles/data/roles_remote.dart';
import 'package:synapse/features/roles/domain/repo/roles_repo.dart';
import 'package:synapse/features/roles/domain/usecases/roles_usecases.dart';
import 'package:synapse/features/room/data/room_repository_impl.dart';
import 'package:synapse/features/room/domain/room_repository.dart';
import 'package:synapse/features/settings/data/ads_settings_datasource.dart';
import 'package:synapse/features/settings/data/ads_settings_repo_impl.dart';
import 'package:synapse/features/settings/data/clinic_settings_repo_impl.dart';
import 'package:synapse/features/settings/data/messages_remote.dart';
import 'package:synapse/features/settings/data/messages_settings_datasource.dart';
import 'package:synapse/features/settings/data/messages_settings_repo_impl.dart';
import 'package:synapse/features/settings/data/messaging_rules_datasource.dart';
import 'package:synapse/features/settings/data/messaging_rules_repo_impl.dart';
import 'package:synapse/features/settings/data/settings_remote.dart';
import 'package:synapse/features/settings/data/staff_repo_impl.dart';
import 'package:synapse/features/settings/domain/repo/ads_settings_repo.dart';
import 'package:synapse/features/settings/domain/repo/clinic_settings_repo.dart';
import 'package:synapse/features/settings/domain/repo/messages_settings_repo.dart';
import 'package:synapse/features/settings/domain/repo/messaging_rules_repo.dart';
import 'package:synapse/features/settings/domain/repo/staff_repo.dart';
import 'package:synapse/features/settings/domain/usecases/ads_settings_usecases.dart';
import 'package:synapse/features/settings/domain/usecases/messages_settings_usecases.dart';
import 'package:synapse/features/settings/domain/usecases/messaging_rules_usecases.dart';
import 'package:synapse/features/settings/domain/usecases/settings_usecases.dart';
import 'package:synapse/features/setup/data/branch_local.dart';
import 'package:synapse/features/setup/data/branch_remote.dart';
import 'package:synapse/features/setup/data/branch_repo_impl.dart';
import 'package:synapse/features/setup/data/readiness_remote.dart';
import 'package:synapse/features/setup/data/setup_datasource.dart';
import 'package:synapse/features/setup/data/setup_repo_impl.dart';
import 'package:synapse/features/setup/data/staff_readiness_repo_impl.dart';
import 'package:synapse/features/setup/domain/branch_repo.dart';
import 'package:synapse/features/setup/domain/branch_usecases.dart';
import 'package:synapse/features/setup/domain/setup_repo.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';
import 'package:synapse/features/setup/domain/staff_readiness.dart';
import 'package:synapse/features/setup/domain/staff_readiness_usecases.dart';
import 'package:synapse/features/sites/data/sites_remote.dart';
import 'package:synapse/features/sites/data/sites_repo_impl.dart';
import 'package:synapse/features/sites/domain/repo/sites_repo.dart';
import 'package:synapse/features/sites/domain/usecases/sites_usecases.dart';
import 'package:synapse/features/support/data/datasources/local_support_datasource.dart';
import 'package:synapse/features/support/data/repo/support_repo_impl.dart';
import 'package:synapse/features/support/domain/repo/support_repo.dart';
import 'package:synapse/features/support/domain/usecases/support_usecases.dart';
import 'package:synapse/features/tags/data/local_tags_datasource.dart';
import 'package:synapse/features/tags/data/local_temperature_settings_datasource.dart';
import 'package:synapse/features/tags/data/tags_repo_impl.dart';
import 'package:synapse/features/tags/data/temperature_settings_repo_impl.dart';
import 'package:synapse/features/tags/domain/repo/tags_repo.dart';
import 'package:synapse/features/tags/domain/repo/temperature_settings_repo.dart';
import 'package:synapse/features/tags/domain/usecases/tags_usecases.dart';
import 'package:synapse/features/tags/domain/usecases/temperature_settings_usecases.dart';
import 'package:synapse/features/tasks/data/local_tasks_datasource.dart';
import 'package:synapse/features/tasks/data/tasks_repo_impl.dart';
import 'package:synapse/features/tasks/domain/tasks_repo.dart';
import 'package:synapse/features/tasks/domain/tasks_usecases.dart';
import 'package:synapse/features/treatment_plans/data/treatment_plans_datasource.dart';
import 'package:synapse/features/vendors/data/local_vendors_datasource.dart';
import 'package:synapse/features/vendors/data/vendors_repo_impl.dart';
import 'package:synapse/features/vendors/domain/vendors_repo.dart';
import 'package:synapse/features/vendors/domain/vendors_usecases.dart';
import 'package:url_launcher/url_launcher.dart';

final GetIt getIt = GetIt.instance;

/// Opens the database and registers every dependency. Called once in `main`.
/// Throws `StorageLockedException` when the database cannot be opened with its key.
///
/// [databaseFile] opens another file with the same key (the practice copy, specs/012 R12); with
/// [connectSync] false nothing is ever sent to or received from the clinic.
Future<void> setupLocator({
  String databaseFile = DatabaseOpener.fileName,
  bool connectSync = true,
}) async {
  AppLogger.init();
  // One clock for everything (review D item 23): the trusted time once it is loaded below.
  final TrustedClockService clock = TrustedClockService();
  // The acting identity is the registered PC plus the member who is unlocked; nobody writes
  // before both exist (the router and the lock screen see to that).
  final SessionIdentity identity = SessionIdentity();
  const SecureStore secureStore = FlutterSecureStore();
  // The licence write guard sits inside the database so no screen can skip it.
  final LicenceWriteGuard writeGuard = LicenceWriteGuard();
  final AppDatabase database = await DatabaseOpener.openDefault(
    secureStore: secureStore,
    identity: identity,
    clock: clock,
    writeGuard: writeGuard,
    file: databaseFile,
  );
  await identity.attachDatabase(database);
  registerDependencies(
    database: database,
    clock: clock,
    identity: identity,
    secureStore: secureStore,
    writeGuard: writeGuard,
  );
  await getIt<TrustedClock>().load();
  clock.attach(getIt<TrustedClock>());
  getIt<ClockHealth>().start();
  // Where this copy came from, named on every request before any client is made (store-only install).
  AppEnv.installSource = (await InstallSourceProbeImpl().read()).source;
  if (AppEnv.isConfigured) {
    await getIt<MemberSessionPool>().restoreAll();
    await _watchEndedSignIns();
  }
  await getIt<ClinicClosedNotice>().load();
  await getIt<RegistrationGate>().start();
  if (connectSync) {
    await startSync();
  }
  await getIt<NumberingService>().reconcile();
  await getIt<NumberingService>().reconcileMoney();
  getIt<ClinicRulesWatcher>().start();
  getIt<ClinicHoursWatcher>().start();
  getIt<AppConfigWatcher>().start();
  getIt<ClashWatcher>().start();
  // Media opened in the system's app last time is not kept (specs/016 T027).
  unawaited(getIt<DiscardMediaFilesUsecase>()(params: const NoParams()));
}

/// Registers everything by abstract type, in the order of docs/ARCHITECTURE.md section 5.
/// `getIt` is read only in the composition root (app providers and route builders).
/// Tests call this with a temporary database.
void registerDependencies({
  required AppDatabase database,
  required ClockService clock,
  required CurrentIdentity identity,
  SecureStore? secureStore,
  LicenceWriteGuard? writeGuard,
}) {
  // ========================= Core =========================
  getIt.registerSingleton<ClockService>(clock);

  // ===================== Secure storage ===================
  if (secureStore != null) {
    getIt.registerSingleton<SecureStore>(secureStore);
  }

  // ================== Database and sync ===================
  getIt.registerSingleton<AppDatabase>(database);

  // ======================== Auth ==========================
  getIt.registerSingleton<MemberSessionPool>(
    MemberSessionPool(
      secureStore: secureStore ?? getIt<SecureStore>(),
      supabaseUrl: AppEnv.supabaseUrl,
      supabaseAnonKey: AppEnv.supabaseAnonKey,
      passwordSignIn: MemberSessionPool.signInThroughFunction,
    ),
  );
  getIt.registerLazySingleton<ClinicClosedNotice>(
    () => ClinicClosedNotice(store: secureStore ?? getIt<SecureStore>()),
  );
  getIt.registerSingleton<CurrentIdentity>(identity);
  if (identity is SessionIdentity) {
    getIt.registerSingleton<SessionIdentity>(identity);
  }
  getIt.registerLazySingleton<NumberingService>(
    () => NumberingService(db: getIt(), identity: getIt()),
  );

  getIt.registerLazySingleton<RegistrationGate>(
    () => RegistrationGate(watchRegistrationUsecase: getIt()),
  );

  // ===================== Data sources =====================
  getIt.registerLazySingleton<MainDeviceDatasource>(() => LocalDeviceDatasource(db: getIt()));
  getIt.registerLazySingleton<DeviceRemote>(() => SupabaseDeviceRemote(pool: getIt()));
  getIt.registerLazySingleton<MainSessionDatasource>(
    () => LocalSessionDatasource(db: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<SessionRemote>(() => SupabaseSessionRemote(pool: getIt()));
  getIt.registerLazySingleton<MainDeviceSettingsDatasource>(
    () => LocalDeviceSettingsDatasource(db: getIt()),
  );
  getIt.registerLazySingleton<AlertsService>(LocalNotificationsAlertsService.new);
  getIt.registerLazySingleton<MainSampleDataDatasource>(
    () => LocalSampleDataDatasource(db: getIt()),
  );
  getIt.registerLazySingleton(() => const PresetSource());
  getIt.registerLazySingleton(
    () => LocalCatalogDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton(
    () => LocalCatalogSetupDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton(
    () => LocalChargeRulesDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<ChargeRulesRepo>(() => ChargeRulesRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton(() => WatchChargeRulesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetChargeRuleUsecase(repo: getIt()));
  getIt.registerLazySingleton<LocalDoctorsDatasource>(
    () => LocalDoctorsDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  // Doctor absence (specs/011, first slice)
  getIt.registerLazySingleton<LocalMoneyTasksDatasource>(
    () => LocalMoneyTasksDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<LocalDoctorDayDatasource>(
    () => LocalDoctorDayDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<LocalAbsenceDatasource>(
    () => LocalAbsenceDatasource(db: getIt(), identity: getIt(), clock: getIt(), days: getIt()),
  );
  getIt.registerLazySingleton<AbsenceChangeWriter>(
    () => AbsenceChangeWriter(
      db: getIt(),
      identity: getIt(),
      clock: getIt(),
      absences: getIt(),
      days: getIt(),
    ),
  );
  getIt.registerLazySingleton<LocalShiftChangeDatasource>(
    () => LocalShiftChangeDatasource(
      db: getIt(),
      identity: getIt(),
      clock: getIt(),
      days: getIt(),
      booking: getIt(),
    ),
  );
  getIt.registerLazySingleton<LocalAbsenceDecisionsDatasource>(
    () => LocalAbsenceDecisionsDatasource(
      db: getIt(),
      identity: getIt(),
      clock: getIt(),
      booking: getIt(),
      queue: getIt(),
    ),
  );
  getIt.registerLazySingleton<LocalSubstitutesDatasource>(
    () => LocalSubstitutesDatasource(db: getIt()),
  );
  getIt.registerLazySingleton<MainPatientsDatasource>(
    () =>
        LocalPatientsDatasource(db: getIt(), identity: getIt(), clock: getIt(), numbering: getIt()),
  );
  // slice 009 patients
  getIt.registerLazySingleton<MainTimelineDatasource>(() => LocalTimelineDatasource(db: getIt()));
  getIt.registerLazySingleton<MainMergeDatasource>(
    () => LocalMergeDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  // specs/032 §D: instalment plans on this PC.
  getIt.registerLazySingleton(
    () => InstalmentsDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  // specs/031: treatment plans on this PC.
  getIt.registerLazySingleton(
    () => TreatmentPlansDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  // specs/031 W-12: patient files (X-rays, photos, consent forms): the row at once, the file through the upload queue.
  getIt.registerLazySingleton(
    () => PatientFilesDatasource(
      db: getIt(),
      identity: getIt(),
      clock: getIt(),
      uploads: getIt<UploadQueue>(),
    ),
  );
  // specs/031 section 7: the person's 360 card (this PC only).
  getIt.registerLazySingleton<PersonCardDatasource>(
    () => PersonCardDatasource(db: getIt(), clock: getIt()),
  );
  // specs/031: the person model (stage by hand, numbers and their owners, possible duplicates).
  getIt.registerLazySingleton<PersonCrmRepo>(
    () => PersonCrmRepoImpl(
      datasource: PersonCrmDatasource(db: getIt(), pool: getIt(), identity: getIt()),
    ),
  );
  // QA round: cancel a visit recorded in error (online, billing.void).
  getIt.registerLazySingleton<VisitCancelService>(
    () => VisitCancelService(pool: getIt(), identity: getIt()),
  );
  // specs/016 US2: leads and journeys
  getIt.registerLazySingleton(() => LocalLeadsDatasource(db: getIt(), clock: getIt()));
  getIt.registerLazySingleton(() => LocalJourneysDatasource(db: getIt(), clock: getIt()));
  getIt.registerLazySingleton<MainProfileDatasource>(
    () => LocalProfileDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<MainPatientFilterDatasource>(
    () => LocalPatientFilterDatasource(db: getIt(), clock: getIt(), tags: getIt()),
  );

  // ====================== Repositories ====================
  getIt.registerLazySingleton<DeviceSettingsRepo>(
    () => DeviceSettingsRepoImpl(datasource: getIt()),
  );
  // Calling patients aloud: offline voices on this PC (docs/tts-setup.md).
  getIt.registerLazySingleton<TtsRepo>(
    () => TtsRepoImpl(
      local: TtsLocalDatasource(
        settings: LocalDeviceSettingsDatasource(db: getIt()),
        db: getIt(),
        identity: getIt(),
      ),
      store: ModelStore(
        root: () async => Directory(p.join((await getApplicationSupportDirectory()).path, 'tts')),
        // Debug builds take the voice from the developer's computer first (tool/tts_mirror.sh,
        // run by every Android debug build); TTS_MIRROR adds another (e.g. the Mac on Wi-Fi).
        mirrors: kDebugMode
            ? <Uri>[
                if (const String.fromEnvironment('TTS_MIRROR').isNotEmpty)
                  Uri.parse(const String.fromEnvironment('TTS_MIRROR')),
                Uri.parse('http://127.0.0.1:8799'),
              ]
            : const <Uri>[],
        log: AppLogger.warn,
      ),
      engine: createTtsEngine(),
      announcer: Announcer(out: SoloudAudioOut()),
      loadString: rootBundle.loadString,
      loadBytes: (String path) async => (await rootBundle.load(path)).buffer.asUint8List(),
    ),
  );
  getIt.registerLazySingleton<DeviceRepo>(
    () => DeviceRepoImpl(local: getIt(), remote: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<SessionRepo>(
    () => SessionRepoImpl(
      local: getIt(),
      remote: getIt(),
      // Their saved sign-in is fresh again: send what was set aside while they had none.
      afterSignIn: (String memberId) async {
        final SyncRepo sync = getIt<SyncRepo>();
        if (sync is SyncRepoImpl) {
          await sync.resendAfterSignIn(memberId);
        }
      },
      // Browser build (QA round D): nothing of the clinic stays in the browser once the last person signed out.
      afterLastSignOut: kIsWeb ? () => getIt<MainDeviceDatasource>().clearPracticeData() : null,
      // Review D item 9: PIN waits in running time, wrong PINs noted for the clinic.
      waits: getIt<RunWaits>(),
      events: getIt<SecurityEventsWriter>(),
    ),
  );
  // The quiet "Synapse team" entry (specs/016 US7): its session is kept in memory only.
  getIt.registerLazySingleton<TeamEnterRemote>(() => SupabaseTeamEnterRemote(pool: getIt()));
  getIt.registerLazySingleton<TeamEnterRepo>(
    () => TeamEnterRepoImpl(
      remote: getIt(),
      registration: () =>
          getIt.isRegistered<SessionIdentity>() ? getIt<SessionIdentity>().registration : null,
    ),
  );
  getIt.registerLazySingleton(() => ListTeamClinicsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => EnterClinicAsTeamUsecase(repo: getIt()));
  getIt.registerLazySingleton<IdleLockRepo>(() => IdleLockRepoImpl(db: getIt()));
  getIt.registerSingleton<IssueReplayerRef>(IssueReplayerRef());
  getIt.registerLazySingleton<SyncRepo>(
    () => SyncRepoImpl(db: getIt(), sessions: getIt(), replayer: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<SettingsRemote>(() => SupabaseSettingsRemote(pool: getIt()));
  getIt.registerLazySingleton<StaffRepo>(
    () => StaffRepoImpl(db: getIt(), remote: getIt(), identity: getIt()),
  );
  getIt.registerLazySingleton<ClinicSettingsRepo>(
    () => ClinicSettingsRepoImpl(db: getIt(), remote: getIt(), identity: getIt()),
  );
  // Settings › Messages (specs/016 T019).
  getIt.registerLazySingleton<MessagesSettingsRepo>(
    () => MessagesSettingsRepoImpl(
      local: LocalMessagesSettingsDatasource(
        db: getIt(),
        settings: LocalDeviceSettingsDatasource(db: getIt()),
      ),
      remote: SupabaseMessagesRemote(pool: getIt()),
      identity: getIt(),
    ),
  );
  CurrentMember? workingMember() =>
      getIt.isRegistered<SessionIdentity>() ? getIt<SessionIdentity>().member : null;
  getIt.registerLazySingleton(() => WatchMessagesConnectionUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchMessageNoticesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveMessageLimitsUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SetMessageNoticesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SendTestMessageUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => WatchMetaChannelsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ConnectMetaUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(
    () => RefreshMessagesHealthUsecase(repo: getIt(), member: workingMember),
  );
  // Settings › Websites (specs/024 T019): online only, with the working member's own session.
  getIt.registerLazySingleton<SitesRepo>(
    () => SitesRepoImpl(
      remote: SupabaseSitesRemote(pool: getIt()),
      identity: getIt(),
    ),
  );
  getIt.registerLazySingleton(() => LoadSiteUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => CreateSiteUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SetSiteLanguagesUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => ApplySiteTemplateUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => PreviewSiteUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => PublishSiteUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => RollbackSiteUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => UnpublishSiteUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => OpenEditorSessionUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => LoadSiteAiQuotaUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => LoadSiteReportUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => LoadSiteQrUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => CreateSiteQrUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => RenameSiteQrUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => RetireSiteQrUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => CreateSiteVariantUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => PickSiteVariantUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => LoadSiteTrackingUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SetSitePixelUsecase(repo: getIt(), member: workingMember));
  // The Inbox (specs/016 US1): local reads, online sending, media on request.
  getIt.registerLazySingleton<InboxRepo>(
    () => InboxRepoImpl(
      local: LocalInboxDatasource(db: getIt(), identity: getIt(), clock: getIt()),
      person: LocalPersonDatasource(db: getIt(), clock: getIt(), tags: getIt()),
      remote: SupabaseInboxRemote(pool: getIt()),
      media: InboxMediaStore(
        tempDir: getTemporaryDirectory,
        launch: (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
      ),
      identity: getIt(),
      clock: getIt(),
      launch: (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
    ),
  );
  getIt.registerLazySingleton(() => WatchConversationsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => NextInboxPageUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchWaitingCountUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchNotDeliveredCountUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchOverdueRepliesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchConversationUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchThreadUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadEarlierMessagesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SendReplyUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SendTemplateUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => ResendMessageUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => OpenMediaUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => OpenMediaExternallyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => DiscardMediaFilesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MarkConversationReadUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchInboxOnlineUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchInboxConnectionUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPersonMessagesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPersonConversationUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchUnnoticedMessagesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MarkMessagesNoticedUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchInboxPersonUsecase(repo: getIt()));
  // The conversation's rating (specs/017 US8): read and changed by hand on this PC; Rate now through `ai-rate`.
  getIt.registerLazySingleton<RatingRepo>(
    () => RatingRepoImpl(
      local: LocalRatingDatasource(db: getIt(), clock: getIt()),
      identity: getIt(),
      remote: SupabaseRatingRemote(pool: getIt<MemberSessionPool>()),
    ),
  );
  getIt.registerLazySingleton(() => WatchConversationRatingUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchRatingServicesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RateByHandUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => MarkRatingCheckedUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => RateNowUsecase(repo: getIt(), member: workingMember));
  // Tags (specs/016 US3): the catalogue, people's tags and the filter; shared by the Inbox,
  // the profile, the patients list and Settings › Tags.
  getIt.registerLazySingleton(
    () => LocalTagsDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<TagsRepo>(() => TagsRepoImpl(local: getIt()));
  getIt.registerLazySingleton(() => WatchTagCatalogueUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPersonTagsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => TagPersonUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => UntagPersonUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SaveTagUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SetTagArchivedUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => LoadTagSpecialtiesUsecase(repo: getIt()));
  // Automation › Messages (specs/017 US2): the clinic's templates and conversation messages; Meta through
  // `wa-templates` with the working member's session. The Inbox sends them too.
  getIt.registerLazySingleton(
    () => LocalTemplatesDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<TemplatesRepo>(
    () => TemplatesRepoImpl(
      local: getIt(),
      db: getIt(),
      identity: getIt(),
      remote: SupabaseAutomationRemote(pool: getIt<MemberSessionPool>()),
    ),
  );
  getIt.registerLazySingleton(() => WatchTemplatesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchSendableTemplatesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchTemplatesContextUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveTemplateUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SubmitTemplateUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => RefreshTemplatesUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => DeleteTemplateUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => TemplateValuesUsecase(repo: getIt()));
  // Automation › Flows (specs/017 US1): flows, versions and steps offline; tests, entries by hand, stops and moving
  // people between versions online with the working member's session.
  getIt.registerLazySingleton(
    () => LocalFlowsDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton(() => LocalFlowRunsDatasource(db: getIt(), clock: getIt()));
  getIt.registerLazySingleton<FlowsRepo>(
    () => FlowsRepoImpl(
      local: getIt(),
      runs: getIt(),
      db: getIt(),
      identity: getIt(),
      remote: SupabaseFlowsRemote(pool: getIt<MemberSessionPool>()),
    ),
  );
  getIt.registerLazySingleton(() => WatchFlowsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFlowProblemCountUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFlowEditorUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchOnlineUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveFlowSettingsUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SaveFlowStepsUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SetFlowStateUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => EmergencyStopFlowUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => DuplicateFlowUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => WatchFlowNumbersUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPersonFlowsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFlowRunUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SearchFlowPeopleUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ActiveFlowsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => TestFlowUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => StopTestUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => EnterFlowUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => StopFlowRunUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => MigrateFlowRunsUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => PreviewFlowUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(
    () => FlowEditorUsecases(
      watch: getIt(),
      online: getIt(),
      saveSteps: getIt(),
      saveSettings: getIt(),
      setState: getIt(),
      emergencyStop: getIt(),
      test: getIt(),
      stopTest: getIt(),
      watchRun: getIt(),
      searchPeople: getIt(),
      migrate: getIt(),
      preview: getIt<PreviewFlowUsecase>(),
    ),
  );
  // Automation › Rules (specs/017 US3): rules offline; "How many would this affect?", the coach's "who would enter"
  // and entering a selection by hand online; the bell notes of rules and flow steps.
  getIt.registerLazySingleton(
    () => LocalRulesDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  // Automation › Next steps (specs/017 US5): the report and the backfill dialog's count from this PC's visits.
  getIt.registerLazySingleton(() => LocalNextStepsDatasource(db: getIt(), clock: getIt()));
  getIt.registerLazySingleton<NextStepsRepo>(() => NextStepsRepoImpl(local: getIt()));
  getIt.registerLazySingleton(() => WatchNextStepsUsecase(repo: getIt()));
  // Automation › Presets (specs/017 US7): the Synapse library through `platform-admin`, for the hidden Synapse
  // team member only (checked here and on the server).
  getIt.registerLazySingleton<PresetsRepo>(
    () => PresetsRepoImpl(
      db: getIt(),
      identity: getIt(),
      remote: SupabasePresetsRemote(pool: getIt<MemberSessionPool>()),
    ),
  );
  getIt.registerLazySingleton(() => ListFlowPresetsUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => PreviewFlowPresetUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => ApplyFlowPresetUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SaveFlowAsPresetUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton<RulesRepo>(
    () => RulesRepoImpl(
      local: getIt(),
      counts: getIt(),
      db: getIt(),
      identity: getIt(),
      remote: SupabaseFlowsRemote(pool: getIt<MemberSessionPool>()),
    ),
  );
  getIt.registerLazySingleton(() => WatchRulesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchRuleOptionsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveRuleUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SetRuleStateUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => DeleteRuleUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => PreviewRuleUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => BackfillCountUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(
    () => RulesUsecases(
      watch: getIt(),
      options: getIt(),
      online: getIt(),
      save: getIt(),
      setState: getIt(),
      delete: getIt(),
      preview: getIt(),
      backfillCount: getIt(),
    ),
  );
  getIt.registerLazySingleton(() => EnterFlowManyUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => WatchEngineNotesUsecase(repo: getIt()));
  // Settings › Messaging rules (specs/017 T031).
  getIt.registerLazySingleton(() => LocalMessagingRulesDatasource(db: getIt()));
  getIt.registerLazySingleton<MessagingRulesRepo>(() => MessagingRulesRepoImpl(local: getIt()));
  getIt.registerLazySingleton(() => WatchMessagingRulesUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => SaveMessagingRulesUsecase(repo: getIt(), member: workingMember),
  );
  getIt.registerLazySingleton(
    () => PauseAutomaticMessagesUsecase(repo: getIt(), member: workingMember),
  );
  // Settings › Ads (specs/018 T016).
  getIt.registerLazySingleton(() => LocalAdsSettingsDatasource(db: getIt()));
  getIt.registerLazySingleton<AdsSettingsRepo>(() => AdsSettingsRepoImpl(local: getIt()));
  getIt.registerLazySingleton(() => WatchAdsSettingsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetSendOutcomesUsecase(repo: getIt(), member: workingMember));
  // Reports › From ad to cash (specs/018 T027–T028).
  getIt.registerLazySingleton(() => LocalAdCashDatasource(db: getIt(), clock: getIt()));
  getIt.registerLazySingleton<AdCashRepo>(() => AdCashRepoImpl(local: getIt()));
  // The owner's online ads actions (specs/029): accounts, pause / resume, daily budget, through meta-ads.
  getIt.registerLazySingleton<AdsManagerRemote>(() => SupabaseAdsManagerRemote(pool: getIt()));
  getIt.registerLazySingleton<AdsManagerRepo>(
    () => AdsManagerRepoImpl(remote: getIt(), identity: getIt()),
  );
  getIt.registerLazySingleton(() => WatchAdReportUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAdConnectionUsecase(repo: getIt()));
  // A patient's "Share with Meta" (specs/023 US1), on this PC.
  getIt.registerLazySingleton<AdsShareRepo>(
    () => AdsShareRepoImpl(local: LocalAdsShareDatasource(db: getIt())),
  );
  getIt.registerLazySingleton(() => WatchAdsShareUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetAdsShareUsecase(repo: getIt(), member: workingMember));
  // Reports › Growth (specs/019 T012, T016): the settings, "Synapse earned you" on this PC (ad spend through 018's
  // AdCashRepo), the online calls for older ranges.
  getIt.registerLazySingleton(() => LocalGrowthDatasource(db: getIt(), clock: getIt()));
  getIt.registerLazySingleton<GrowthRemote>(() => SupabaseGrowthRemote(pool: getIt()));
  // The dashboard and the funnel (T021, T026): this PC, revenue and debts through the Reports domain, the server
  // online for what the PC does not hold.
  getIt.registerLazySingleton(() => LocalDashboardDatasource(db: getIt()));
  getIt.registerLazySingleton<GrowthRepo>(() {
    final GrowthRemote remote = getIt();
    final CurrentIdentity identity = getIt();
    return GrowthRepoImpl(
      local: getIt(),
      remote: remote,
      identity: identity,
      adCash: getIt(),
      dashboard: DashboardAssembler(
        local: getIt(),
        growth: getIt(),
        adCash: getIt(),
        reports: getIt(),
        online: (GrowthPeriod p, String? branchId) => remote.report(
          memberId: identity.memberId,
          orgId: identity.orgId,
          from: p.from,
          to: p.to,
          sections: const <String>['dashboard'],
          branchId: branchId,
        ),
      ),
    );
  });
  getIt.registerLazySingleton(() => WatchEarnedUsecase(repo: getIt(), member: workingMember));
  // The plain-language ROAS card (specs/023 US4), from 018's report on this PC.
  getIt.registerLazySingleton(() => WatchRoasCardUsecase(adCash: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => WatchDashboardUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => WatchFunnelUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => WatchFlowsReportUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => WatchGrowthAlertsUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => HideGrowthAlertUsecase(repo: getIt(), member: workingMember));
  // The suggestions and the weekly reports (T036, T039), on this PC.
  getIt.registerLazySingleton<SuggestionsRepo>(
    () => SuggestionsRepoImpl(
      local: LocalSuggestionsDatasource(db: getIt(), growth: getIt()),
      weekly: LocalWeeklyDatasource(db: getIt()),
      identity: getIt(),
    ),
  );
  getIt.registerLazySingleton(() => WatchSuggestionsUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => RecheckSuggestionUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => MarkSuggestionUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(
    () => MakeSuggestionCallsUsecase(repo: getIt(), member: workingMember),
  );
  getIt.registerLazySingleton(
    () => WatchWeeklyReportsUsecase(repo: getIt(), member: workingMember),
  );
  getIt.registerLazySingleton(() => WatchWeeklyReportUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(
    () => GetGrowthCampaignsUsecase(repo: getIt(), member: workingMember),
  );
  getIt.registerLazySingleton(() => GetEarnedPeopleUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => GetEarnedMonthsUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => WatchGrowthSettingsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadEarnedOnlineUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(
    () => LoadGrowthReportOnlineUsecase(repo: getIt(), member: workingMember),
  );
  // Settings › Temperature (specs/016 T042).
  getIt.registerLazySingleton(
    () => LocalTemperatureSettingsDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<TemperatureSettingsRepo>(
    () => TemperatureSettingsRepoImpl(local: getIt()),
  );
  getIt.registerLazySingleton(() => WatchEngagementSettingsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => PreviewTemperatureCountsUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => SaveEngagementSettingsUsecase(repo: getIt(), member: workingMember),
  );
  getIt.registerLazySingleton(() => WatchAiRatingUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveAiRatingUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SetDoNotMessageUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => SetWaStateUsecase(repo: getIt(), member: workingMember));
  getIt.registerLazySingleton(() => AnswerPendingPhoneUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => AttachConversationUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SharedPeopleUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchManualLeftUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => TakeManualNoteUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => StartManualMessageUsecase(repo: getIt(), member: workingMember),
  );
  getIt.registerLazySingleton(() => OpenWhatsappUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FinishManualMessageUsecase(repo: getIt()));
  // Setup guide
  getIt.registerLazySingleton(() => LocalSetupDatasource(db: getIt()));
  getIt.registerLazySingleton<SetupRepo>(
    () => SetupRepoImpl(
      datasource: getIt(),
      clinicRules: getIt(),
      addressLang: () => Intl.getCurrentLocale().split(RegExp('[-_]')).first,
    ),
  );
  getIt.registerLazySingleton(() => WatchSetupStatusUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetSetupDismissedUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetSetupPageUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetClinicKindUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => AcceptSetupDefaultUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FinishSetupUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveClinicIdentityUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPracticeCountsUsecase(repo: getIt()));
  // Setup guide: branches and PCs (specs/012 US3)
  getIt.registerLazySingleton<BranchRepo>(
    () => BranchRepoImpl(
      local: LocalBranchDatasource(db: getIt()),
      remote: SupabaseBranchRemote(pool: getIt<MemberSessionPool>()),
      identity: getIt(),
    ),
  );
  getIt.registerLazySingleton(() => WatchBranchesWithDevicesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ManageBranchUsecase(repo: getIt()));
  // Setup guide: staff readiness (specs/012 US8).
  getIt.registerLazySingleton<ReadinessRemote>(() => SupabaseReadinessRemote(pool: getIt()));
  getIt.registerLazySingleton<StaffReadinessRepo>(
    () => StaffReadinessRepoImpl(
      remote: getIt(),
      settings: LocalDeviceSettingsDatasource(db: getIt()),
      identity: getIt(),
    ),
  );
  getIt.registerLazySingleton(() => WatchStaffReadinessUsecase(repo: getIt()));
  // Clinic rules (slice 004)
  getIt.registerLazySingleton<ClinicRulesRepo>(
    () => ClinicRulesRepoImpl(db: getIt(), remote: getIt(), identity: getIt()),
  );
  getIt.registerLazySingleton(() => WatchClinicRulesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveClinicRulesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ClinicRulesWatcher(watchClinicRules: getIt(), db: getIt()));
  getIt.registerLazySingleton(() => ClinicHoursWatcher(db: getIt()));
  getIt.registerLazySingleton(() => AppConfigWatcher(database: getIt()));
  // slice 010 booking
  getIt.registerLazySingleton(
    () => LocalDeskDatasource(db: getIt(), clock: getIt(), identity: getIt()),
  );
  getIt.registerLazySingleton<DeskRepository>(() => DeskRepositoryImpl(getIt()));
  // Staff tasks and reminder calls (beta)
  getIt.registerLazySingleton(
    () => LocalTasksDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<TasksRepo>(() => TasksRepoImpl(getIt()));
  getIt.registerLazySingleton(() => WatchRoutinesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchStaffTasksUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchTaskPeopleUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveStaffTaskUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveRoutineUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetRoutineActiveUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => CancelStaffTaskUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MarkTaskUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => LocalDutiesDatasource(db: getIt(), clock: getIt(), identity: getIt()),
  );
  getIt.registerLazySingleton<DutiesRepository>(() => DutiesRepositoryImpl(getIt()));
  getIt.registerLazySingleton(() => WatchDeskDutiesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecordReminderCallUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecordMessageOutcomeUsecase(repo: getIt()));
  // Calls after a change (a doctor not available): synced to every PC, on "Do now".
  getIt.registerLazySingleton(
    () => LocalCallItemsDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<CallItemsRepo>(() => CallItemsRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton(() => WatchBranchCallItemsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorDayCallItemsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => OpenCallItemsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAbsenceCallsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MarkCallGroupUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecordCallTryUsecase(repo: getIt()));
  getIt.registerLazySingleton<RoomRepository>(
    () => RoomRepositoryImpl(
      db: getIt(),
      desk: getIt(),
      identity: getIt(),
      clock: getIt(),
      policy: getIt(),
    ),
  );
  getIt.registerLazySingleton(
    () => LocalConflictsDatasource(
      db: getIt(),
      identity: getIt(),
      clock: getIt(),
      settings: (String branchId) =>
          getIt<PolicyRepository>().watchFor(branchId: branchId, doctorId: ''),
    ),
  );
  getIt.registerLazySingleton<ConflictsRepository>(() => ConflictsRepositoryImpl(getIt()));
  getIt.registerLazySingleton<PolicyRepository>(
    () => PolicyRepositoryImpl(
      db: getIt(),
      remote: SupabasePolicyRemote(pool: getIt<MemberSessionPool>()),
      identity: getIt(),
    ),
  );
  getIt.registerLazySingleton<OnlinePresetRemote>(
    () => SupabaseOnlinePresetRemote(pool: getIt<MemberSessionPool>(), identity: getIt()),
  );
  // Booking (slice 004)
  getIt.registerLazySingleton(
    () => LocalBookingDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<BookingRepo>(() => BookingRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton<AppointmentStoryRepo>(
    () => AppointmentStoryRepoImpl(datasource: AppointmentStoryDatasource(db: getIt())),
  );
  getIt.registerLazySingleton(() => WatchAppointmentStoryUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchBookingSettingsUsecase(repo: getIt(), rules: getIt()));
  getIt.registerLazySingleton(() => WatchFreeTimesUsecase(repo: getIt(), settings: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorHoursUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => AdviseVisitKindUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadCheckoutFollowUpUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => BookAppointmentUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => BookPeriodUsecase(repo: getIt(), policies: getIt()));
  getIt.registerLazySingleton(() => WatchResolvedPolicyUsecase(policies: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorPeriodsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RescheduleAppointmentUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => CancelAppointmentUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => AnswerRequestUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MarkNoShowUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecordConfirmCallUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDayCalendarUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorWeekUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorDayUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchConfirmListUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientAppointmentsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchClashesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDayChoicesUsecase(repo: getIt(), settings: getIt()));
  getIt.registerLazySingleton(
    () => ClashWatcher(
      identity: getIt(),
      clock: getIt(),
      watchClashesUsecase: getIt(),
      raiseAlertUsecase: getIt(),
    ),
  );
  // Queue (slice 004)
  getIt.registerLazySingleton(
    () => LocalQueueDatasource(
      db: getIt(),
      identity: getIt(),
      clock: getIt(),
      numbering: getIt(),
      hooks: getIt<LocalBillingDatasource>(),
    ),
  );
  getIt.registerLazySingleton<QueueRepo>(() => QueueRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton(() => WatchArrivalsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchQueueUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchWaitingCountsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchQueueMovesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ReconcileTicketsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ClosePastDaysUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ArriveUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => AddWalkInUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => UndoArrivalUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => CallNextUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetTicketStageUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RoomStepUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => UndoRoomUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => NotHereUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LastStepUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => UndoLastStepUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MoveTicketUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetUrgentUsecase(repo: getIt()));
  // The call bar: who was sent in, read from the local data.
  getIt.registerLazySingleton(() => LocalCallInfoDatasource(db: getIt()));
  getIt.registerLazySingleton<CallInfoRepo>(() => CallInfoRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton(() => LoadCallInfoUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => WatchDoctorBusyUsecase(
      repo: getIt(),
      booking: getIt(),
      freeTimes: getIt(),
      settings: getIt(),
    ),
  );
  getIt.registerLazySingleton(
    () => RegionLanguage(
      db: getIt(),
      settings: LocalDeviceSettingsDatasource(db: getIt()),
    ),
  );
  getIt.registerLazySingleton(
    () => MemberLanguage(
      db: getIt(),
      settings: LocalDeviceSettingsDatasource(db: getIt()),
      // The language is saved with the member's account, so it follows them to every PC.
      saveToAccount: (String memberId, String? tag) async => (await getIt<SetMyLanguageUsecase>()(
        params: SetMyLanguageParams(memberId: memberId, tag: tag),
      )).isRight(),
    ),
  );
  // "My panel" (the member's own details, language and gender).
  getIt.registerLazySingleton<MyPanelRepo>(
    () => MyPanelRepoImpl(db: getIt(), pool: getIt<MemberSessionPool>()),
  );
  getIt.registerLazySingleton(() => WatchMyProfileUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetMyGenderUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetMyLanguageUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => LogoCache(
      db: getIt(),
      settings: LocalDeviceSettingsDatasource(db: getIt()),
      download: (String path) => getIt<BillingRemote>().downloadLogo(
        memberId: getIt<CurrentIdentity>().memberId,
        path: path,
      ),
    ),
  );
  // Billing (slice 005)
  getIt.registerLazySingleton<BillingRemote>(() => SupabaseBillingRemote(pool: getIt()));
  getIt.registerLazySingleton(
    () => LocalCashDatasource(
      db: getIt(),
      identity: getIt(),
      clock: getIt(),
      serverTime: ServerTimeService(db: getIt()),
    ),
  );
  getIt.registerLazySingleton(
    () => LocalBillingDatasource(
      db: getIt(),
      identity: getIt(),
      clock: getIt(),
      numbering: getIt(),
      cashDay: getIt<LocalCashDatasource>(),
    ),
  );
  // Today screen (slice 006)
  getIt.registerLazySingleton(
    () => LocalTodayDatasource(db: getIt(), identity: getIt(), clock: getIt()),
  );
  getIt.registerLazySingleton<TodayRepo>(() => TodayRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton(() => WatchTodayScreenUsecase(repo: getIt()));
  // Guided steps engine (specs/013): flows as data, ticks shared by every PC, the Help switch.
  getIt.registerLazySingleton(() => LocalGuideDatasource(db: getIt(), identity: getIt()));
  getIt.registerLazySingleton<GuideRepo>(
    () => GuideRepoImpl(
      local: getIt(),
      remote: SupabaseHelpRemote(pool: getIt<MemberSessionPool>()),
      identity: getIt(),
      clock: getIt(),
    ),
  );
  getIt.registerLazySingleton(() => LoadFlowsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchGuideMarksUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchGuideSettingsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchOthersPermissionsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchHelpUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetHelpUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => NoteHelpDayUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => HelpNoteShownUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => HelpMode());
  // Expenses (specs/014): categories, templates and insert-only expenses.
  getIt.registerLazySingleton(() => LocalExpensesDatasource(db: getIt(), identity: getIt()));
  // Bill photos (specs/014 R7): kept on this PC, sent to `clinic-files` when online.
  getIt.registerLazySingleton(
    () => UploadQueue(
      db: getIt(),
      pool: getIt<MemberSessionPool>(),
      clock: getIt(),
      memberId: () {
        try {
          return getIt<CurrentIdentity>().memberId;
        } on Object {
          return null;
        }
      },
    ),
  );
  getIt.registerLazySingleton<ExpensesRepo>(() => ExpensesRepoImpl(local: getIt(), clock: getIt()));
  getIt.registerLazySingleton(() => WatchExpenseCategoriesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveExpenseCategoryUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ReorderExpenseCategoriesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchExpenseAccountsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchOpenExpenseDayUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchExpensesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecordExpenseUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ReverseExpenseUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecentPayeesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MyCategoryUseUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchExpenseTemplatesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchRecordedTemplatesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveExpenseTemplateUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchMonthRowsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchRecordVatUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAccountExpensesUsecase(repo: getIt()));
  // Vendors and labs (accounts round): cards, bills on account, payments are expenses.
  getIt.registerLazySingleton(() => LocalVendorsDatasource(db: getIt(), identity: getIt()));
  getIt.registerLazySingleton<VendorsRepo>(() => VendorsRepoImpl(local: getIt(), clock: getIt()));
  getIt.registerLazySingleton(() => WatchVendorsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchVendorTotalsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveVendorUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchVendorBillsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchVendorPaymentsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecordVendorBillUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ReverseVendorBillUsecase(repo: getIt()));
  // Doctor pay (specs/015): plans, rules, shift marks, insert-only earnings and money rows.
  getIt.registerLazySingleton(
    () => LocalDoctorPayDatasource(
      db: getIt(),
      identity: getIt(),
      clock: getIt(),
      // A doctor's own PC has no payments: "still to come" is worked out on the server.
      remoteOwed: (String doctorId) async {
        final CurrentIdentity who = getIt<CurrentIdentity>();
        final SupabaseClient? client = getIt<MemberSessionPool>().clientFor(who.memberId);
        if (client == null) {
          throw StateError('offline');
        }
        final Object? rows = await client
            .rpc(
              'doctor_owed_lines',
              params: <String, dynamic>{'p_org': who.orgId, 'p_doctor': doctorId},
            )
            .timeout(const Duration(seconds: 8));
        return <Map<String, dynamic>>[
          if (rows is List)
            for (final Object? r in rows)
              if (r is Map) Map<String, dynamic>.from(r),
        ];
      },
      remoteSetLongMode: (String? mode) async {
        final CurrentIdentity who = getIt<CurrentIdentity>();
        final SupabaseClient? client = getIt<MemberSessionPool>().clientFor(who.memberId);
        if (client == null) {
          throw StateError('offline');
        }
        await client
            .rpc(
              'set_doctor_long_mode',
              params: <String, dynamic>{'p_org': who.orgId, 'p_mode': mode},
            )
            .timeout(const Duration(seconds: 8));
      },
      // Long treatments (specs/032 §E): the server books them by the case's earning mode.
      remoteCaseDues: (String doctorId) async {
        final CurrentIdentity who = getIt<CurrentIdentity>();
        final SupabaseClient? client = getIt<MemberSessionPool>().clientFor(who.memberId);
        if (client == null) {
          throw StateError('offline');
        }
        final Object? row = await client
            .rpc(
              'doctor_case_dues',
              params: <String, dynamic>{'p_org': who.orgId, 'p_doctor': doctorId},
            )
            .timeout(const Duration(seconds: 8));
        return row is Map ? Map<String, dynamic>.from(row) : <String, dynamic>{};
      },
    ),
  );
  getIt.registerLazySingleton<DoctorPayRepo>(() => DoctorPayRepoImpl(local: getIt()));
  // The clinic of the member at work names the earning ids, so it is read when used.
  getIt.registerFactory(() => DoctorPayCalculator(orgId: getIt<CurrentIdentity>().orgId));
  getIt.registerLazySingleton(() => WatchPayPlansUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPayRulesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorEarningsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorMoneyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchShiftsWorkedUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchLastPayoutUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchStatementUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorBalancesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SavePayPlanUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SavePayRuleUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RemovePayRuleUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MarkShiftUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => UndoShiftUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecordDoctorMoneyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WriteEarningsUsecase(repo: getIt()));
  // Doctor pay screens (specs/015 US3–US5): current plans, line names, shift period, print header.
  getIt.registerLazySingleton<DoctorPayLookup>(
    () => DoctorPayLookupImpl(db: getIt(), logo: getIt<LogoCache>()),
  );
  getIt.registerLazySingleton(() => WatchCurrentPlansUsecase(lookup: getIt()));
  getIt.registerLazySingleton(() => LoadLineLabelsUsecase(lookup: getIt()));
  getIt.registerLazySingleton(() => FindShiftPeriodUsecase(lookup: getIt()));
  getIt.registerLazySingleton(() => LoadPayDocHeaderUsecase(lookup: getIt()));
  // Doctor pay links (specs/015 T023, T028, T029, T056): lab bills, backfill, month shares.
  getIt.registerLazySingleton(() => LocalPayLinksDatasource(db: getIt(), identity: getIt()));
  getIt.registerLazySingleton<PayLinksRepo>(() => PayLinksRepoImpl(local: getIt()));
  getIt.registerLazySingleton(() => WatchLinkableLinesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => PreviewBackfillUsecase(repo: getIt(), pay: getIt()));
  getIt.registerLazySingleton(() => ApplyBackfillUsecase(repo: getIt(), pay: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorsWithoutPlanUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorSharesUsecase(repo: getIt()));
  // Cash day (slice 006)
  getIt.registerLazySingleton<CashRepo>(
    () => CashRepoImpl(
      datasource: getIt(),
      logo: getIt<LogoCache>(),
      accountMoney: SupabaseAccountMoneyRemote(pool: getIt()),
    ),
  );
  getIt.registerLazySingleton(() => LoadAccountTotalsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchOpenDayUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchCashDaysUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadCashDayUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => BuildClosingReportUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchCashAccountsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchCashSettingsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => PreviousClosingUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => OpenCashDayUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => CloseCashDayUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => CloseOtherPcDayUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => TransferCashUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ReverseTransferUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveCashAccountUsecase(repo: getIt()));
  getIt.registerLazySingleton<BillingRepo>(
    () => BillingRepoImpl(
      datasource: getIt(),
      remote: getIt(),
      identity: getIt(),
      logo: getIt<LogoCache>(),
    ),
  );
  getIt.registerLazySingleton(() => WatchPaymentMethodsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientBalanceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientMoneyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchReviewFlagsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ResolveAutoChargesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ResolveListPriceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecordVisitAndBillUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => CollectUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => UploadLogoUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAllDiagnosesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveDiagnosisUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientDiagnosesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecordBalanceReminderUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => TakeDepositUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => VoidInvoiceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RefundUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchMoneySettingsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchRolesMoneyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SavePaymentMethodUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetMethodDestinationUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ReorderPaymentMethodsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveRoleMoneyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => BuildReceiptUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadMoneySettingsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadClinicCurrencyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadBookedItemUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadDiscountLimitUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDiagnosesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => DecideReviewFlagUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => BuildVisitSlipUsecase(repo: getIt()));
  // slice 008 licence
  final LicenceWriteGuard guard = writeGuard ?? LicenceWriteGuard();
  getIt.registerSingleton<LicenceWriteGuard>(guard);
  getIt.registerLazySingleton(() => DocumentPrinter(canPrint: () => guard.view.canPrint));
  // Reports (specs/015 US6): read-only, over the synced local tables.
  getIt.registerLazySingleton(
    () => LocalReportsDatasource(
      db: getIt(),
      pay: getIt(),
      settings: LocalDeviceSettingsDatasource(db: getIt()),
    ),
  );
  getIt.registerLazySingleton<ReportsRepo>(() => ReportsRepoImpl(local: getIt()));
  getIt.registerLazySingleton(() => WatchReportUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDailySummaryUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadReportOptionsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDaysClosedUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SeenNoticesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MarkNoticesSeenUsecase(repo: getIt()));
  // Reports › Money at a glance and Visits not invoiced (accounts round 2).
  getIt.registerLazySingleton(
    () => LocalMoneyGlanceDatasource(db: getIt(), reports: getIt<LocalReportsDatasource>()),
  );
  getIt.registerLazySingleton<MoneyGlanceRepo>(() => MoneyGlanceRepoImpl(local: getIt()));
  getIt.registerLazySingleton(() => WatchMoneyGlanceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchNotInvoicedUsecase(repo: getIt()));
  getIt.registerSingleton<LicenceRecheck>(LicenceRecheck());
  getIt.registerLazySingleton(
    () => LicenceLocalDatasource(db: getIt(), orgId: () => getIt<CurrentIdentity>().orgId),
  );
  getIt.registerLazySingleton<LicenceRepository>(
    () => LicenceRepositoryImpl(local: getIt<LicenceLocalDatasource>()),
  );
  getIt.registerLazySingleton(
    () => TrustedClock(
      // Built on the PC's own time: the trusted clock is what ClockService reads, so it cannot read itself.
      pcNow: () => LicenceClockDebug.apply(_pcClock()),
      store: getIt<LicenceLocalDatasource>(),
    ),
  );
  getIt.registerLazySingleton(() => RecordServerContact(clock: getIt(), repo: getIt()));
  getIt.registerLazySingleton(() => RunWaits(db: getIt(), clock: getIt<TrustedClock>()));
  getIt.registerLazySingleton(
    () => SecurityEventsWriter(db: getIt(), clock: getIt(), identity: getIt<CurrentIdentity>()),
  );
  getIt.registerLazySingleton(() => ClockHealth(clock: getIt<TrustedClock>(), guard: guard));
  getIt.registerLazySingleton(() => TickTrustedClock(clock: getIt()));
  getIt.registerLazySingleton(() => CheckReminder(repo: getIt()));
  getIt.registerLazySingleton(() => MarkReminded(repo: getIt()));
  getIt.registerLazySingleton(
    () => OpenRenewalContact(
      launch: (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
    ),
  );
  getIt.registerLazySingleton(() => WatchLicenceHistory(repo: getIt()));
  // Settings › Help and support (migration 20270511010000_support_settings).
  getIt.registerLazySingleton<SupportRepo>(
    () => SupportRepoImpl(local: LocalSupportDatasource(db: getIt())),
  );
  getIt.registerLazySingleton(() => WatchSupportUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => OpenSupportUsecase(
      launch: (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
    ),
  );
  getIt.registerLazySingleton(
    () => WatchLicence(
      repo: getIt(),
      clock: getIt(),
      zone: () => ClinicTime.clinicZone,
      dayChangeHour: () => getIt<ClinicRulesWatcher>().current.dayChangeHour,
      canManageClinic: () =>
          identity is SessionIdentity && (identity.member?.can(Permission.settingsClinic) ?? false),
      ticks: Stream<Object?>.periodic(const Duration(minutes: 1)),
      recheck: getIt<LicenceRecheck>().stream,
      // A build that syncs holds a signed lease: the version gate owns the offline rule (its period is set in the
      // console, migration 20270512010000).
      offlineByGate: () => getIt.isRegistered<GateRecheck>(),
    ),
  );
  getIt.registerLazySingleton(
    () => LicenceCubit(
      watch: getIt<WatchLicence>(),
      tick: getIt<TickTrustedClock>(),
      onView: guard.update,
    ),
  );
  // Roles and limits (slice 007)
  getIt.registerLazySingleton(() => LocalRolesDatasource(db: getIt()));
  getIt.registerLazySingleton<RolesRemote>(
    () => SupabaseRolesRemote(pool: getIt<MemberSessionPool>()),
  );
  getIt.registerLazySingleton<RolesRepo>(
    () => RolesRepoImpl(local: getIt(), remote: getIt(), identity: getIt()),
  );
  getIt.registerLazySingleton(() => WatchRolesUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => SaveRoleUsecase(repo: getIt(), member: () => getIt<SessionIdentity>().member),
  );
  getIt.registerLazySingleton(
    () => CopyRoleUsecase(repo: getIt(), member: () => getIt<SessionIdentity>().member),
  );
  getIt.registerLazySingleton(
    () => DeleteRoleReassignUsecase(repo: getIt(), member: () => getIt<SessionIdentity>().member),
  );
  getIt.registerLazySingleton(
    () => SetMemberRoleUsecase(repo: getIt(), member: () => getIt<SessionIdentity>().member),
  );
  // slice 007 use cases (audit)
  getIt.registerLazySingleton(() => AuditLocal(db: getIt()));
  getIt.registerLazySingleton(
    () => WatchAuditUsecase(local: getIt(), member: () => getIt<SessionIdentity>().member),
  );
  getIt.registerLazySingleton(() => ListAuditMembersUsecase(local: getIt()));
  // slice 007 use cases (approvals)
  getIt.registerLazySingleton(() => ApprovalsLocal(db: getIt(), clock: getIt()));
  getIt.registerLazySingleton<ApprovalsRepo>(
    () => ApprovalsRepoImpl(local: getIt(), identity: getIt()),
  );
  getIt.registerLazySingleton(
    () => PinLock(
      db: getIt(),
      clock: getIt(),
      waits: getIt<RunWaits>(),
      events: getIt<SecurityEventsWriter>(),
      author: () =>
          getIt.isRegistered<SessionIdentity>() ? getIt<SessionIdentity>().member?.memberId : null,
    ),
  );
  getIt.registerLazySingleton(
    () =>
        WatchPendingApprovalsUsecase(repo: getIt(), member: () => getIt<SessionIdentity>().member),
  );
  getIt.registerLazySingleton(() => WatchApprovalsForEntityUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ListApproversUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => RequestApprovalUsecase(
      repo: getIt(),
      now: () => getIt<ClockService>().now(),
      timezone: () => getIt<ClinicRulesWatcher>().current.timezone,
      dayChangeHour: () => getIt<ClinicRulesWatcher>().current.dayChangeHour,
    ),
  );
  getIt.registerLazySingleton(
    () => ApproveWithPinUsecase(
      repo: getIt(),
      lock: getIt(),
      hasher: const PinHasher(),
      policy: () => getIt<ClinicRulesWatcher>().current.approval,
      expired: _approvalExpired,
    ),
  );
  getIt.registerLazySingleton(
    () => DecideApprovalUsecase(
      repo: getIt(),
      member: () => getIt<SessionIdentity>().member,
      policy: () => getIt<ClinicRulesWatcher>().current.approval,
      deviceId: () => getIt<CurrentIdentity>().deviceId,
      approve: true,
      expired: _approvalExpired,
    ),
    instanceName: 'approve',
  );
  getIt.registerLazySingleton(
    () => DecideApprovalUsecase(
      repo: getIt(),
      member: () => getIt<SessionIdentity>().member,
      policy: () => getIt<ClinicRulesWatcher>().current.approval,
      deviceId: () => getIt<CurrentIdentity>().deviceId,
      approve: false,
      expired: _approvalExpired,
    ),
    instanceName: 'reject',
  );
  getIt.registerLazySingleton(
    () => CancelApprovalUsecase(repo: getIt(), member: () => getIt<SessionIdentity>().member),
  );
  getIt.registerLazySingleton(
    () => ApprovalAsker(
      request: getIt(),
      watchForEntity: getIt(),
      cancel: getIt(),
      listApprovers: getIt(),
      approveWithPin: getIt(),
      policy: () => getIt<ClinicRulesWatcher>().current.approval,
      memberId: () => getIt<SessionIdentity>().member?.memberId,
    ),
  );
  // Catalog (slice 003)
  getIt.registerLazySingleton<PresetRepo>(() => PresetRepoImpl(source: getIt()));
  getIt.registerLazySingleton<CatalogRepo>(() => CatalogRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton<CatalogSetupRepo>(() => CatalogSetupRepoImpl(datasource: getIt()));
  // Doctors (slice 003)
  getIt.registerLazySingleton<DoctorsRepo>(() => DoctorsRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton<DoctorDayRepo>(() => DoctorDayRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton<AbsenceRepo>(
    () => AbsenceRepoImpl(
      datasource: getIt(),
      decisions: getIt(),
      substitutesSource: getIt(),
      changes: getIt(),
      shifts: getIt(),
    ),
  );
  getIt.registerLazySingleton<MoneyTasksRepo>(() => MoneyTasksRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton<PatientsRepo>(() => PatientsRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton<PatientFilterRepo>(() => PatientFilterRepoImpl(datasource: getIt()));
  // slice 009 patients
  getIt.registerLazySingleton<MergeRepo>(() => MergeRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton<LeadsRepo>(() => LeadsRepoImpl(local: getIt()));
  getIt.registerLazySingleton<JourneysRepo>(() => JourneysRepoImpl(local: getIt()));
  getIt.registerLazySingleton<TimelineRepo>(() => TimelineRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton<ProfileRepo>(() => ProfileRepoImpl(datasource: getIt()));
  getIt.registerLazySingleton<AlertsRepo>(() => AlertsRepoImpl(service: getIt()));
  getIt.registerLazySingleton(
    () => TestClinicDatasource(
      db: getIt(),
      identity: getIt(),
      clock: getIt(),
      presets: getIt(),
      catalog: getIt(),
      doctors: getIt(),
      booking: getIt(),
      queue: getIt(),
      billing: getIt(),
      cash: getIt<LocalCashDatasource>(),
    ),
  );
  getIt.registerLazySingleton<SampleDataRepo>(
    () => SampleDataRepoImpl(datasource: getIt(), testClinic: getIt()),
  );

  // ======================= Use cases ======================
  // Auth and devices
  getIt.registerLazySingleton(() => WatchRegistrationUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FetchBranchesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RegisterDeviceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => HasPracticeDataUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SignInUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => DiscardSignInUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchSignedInMembersUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetPinUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => UnlockUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ChangeOwnPasswordUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchIdleLockMinutesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SignOutOfThisPcUsecase(repo: getIt()));
  // Catalog (slice 003)
  getIt.registerLazySingleton(() => WatchDepartmentsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchServicesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchNeedingPriceCountUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadPresetUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ApplyPresetUsecase(repo: getIt()));
  // Catalog in the setup guide (specs/012 US4, US5)
  getIt.registerLazySingleton(() => WatchCatalogSetupUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => TickSpecialtyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => UntickSpecialtyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => TurnOnDepartmentUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RenameCatalogItemUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetCatalogItemActiveUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => AddDiagnosisUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPriceExceptionCountsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => const PlanSetAllUsecase());
  // Doctors (slice 003)
  getIt.registerLazySingleton(() => WatchDoctorsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => WatchOfferedServicesUsecase(doctorsRepo: getIt(), catalogRepo: getIt()),
  );
  getIt.registerLazySingleton(() => SaveDoctorUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetDoctorActiveUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetDoctorFollowUpUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetServiceRuleUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetDoctorPriceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchOwnPricesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SavePeriodUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => EndPeriodUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => CopyPeriodUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveDatedScheduleUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchSchedulesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPeriodsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchClinicCalendarUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchBranchesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchTodayUsecase(repo: getIt(), clock: getIt()));
  // Doctor absence (specs/011, first slice)
  getIt.registerLazySingleton(() => WatchDayBoardUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecordAbsenceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAbsenceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAbsenceAffectedUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDoctorAbsencesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ChangeAbsenceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => EndAbsenceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveShiftChangeUsecase(repo: getIt(), policy: getIt()));
  getIt.registerLazySingleton(() => PreviewShiftChangeUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => DecideAbsenceRowUsecase(repo: getIt(), policy: getIt(), price: getIt()),
  );
  getIt.registerLazySingleton(
    () => DecideSameForAllUsecase(repo: getIt(), decide: getIt(), places: getIt()),
  );
  getIt.registerLazySingleton(() => UndoAbsenceDecisionUsecase(repo: getIt(), policy: getIt()));
  getIt.registerLazySingleton(() => SubstituteOptionsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetDoctorDayStatusUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RecordPastVisitUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MarkDoctorArrivedUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetDoctorDayStatusesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => PaidForUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () =>
        SettleMoneyUsecase(tasks: getIt(), refund: getIt(), voidInvoice: getIt(), deposit: getIt()),
  );
  getIt.registerLazySingleton(() => SaveMoneyTaskUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchBranchMoneyTasksUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientMoneyTasksUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FinishMoneyTaskUsecase(repo: getIt(), settle: getIt()));
  getIt.registerLazySingleton(() => DropMoneyTaskUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAffectedUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => NextFreePlacesUsecase(policy: getIt(), freeTimes: getIt(), periods: getIt()),
  );
  getIt.registerLazySingleton(
    () => ApplyAbsenceUsecase(
      repo: getIt(),
      policy: getIt(),
      freeTimes: getIt(),
      periods: getIt(),
      reschedule: getIt(),
      cancel: getIt(),
      book: getIt(),
      bookPeriod: getIt(),
      undoArrival: getIt(),
    ),
  );
  getIt.registerLazySingleton(() => WatchBranchWeekUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetBranchPriceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ResolvePriceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchItemPricesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAllServiceRulesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetClinicPriceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => const PlanBulkChangeUsecase());
  getIt.registerLazySingleton(() => ApplyBulkChangeUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPriceHistoryUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchClinicCurrencyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveServiceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveDepartmentUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetServiceActiveUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetDepartmentActiveUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetDepartmentFollowUpUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetSpecialtyConsultPriceUsecase(repo: getIt()));
  // Sync
  getIt.registerLazySingleton(() => WatchSyncStatusUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchSyncIssuesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RetrySyncIssueUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => DiscardSyncIssueUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => DismissSyncIssuesUsecase(repo: getIt()));
  // Staff and clinic settings
  getIt.registerLazySingleton(() => WatchStaffUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => CreateStaffMemberUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ResetStaffPasswordUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetStaffActiveUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetStaffRoleUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetStaffGenderUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SignInLockedUsecase(repo: getIt()));
  // Settings › Devices (review D item 19).
  getIt.registerLazySingleton<DevicesRepo>(
    () => DevicesRepoImpl(pool: getIt<MemberSessionPool>(), identity: getIt<CurrentIdentity>()),
  );
  getIt.registerLazySingleton(() => ListDevicesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RenameDeviceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RemoveDeviceUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => UnlockSignInUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetStaffDoctorUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetStaffAssistsDoctorUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetStaffPermissionsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchClinicUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetIdleLockMinutesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => GetStorageUsageUsecase(repo: getIt()));
  // Settings
  getIt.registerLazySingleton(() => WatchThemeModeUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetThemeModeUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchDisplaySizeUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetDisplaySizeUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchEffectsSettingUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetEffectsSettingUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchReduceMotionUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetReduceMotionUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAutoEffectsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveAutoEffectsUsecase(repo: getIt()));
  // Calling patients aloud
  getIt.registerLazySingleton(() => WatchTtsSettingsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveTtsSettingsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchTtsStatusUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => StartTtsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => DownloadVoicesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => CancelVoiceDownloadUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => AutoDownloadVoicesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => InstallVoiceFromFileUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => AnnounceCallUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SpeakTextUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => PreviewSpeechUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => StopSpeechUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchCorrectionsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SaveCorrectionUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RemoveCorrectionUsecase(repo: getIt()));
  // Alerts
  getIt.registerLazySingleton(() => WatchAlertsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RaiseAlertUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MarkAlertsReadUsecase(repo: getIt()));
  // Sample data (development tools)
  getIt.registerLazySingleton(() => LoadSamplePatientsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => ClearSamplePatientsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FillTestClinicUsecase(repo: getIt()));
  // Patients
  getIt.registerLazySingleton(() => WatchPatientsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFilteredPatientsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadPatientFilterOptionsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchSavedPatientViewsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SavePatientViewsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFamilyMembersUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchFamilyBalancesUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientHistoryUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => FindPatientsByPhoneUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => RegisterPatientUsecase(
      repo: getIt(),
      idPolicy: () {
        final ClinicRules r = getIt<ClinicRulesWatcher>().current;
        return (rule: CountryProfile.of(r.country).nationalId, mode: r.patients.nationalIdCheck);
      },
    ),
  );
  getIt.registerLazySingleton(() => FindPatientsByNationalIdUsecase(repo: getIt()));
  getIt.registerLazySingleton(
    () => UpdatePatientUsecase(
      repo: getIt(),
      clock: getIt(),
      idPolicy: () {
        final ClinicRules r = getIt<ClinicRulesWatcher>().current;
        return (rule: CountryProfile.of(r.country).nationalId, mode: r.patients.nationalIdCheck);
      },
    ),
  );
  // slice 009 patients
  getIt.registerLazySingleton(() => PreviewMergeUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadTimelinePageUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => MergePatientsUsecase(repo: getIt()));
  // specs/016 US2: leads and journeys
  getIt.registerLazySingleton(() => FindLeadOnPhoneUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SimilarLeadsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LinkLeadUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LinkGoesNowUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchLeadLinkWaitingUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchCameFromUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchLeadCountUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchReadyCountsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchJourneysUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LoadJourneySubjectsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => OpenJourneyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetJourneyStageUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => JoinFamilyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => LeaveFamilyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetGuardianUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientAlertsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPayerUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPayersUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchConsentsUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => AddAlertUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => EditAlertUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => RemoveAlertUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => KeepPregnancyUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetPayerUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SavePayerUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchAllPayersUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => PayerUseUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => SetConsentUsecase(repo: getIt()));
  getIt.registerLazySingleton(() => WatchPatientProfileUsecase(repo: getIt()));
}

/// A member whose saved sign-in the server ended (password changed or reset) must not go on working
/// with the PIN alone: nothing they do could reach the clinic, and the next download would undo it
/// on screen. Marks them at start-up and whenever a session is lost; the lock screen then asks for
/// the password once.
Future<void> _watchEndedSignIns() async {
  final MemberSessionPool pool = getIt<MemberSessionPool>();
  final MainSessionDatasource sessions = getIt<MainSessionDatasource>();
  Future<void> mark(String memberId) async {
    try {
      await sessions.markSessionEnded(memberId);
    } on Object {
      AppLogger.error('marking an ended sign-in failed');
    }
  }

  pool.sessionLost.listen((String id) => unawaited(mark(id)));
  try {
    for (final String id in await sessions.savedMemberIds()) {
      if (pool.clientFor(id) == null) {
        await mark(id);
      }
    }
  } on Object {
    AppLogger.error('checking saved sign-ins failed');
  }
}

/// Builds and starts the sync pieces. Only in a build that knows the sync service URL
/// ([AppEnv.isSyncConfigured]); without it the app runs fully local, as before.
Future<void> startSync() async {
  final AppDatabase db = getIt<AppDatabase>();
  if (!AppEnv.isSyncConfigured || db is! PowerSyncAppDatabase) {
    return;
  }
  final MemberSessionPool pool = getIt<MemberSessionPool>();
  final SessionIdentity identity = getIt<SessionIdentity>();
  final SyncCredentials credentials = SyncCredentials(
    pool: pool,
    endpoint: AppEnv.powerSyncUrl,
    candidateMemberIds: () async {
      final List<String> ids = <String>[if (identity.member != null) identity.member!.memberId];
      final List<Map<String, Object?>> rows = await db.getAll(
        'SELECT id FROM member_sessions ORDER BY last_unlock_at DESC',
      );
      for (final Map<String, Object?> r in rows) {
        final String id = r['id']! as String;
        if (!ids.contains(id)) {
          ids.add(id);
        }
      }
      return ids;
    },
  );
  final UploadRemote remote = SupabaseUploadRemote(pool: pool);
  final ServerTimeService serverTime = ServerTimeService(
    db: db,
    // A server contact re-anchors the licence clock, then the licence is worked out again.
    onContact: (DateTime seen) => unawaited(
      getIt<RecordServerContact>()(params: seen).then((_) {
        getIt<LicenceRecheck>().trigger();
        getIt<ClockHealth>().evaluate();
        // Every contact renews the signed offline lease (at most every 30 minutes while all is well).
        unawaited(getIt<AppGateCubit>().refreshQuietly());
      }),
    ),
  );
  _registerAppGate(db: db, pool: pool);
  final SynapseConnector connector = SynapseConnector(
    credentials: credentials,
    remote: remote,
    issues: SyncIssuesStore(db: db),
    serverTime: serverTime,
    hasSession: (String id) => pool.clientFor(id) != null,
    onSessionMissing: (String id) => unawaited(getIt<MainSessionDatasource>().markSessionEnded(id)),
    canWrite: () => getIt<LicenceWriteGuard>().view.canWrite,
    // The version gate: a blocked build sends nothing and parks nothing; its queue waits for the update.
    uploadsPaused: () {
      final GateLock lock = getIt<AppGateCubit>().state.gate.lock;
      return lock == GateLock.version || lock == GateLock.install;
    },
    onVersionRefused: () => unawaited(getIt<AppGateCubit>().refreshQuietly()),
    // Readiness D2: a turned-off member's waiting money goes up through someone signed in here.
    // QA fix B: a wrong-PIN note about someone with no session on this PC goes up under another signed-in member.
    noteCarrierFor: (String authorId) async {
      for (final String id in pool.memberIds) {
        if (id != authorId && pool.clientFor(id) != null) {
          return id;
        }
      }
      return null;
    },
    carrierFor: (String authorId) async {
      final DbRow? m = await db.getOptional(
        'SELECT is_active FROM ${Tables.members} WHERE id = ?',
        <Object?>[authorId],
      );
      final Object? active = m?['is_active'];
      if (m == null || active == 1 || active == true) {
        return null;
      }
      for (final String id in pool.memberIds) {
        if (id != authorId && pool.clientFor(id) != null) {
          return id;
        }
      }
      return null;
    },
  );
  final SyncController controller = SyncController(
    database: db.powerSync,
    connector: connector,
    watchRegistrationUsecase: getIt(),
    watchSignedInMembersUsecase: getIt(),
    remote: remote,
    credentials: credentials,
    serverTime: serverTime,
    sessionLost: pool.sessionLost,
    clinicWatch: ClinicWatch(
      clinicExists: supabaseClinicExists(() => pool.anonymousClient),
      // The clinic was deleted on the server: nothing of it may stay on this PC. The notice is
      // set first so the sign-in screen explains why it appears.
      wipe: (String clinicName) async {
        final MainDeviceDatasource device = getIt<MainDeviceDatasource>();
        await getIt<ClinicClosedNotice>().show(clinicName);
        await device.clearPracticeData();
        await device.clearRegistration();
        await pool.forgetAll();
      },
    ),
    // Review D item 19: this PC was removed from the clinic: the same wipe, with its own notice.
    onRevoked: (String clinicName) async {
      final MainDeviceDatasource device = getIt<MainDeviceDatasource>();
      await getIt<ClinicClosedNotice>().show(clinicName, pcRemoved: true);
      await device.clearPracticeData();
      await device.clearRegistration();
      await pool.forgetAll();
    },
    // QA round D: the clinic switched web access off: this browser is erased too, with its own notice.
    onWebOff: (String clinicName) async {
      final MainDeviceDatasource device = getIt<MainDeviceDatasource>();
      await getIt<ClinicClosedNotice>().show(clinicName, webOff: true);
      await device.clearPracticeData();
      await device.clearRegistration();
      await pool.forgetAll();
    },
    pcNow: _pcClock,
  );
  getIt<IssueReplayerRef>().current = connector;
  getIt.registerSingleton<ServerTimeService>(serverTime);
  getIt.registerSingleton<SyncController>(controller);
  // While the PC clock is wrong the banner asks the server again every minute (review D item 23).
  getIt<ClockHealth>().recheck = controller.checkServerTime;
  await controller.start();
  // Bill photos go up while the sync connection is up (specs/014 T034).
  getIt<UploadQueue>().start();
}

/// A request has run out by the clinic's own clock, day-change hour and expiry policy.
bool _approvalExpired(Approval a) {
  final ClinicRules r = getIt<ClinicRulesWatcher>().current;
  final ClinicNow n = ClinicTime.at(getIt<ClockService>().now().toUtc(), r.timezone);
  return ApprovalRules.isExpired(
    a,
    n.date.add(Duration(minutes: n.minutes)),
    r.dayChangeHour,
    r.approval,
  );
}

/// The PC's own time: the raw clock under the trusted one (tests may register any ClockService).
DateTime _pcClock() {
  final ClockService c = getIt<ClockService>();
  return c is TrustedClockService ? c.pcNow() : c.now();
}

/// The version gate and the signed offline lease (migration 20270512010000_app_version_gate). Only in a build that
/// syncs: a build without the server has no lease to hold and is never locked by it.
void _registerAppGate({required AppDatabase db, required MemberSessionPool pool}) {
  getIt.registerSingleton<GateRecheck>(GateRecheck());
  getIt.registerLazySingleton<AppGateRepository>(
    () => AppGateRepositoryImpl(
      local: AppGateLocalDatasource(db: db),
      remote: AppGateRemote(
        client: () async {
          final String? me = getIt<SessionIdentity>().member?.memberId;
          for (final String id in <String>[?me, ...pool.memberIds]) {
            final SupabaseClient? c = pool.clientFor(id);
            if (c != null) {
              return c;
            }
          }
          return null;
        },
      ),
    ),
  );
  getIt.registerLazySingleton<LeaseVerifier>(Ed25519LeaseVerifier.new);
  GateRegistration? registration() {
    final DeviceRegistrationEntity? r = getIt<RegistrationGate>().value;
    return r == null ? null : (deviceId: r.deviceId, orgId: r.orgId);
  }

  getIt.registerLazySingleton(
    () => WatchAppGateUsecase(
      repo: getIt(),
      verifier: getIt(),
      clock: getIt<TrustedClock>(),
      registration: registration,
      version: AppEnv.appVersion,
      platform: AppEnv.platformName,
      ticks: Stream<Object?>.periodic(const Duration(minutes: 1)),
      recheck: getIt<GateRecheck>().stream,
    ),
  );
  getIt.registerLazySingleton(
    () => RefreshAppLeaseUsecase(
      repo: getIt(),
      verifier: getIt(),
      registration: registration,
      version: AppEnv.appVersion,
      platform: AppEnv.platformName,
      probe: InstallSourceProbeImpl(),
      lastLease: () => getIt<AppGateCubit>().state.gate.lease,
      nonceOf: InstallSourceProbeImpl.integrityNonce,
    ),
  );
  getIt.registerLazySingleton(() => DismissGateNoticeUsecase(repo: getIt()));
  getIt.registerLazySingleton<AppUpdater>(
    () => AppUpdaterImpl(
      launch: (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
      // The clock's highest time and the database are saved before the installer replaces the app.
      beforeQuit: () async {
        await getIt<TickTrustedClock>()(params: const NoParams());
        await db.close();
      },
    ),
  );
  getIt.registerLazySingleton(
    () => AppGateCubit(
      watch: getIt<WatchAppGateUsecase>(),
      refresh: getIt<RefreshAppLeaseUsecase>(),
      dismiss: getIt<DismissGateNoticeUsecase>(),
      updater: getIt<AppUpdater>(),
      version: AppEnv.appVersion,
      platform: AppEnv.platformName,
      support: LocalSupportDatasource(db: db).watchSupport(),
      onRefreshed: getIt<GateRecheck>().trigger,
      contact: () => getIt<SyncController>().checkServerTime(),
      launch: (Uri uri) async {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      },
    ),
  );
}
