import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/strings/ai_agent_strings.dart';
import 'package:synapse/core/strings/audit_strings.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/policy_strings.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/strings/roles_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/strings/support_strings.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';

/// Settings home. Everyone sees "This PC"; Staff and Clinic show for those with the permission.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    this.canManageStaff = false,
    this.canEditRoles,
    this.canManageDevices = false,
    this.canEditClinic = false,
    this.canReview = false,
    this.canCashDaysReport = false,
    this.canViewAudit = false,
    this.canBookingSettings = false,
    this.canExpenses = false,
    this.canMessages = false,
    this.canTags = false,
    this.canMessagingRules = false,
    this.canAds = false,
    this.canSites = false,
    super.key,
  });

  /// `staff.manage` and `settings.clinic` of the member working now (the server checks again).
  final bool canManageStaff;

  /// `roles.edit` (review D item 21): Settings › Roles; null follows [canManageStaff].
  final bool? canEditRoles;

  /// `devices.manage` (review D item 19): Settings › Devices.
  final bool canManageDevices;
  final bool canEditClinic;
  final bool canReview;

  /// `cash.manage` without `reports.view`: the Cash days report, so a cashier reads the days without the
  /// whole Reports tab (QA fix B, F24).
  final bool canCashDaysReport;
  final bool canViewAudit;
  final bool canBookingSettings;

  /// Records, manages or oversees expenses (Settings › Expenses; read-only without `expenses.manage`).
  final bool canExpenses;

  /// Settings › Messages: `settings.clinic` or `inbox.view` (specs/016).
  final bool canMessages;

  /// Settings › Tags: `tags.manage` (specs/016 US3).
  final bool canTags;

  /// Settings › Messaging rules: `automation.view` (edited with `automation.manage`, specs/017).
  final bool canMessagingRules;

  /// Settings › Ads: `settings.clinic` or `reports.money_ads` (specs/018).
  final bool canAds;

  /// Settings › Websites: `sites.view` (specs/024).
  final bool canSites;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(title: SettingsStrings.title.tr()),
        // Every entry carries a line saying what is inside, so the list scrolls on a short window.
        Flexible(
          child: SingleChildScrollView(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                child: AppCard(
                  padding: const EdgeInsets.all(AppSizes.s8),
                  child: Column(
                    children: <Widget>[
                      if (canEditClinic)
                        AppListTile(
                          key: const ValueKey<String>('settings_setup'),
                          title: SetupStrings.menuEntry.tr(),
                          description: SettingsStrings.descHomeSetup.tr(),
                          leading: const Icon(AppIcons.checkCircle, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.setup),
                        ),
                      AppListTile(
                        key: const ValueKey<String>('settings_this_pc'),
                        title: DevicesStrings.thisPcTitle.tr(),
                        description: SettingsStrings.descHomeThisPc.tr(),
                        leading: const Icon(AppIcons.pc, size: 20),
                        trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                        onPressed: () => context.go(AppRoutes.thisPc),
                      ),
                      AppListTile(
                        key: const ValueKey<String>('settings_licence'),
                        title: LicenceStrings.pageEntry.tr(),
                        description: SettingsStrings.descHomeLicence.tr(),
                        leading: const Icon(AppIcons.privacy, size: 20),
                        trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                        onPressed: () => context.go(AppRoutes.settingsLicence),
                      ),
                      AppListTile(
                        key: const ValueKey<String>('settings_support'),
                        title: SupportStrings.title.tr(),
                        description: SupportStrings.entryDesc.tr(),
                        leading: const Icon(AppIcons.lifeBuoy, size: 20),
                        trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                        onPressed: () => context.go(AppRoutes.settingsSupport),
                      ),
                      AppListTile(
                        key: const ValueKey<String>('settings_catalog'),
                        title: CatalogStrings.title.tr(),
                        description: SettingsStrings.descHomeCatalog.tr(),
                        leading: const Icon(AppIcons.settings, size: 20),
                        trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                        onPressed: () => context.go(AppRoutes.catalog),
                      ),
                      if (canManageStaff)
                        AppListTile(
                          key: const ValueKey<String>('settings_staff'),
                          title: SettingsStrings.staff.tr(),
                          description: SettingsStrings.descHomeStaff.tr(),
                          leading: const Icon(AppIcons.family, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.staff),
                        ),
                      if (canEditRoles ?? canManageStaff)
                        AppListTile(
                          key: const ValueKey<String>('settings_roles'),
                          title: RolesStrings.rolesTitle.tr(),
                          description: SettingsStrings.descHomeRoles.tr(),
                          leading: const Icon(AppIcons.checkCircle, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.settingsRoles),
                        ),
                      if (canManageDevices)
                        AppListTile(
                          key: const ValueKey<String>('settings_devices'),
                          title: DevicesStrings.manageTitle.tr(),
                          description: DevicesStrings.manageHome.tr(),
                          leading: const Icon(AppIcons.pc, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.settingsDevices),
                        ),
                      if (canViewAudit)
                        AppListTile(
                          key: const ValueKey<String>('settings_audit'),
                          title: AuditStrings.auditTitle.tr(),
                          description: SettingsStrings.descHomeAudit.tr(),
                          leading: const Icon(AppIcons.calendar, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.settingsAudit),
                        ),
                      if (canEditClinic)
                        AppListTile(
                          key: const ValueKey<String>('settings_clinic'),
                          title: SettingsStrings.clinic.tr(),
                          description: SettingsStrings.descHomeClinic.tr(),
                          leading: const Icon(AppIcons.settings, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.clinicSettings),
                        ),
                      if (canMessages)
                        AppListTile(
                          key: const ValueKey<String>('settings_messages'),
                          title: InboxStrings.settingsTitle.tr(),
                          description: InboxStrings.settingsHomeDesc.tr(),
                          leading: const Icon(AppIcons.chat, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.messagesSettings),
                        ),
                      if (canMessages)
                        AppListTile(
                          key: const ValueKey<String>('settings_ai_agent'),
                          title: AiAgentStrings.agentEntry.tr(),
                          description: AiAgentStrings.entryDesc.tr(),
                          leading: const Icon(AppIcons.chat, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.settingsAiAgent),
                        ),
                      if (canMessages)
                        AppListTile(
                          key: const ValueKey<String>('settings_comments'),
                          title: AiAgentStrings.commentsTitle.tr(),
                          description: AiAgentStrings.commentsEntryDesc.tr(),
                          leading: const Icon(AppIcons.megaphone, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.comments),
                        ),
                      if (canEditClinic)
                        AppListTile(
                          key: const ValueKey<String>('settings_channels'),
                          title: AiAgentStrings.channelsTitle.tr(),
                          description: AiAgentStrings.channelsEntryDesc.tr(),
                          leading: const Icon(AppIcons.link, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.settingsChannels),
                        ),
                      if (canSites)
                        AppListTile(
                          key: const ValueKey<String>('settings_sites'),
                          title: SitesStrings.title.tr(),
                          description: SitesStrings.homeDesc.tr(),
                          leading: const Icon(AppIcons.language, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.sitesSettings),
                        ),
                      if (canMessagingRules)
                        AppListTile(
                          key: const ValueKey<String>('settings_messaging_rules'),
                          title: AutomationStrings.rulesTitle.tr(),
                          description: AutomationStrings.rulesDesc.tr(),
                          leading: const Icon(AppIcons.automation, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.messagingRules),
                        ),
                      if (canAds)
                        AppListTile(
                          key: const ValueKey<String>('settings_ads'),
                          title: AdCashStrings.settingsTitle.tr(),
                          description: AdCashStrings.settingsListDesc.tr(),
                          leading: const Icon(AppIcons.megaphone, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.adsSettings),
                        ),
                      if (canReview)
                        AppListTile(
                          key: const ValueKey<String>('settings_review'),
                          title: BillingStrings.reviewTitle.tr(),
                          description: SettingsStrings.descHomeReview.tr(),
                          leading: const Icon(AppIcons.checkCircle, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.review),
                        ),
                      if (canCashDaysReport)
                        AppListTile(
                          key: const ValueKey<String>('settings_cash_days_report'),
                          title: ReportStrings.cashDaysTitle.tr(),
                          description: SettingsStrings.descHomeCashDaysReport.tr(),
                          leading: const Icon(AppIcons.wallet, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.reportOf('cash_days')),
                        ),
                      if (canEditClinic)
                        AppListTile(
                          key: const ValueKey<String>('settings_money'),
                          title: MoneySettingsStrings.entry.tr(),
                          description: SettingsStrings.descHomeMoney.tr(),
                          leading: const Icon(AppIcons.wallet, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.moneySettings),
                        ),
                      if (canExpenses)
                        AppListTile(
                          key: const ValueKey<String>('settings_expenses'),
                          title: ExpenseStrings.settingsTitle.tr(),
                          description: ExpenseStrings.settingsHomeDesc.tr(),
                          leading: const Icon(AppIcons.wallet, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.expenseSettings),
                        ),
                      if (canBookingSettings)
                        AppListTile(
                          key: const ValueKey<String>('settings_booking'),
                          title: BookingPolicyStrings.bpTitle.tr(),
                          description: SettingsStrings.descHomeBooking.tr(),
                          leading: const Icon(AppIcons.calendar, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.settingsBooking),
                        ),
                      if (canEditClinic)
                        AppListTile(
                          key: const ValueKey<String>('settings_policy'),
                          title: PolicyStrings.policyTitle.tr(),
                          description: SettingsStrings.descHomePolicy.tr(),
                          leading: const Icon(AppIcons.checkCircle, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.settingsPolicy),
                        ),
                      if (canEditClinic)
                        AppListTile(
                          key: const ValueKey<String>('settings_patient_rules'),
                          title: PatientsStrings.rulesEntry.tr(),
                          description: SettingsStrings.descHomePatientRules.tr(),
                          leading: const Icon(AppIcons.patients, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.patientRulesSettings),
                        ),
                      if (canEditClinic)
                        AppListTile(
                          key: const ValueKey<String>('settings_payers'),
                          title: PatientsStrings.payersEntry.tr(),
                          description: SettingsStrings.descHomePayers.tr(),
                          leading: const Icon(AppIcons.wallet, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.payersSettings),
                        ),
                      if (canTags)
                        AppListTile(
                          key: const ValueKey<String>('settings_tags'),
                          title: TagStrings.title.tr(),
                          description: TagStrings.catalogueDesc.tr(),
                          leading: const Icon(AppIcons.tag, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.tagsSettings),
                        ),
                      if (canTags)
                        AppListTile(
                          key: const ValueKey<String>('settings_temperature'),
                          title: InboxStrings.termsTemperature.tr(),
                          description: InboxStrings.temperatureSettingsDesc.tr(),
                          leading: const Icon(AppIcons.hot, size: 20),
                          trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                          onPressed: () => context.go(AppRoutes.temperatureSettings),
                        ),
                      // Read-only for members without `settings.clinic` (specs/013 US6).
                      AppListTile(
                        key: const ValueKey<String>('settings_guided_steps'),
                        title: GuideStrings.settingsTitle.tr(),
                        description: GuideStrings.settingsHomeDesc.tr(),
                        leading: const Icon(AppIcons.tasks, size: 20),
                        trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                        onPressed: () => context.go(AppRoutes.guidedSteps),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
