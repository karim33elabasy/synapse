import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/audit_strings.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/policy_strings.dart';
import 'package:synapse/core/strings/roles_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';

/// Settings home. Everyone sees "This PC"; Staff and Clinic show for those with the permission.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    this.canManageStaff = false,
    this.canEditClinic = false,
    this.canReview = false,
    this.canViewAudit = false,
    this.canBookingSettings = false,
    super.key,
  });

  /// `staff.manage` and `settings.clinic` of the member working now (the server checks again).
  final bool canManageStaff;
  final bool canEditClinic;
  final bool canReview;
  final bool canViewAudit;
  final bool canBookingSettings;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(title: SettingsStrings.title.tr()),
        Align(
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
                      leading: const Icon(AppIcons.checkCircle, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.setup),
                    ),
                  AppListTile(
                    key: const ValueKey<String>('settings_this_pc'),
                    title: DevicesStrings.thisPcTitle.tr(),
                    leading: const Icon(AppIcons.pc, size: 20),
                    trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                    onPressed: () => context.go(AppRoutes.thisPc),
                  ),
                  AppListTile(
                    key: const ValueKey<String>('settings_licence'),
                    title: LicenceStrings.pageEntry.tr(),
                    leading: const Icon(AppIcons.privacy, size: 20),
                    trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                    onPressed: () => context.go(AppRoutes.settingsLicence),
                  ),
                  AppListTile(
                    key: const ValueKey<String>('settings_catalog'),
                    title: CatalogStrings.title.tr(),
                    leading: const Icon(AppIcons.settings, size: 20),
                    trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                    onPressed: () => context.go(AppRoutes.catalog),
                  ),
                  if (canManageStaff)
                    AppListTile(
                      key: const ValueKey<String>('settings_staff'),
                      title: SettingsStrings.staff.tr(),
                      leading: const Icon(AppIcons.family, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.staff),
                    ),
                  if (canManageStaff)
                    AppListTile(
                      key: const ValueKey<String>('settings_roles'),
                      title: RolesStrings.rolesTitle.tr(),
                      leading: const Icon(AppIcons.checkCircle, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.settingsRoles),
                    ),
                  if (canViewAudit)
                    AppListTile(
                      key: const ValueKey<String>('settings_audit'),
                      title: AuditStrings.auditTitle.tr(),
                      leading: const Icon(AppIcons.calendar, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.settingsAudit),
                    ),
                  if (canEditClinic)
                    AppListTile(
                      key: const ValueKey<String>('settings_clinic'),
                      title: SettingsStrings.clinic.tr(),
                      leading: const Icon(AppIcons.settings, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.clinicSettings),
                    ),
                  if (canReview)
                    AppListTile(
                      key: const ValueKey<String>('settings_review'),
                      title: BillingStrings.reviewTitle.tr(),
                      leading: const Icon(AppIcons.checkCircle, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.review),
                    ),
                  if (canEditClinic)
                    AppListTile(
                      key: const ValueKey<String>('settings_money'),
                      title: MoneySettingsStrings.entry.tr(),
                      leading: const Icon(AppIcons.wallet, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.moneySettings),
                    ),
                  if (canBookingSettings)
                    AppListTile(
                      key: const ValueKey<String>('settings_booking'),
                      title: BookingPolicyStrings.bpTitle.tr(),
                      leading: const Icon(AppIcons.calendar, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.settingsBooking),
                    ),
                  if (canEditClinic)
                    AppListTile(
                      key: const ValueKey<String>('settings_policy'),
                      title: PolicyStrings.policyTitle.tr(),
                      leading: const Icon(AppIcons.checkCircle, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.settingsPolicy),
                    ),
                  if (canEditClinic)
                    AppListTile(
                      key: const ValueKey<String>('settings_patient_rules'),
                      title: PatientsStrings.rulesEntry.tr(),
                      leading: const Icon(AppIcons.patients, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.patientRulesSettings),
                    ),
                  if (canEditClinic)
                    AppListTile(
                      key: const ValueKey<String>('settings_payers'),
                      title: PatientsStrings.payersEntry.tr(),
                      leading: const Icon(AppIcons.wallet, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.payersSettings),
                    ),
                  if (canEditClinic)
                    AppListTile(
                      key: const ValueKey<String>('settings_flags'),
                      title: PatientsStrings.flagsEntry.tr(),
                      leading: const Icon(AppIcons.pulse, size: 20),
                      trailing: Icon(AppIcons.chevronEnd(context), size: 18),
                      onPressed: () => context.go(AppRoutes.flagsSettings),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
