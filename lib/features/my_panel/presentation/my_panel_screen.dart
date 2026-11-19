import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/role_names.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/strings/staff_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/guide/presentation/manager/help_cubit.dart';
import 'package:synapse/features/guide/presentation/widgets/help_switch.dart';
import 'package:synapse/features/my_panel/domain/my_profile.dart';
import 'package:synapse/features/my_panel/presentation/manager/my_panel_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/sign_out_section.dart';
import 'package:synapse/features/sign_in/presentation/widgets/failure_banner.dart';

/// "My panel": the member working now sees who they are signed in as, picks their language and
/// how the Egyptian Arabic speaks to them, changes their PIN or password, and switches user or
/// signs out. Opened from the account menu at the bottom of the side menu.
class MyPanelScreen extends StatelessWidget {
  const MyPanelScreen({
    this.registration,
    this.onChangePin,
    this.onChangePassword,
    this.onSwitchUser,
    this.showSignOut = false,
    super.key,
  });

  /// This PC's clinic and branch.
  final ValueListenable<DeviceRegistrationEntity?>? registration;
  final VoidCallback? onChangePin;
  final VoidCallback? onChangePassword;
  final VoidCallback? onSwitchUser;

  /// True where a sign-out cubit is provided (the real app).
  final bool showSignOut;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(title: AuthStrings.panelTitle.tr(), subtitle: AuthStrings.panelIntro.tr()),
        Expanded(
          child: BlocConsumer<MyPanelCubit, MyPanelState>(
            listenWhen: (MyPanelState a, MyPanelState b) => a.genderSaved != b.genderSaved,
            listener: (BuildContext context, MyPanelState state) => AppToast.show(
              context,
              message: AuthStrings.panelGenderSaved.tr(),
              tone: AppTone.success,
            ),
            builder: (BuildContext context, MyPanelState state) {
              final MyProfile? p = state.profile;
              if (state.loading || p == null) {
                return const AppSkeleton(rows: 6);
              }
              return SingleChildScrollView(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _about(context, p),
                        const SizedBox(height: AppSizes.s16),
                        _language(context, state, p),
                        const SizedBox(height: AppSizes.s16),
                        _security(context),
                        const SizedBox(height: AppSizes.s16),
                        _leave(context),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _section(BuildContext context, String title, List<Widget> children) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(title, style: context.type.title.copyWith(color: context.colors.textPrimary)),
          const SizedBox(height: AppSizes.s12),
          ...children,
        ],
      ),
    );
  }

  Widget _about(BuildContext context, MyProfile p) {
    final String role = p.roleName != null
        ? roleNameLabel(p.roleName!)
        : (p.roleKey == RoleKey.owner ? AuthStrings.rolesOwner : AuthStrings.rolesReceptionist)
              .tr();
    return _section(context, AuthStrings.panelAboutTitle.tr(), <Widget>[
      AppInfoRow(
        key: const ValueKey<String>('panel_name'),
        label: AuthStrings.panelName.tr(),
        value: p.displayName.isEmpty ? '—' : p.displayName,
      ),
      AppInfoRow(label: StaffStrings.fieldRole.tr(), value: role),
      if (registration != null)
        ValueListenableBuilder<DeviceRegistrationEntity?>(
          valueListenable: registration!,
          builder: (BuildContext context, DeviceRegistrationEntity? r, Widget? _) {
            final String branch = r == null
                ? '—'
                : (r.branchName.isEmpty ? r.branchCode : r.branchName);
            return AppInfoRow(label: DevicesStrings.fieldsBranch.tr(), value: branch);
          },
        ),
      AppInfoRow(
        label: StaffStrings.fieldSignIn.tr(),
        value: p.signInName.isEmpty ? '—' : p.signInName,
        ltrValue: true,
      ),
    ]);
  }

  Widget _language(BuildContext context, MyPanelState state, MyProfile p) {
    final AppLanguage current = AppLanguage.shown(context.locale);
    final MemberGender? shown = state.savingGender ?? p.gender;
    return _section(context, AuthStrings.panelLanguageTitle.tr(), <Widget>[
      AppSelect<AppLanguage>(
        key: const ValueKey<String>('panel_language'),
        items: AppLanguage.values,
        labelOf: (AppLanguage l) => l.label,
        value: current,
        label: AuthStrings.panelLanguageLabel.tr(),
        placeholder: AuthStrings.panelLanguageLabel.tr(),
        help: AuthStrings.panelLanguageHelp.tr(),
        onChanged: (AppLanguage l) {
          if (l != current) {
            LanguageSwitcher.choose(context, l);
          }
        },
      ),
      const SizedBox(height: AppSizes.s16),
      AppSegmented<MemberGender?>(
        key: const ValueKey<String>('panel_gender'),
        label: AuthStrings.panelAddressLabel.tr(),
        help: AuthStrings.panelAddressHelp.tr(),
        value: shown,
        onChanged: (MemberGender? g) {
          if (g != null) {
            context.read<MyPanelCubit>().setGender(g);
          }
        },
        segments: <AppSegment<MemberGender?>>[
          AppSegment<MemberGender?>(
            value: MemberGender.female,
            label: AuthStrings.panelAddressFemale.tr(),
          ),
          AppSegment<MemberGender?>(
            value: MemberGender.male,
            label: AuthStrings.panelAddressMale.tr(),
          ),
        ],
      ),
      // "Help: explain each step" (specs/013 US5), where the signed-in session provides it.
      if (context.read<HelpCubit?>() != null) ...<Widget>[
        const SizedBox(height: AppSizes.s16),
        const HelpSwitch(),
      ],
      if (state.failure != null) ...<Widget>[
        const SizedBox(height: AppSizes.s12),
        FailureBanner(failure: state.failure!),
      ],
    ]);
  }

  Widget _security(BuildContext context) {
    final AppColors c = context.colors;
    return _section(context, AuthStrings.panelSignInTitle.tr(), <Widget>[
      Wrap(
        spacing: AppSizes.s12,
        runSpacing: AppSizes.s12,
        children: <Widget>[
          if (onChangePin != null)
            AppButton(
              key: const ValueKey<String>('panel_change_pin'),
              label: AuthStrings.menuChangePin.tr(),
              icon: AppIcons.lock,
              variant: AppButtonVariant.secondary,
              onPressed: onChangePin,
            ),
          if (onChangePassword != null)
            AppButton(
              key: const ValueKey<String>('panel_change_password'),
              label: AuthStrings.panelChangePassword.tr(),
              icon: AppIcons.password,
              variant: AppButtonVariant.secondary,
              onPressed: onChangePassword,
            ),
        ],
      ),
      const SizedBox(height: AppSizes.s8),
      Text(
        AuthStrings.panelPasswordHelp.tr(),
        style: context.type.caption.copyWith(color: c.textSecondary),
      ),
    ]);
  }

  Widget _leave(BuildContext context) {
    final AppColors c = context.colors;
    return _section(context, AuthStrings.panelLeaveTitle.tr(), <Widget>[
      Text(
        AuthStrings.panelLeaveHelp.tr(),
        style: context.type.body.copyWith(color: c.textSecondary),
      ),
      if (onSwitchUser != null) ...<Widget>[
        const SizedBox(height: AppSizes.s12),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton(
            key: const ValueKey<String>('panel_switch_user'),
            label: AuthStrings.menuSwitchUser.tr(),
            icon: AppIcons.userSwitch,
            variant: AppButtonVariant.secondary,
            onPressed: onSwitchUser,
          ),
        ),
      ],
      if (showSignOut) const SignOutSection(),
    ]);
  }
}
