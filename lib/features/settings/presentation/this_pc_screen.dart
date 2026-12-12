import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/config/app_env.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/settings/domain/display_size.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/settings/manager/display_size_cubit.dart';
import 'package:synapse/core/settings/manager/effects_cubit.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_zoom.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/language_switcher.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/settings/presentation/manager/registration_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/sign_out_section.dart';

/// Facts about this PC (clinic, branch, name, code and app version), its display size, visual
/// effects and motion.
class ThisPcScreen extends StatelessWidget {
  const ThisPcScreen({this.showSignOut = false, super.key});

  /// True in the real app, where somebody is signed in and can sign out of this PC.
  final bool showSignOut;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          leading: AppIconButton(
            key: const ValueKey<String>('back_to_settings'),
            icon: AppIcons.back(context),
            tooltip: CommonStrings.back.tr(),
            onPressed: () => context.go(AppRoutes.settings),
          ),
          title: DevicesStrings.thisPcTitle.tr(),
          subtitle: DevicesStrings.thisPcIntro.tr(),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    BlocBuilder<RegistrationCubit, StreamState<DeviceRegistrationEntity?>>(
                      builder:
                          (BuildContext context, StreamState<DeviceRegistrationEntity?> state) {
                            if (state is! SuccessStreamState<DeviceRegistrationEntity?> ||
                                state.data == null) {
                              return const AppSkeleton(rows: 4);
                            }
                            return _FactsCard(registration: state.data!, showSignOut: showSignOut);
                          },
                    ),
                    const SizedBox(height: AppSizes.s16),
                    const ThisPcLanguageCard(),
                    const SizedBox(height: AppSizes.s16),
                    const _DisplaySizeCard(),
                    const SizedBox(height: AppSizes.s16),
                    const _EffectsCard(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The clinic, branch, name, code and version of this PC.
class _FactsCard extends StatelessWidget {
  const _FactsCard({required this.registration, required this.showSignOut});

  final DeviceRegistrationEntity registration;
  final bool showSignOut;

  @override
  Widget build(BuildContext context) {
    final DeviceRegistrationEntity r = registration;
    return AppCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppInfoRow(
            label: DevicesStrings.fieldsClinic.tr(),
            value: r.orgName.isEmpty ? '—' : r.orgName,
          ),
          AppInfoRow(
            label: DevicesStrings.fieldsBranch.tr(),
            value: r.branchName.isEmpty ? r.branchCode : r.branchName,
          ),
          AppInfoRow(label: DevicesStrings.fieldsPcName.tr(), value: r.deviceName),
          AppInfoRow(
            label: DevicesStrings.fieldsPcCode.tr(),
            value: '${r.branchCode}-${r.deviceCode}',
            ltrValue: true,
          ),
          AppInfoRow(
            label: DevicesStrings.fieldsVersion.tr(),
            value: AppEnv.appVersion,
            ltrValue: true,
          ),
          if (showSignOut) const SignOutSection(),
        ],
      ),
    );
  }
}

/// The language of the app (QA2 F60): the same choice as the Language button of the sign-in and lock
/// screens (Egyptian in female or male forms, Saudi, standard Arabic, English), so it is also found in
/// Settings. It is saved the way that button saves it.
class ThisPcLanguageCard extends StatelessWidget {
  const ThisPcLanguageCard({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLanguage current = AppLanguage.shown(context.locale);
    return AppCard(
      key: const ValueKey<String>('this_pc_language_card'),
      child: AppSelect<AppLanguage>(
        key: const ValueKey<String>('this_pc_language'),
        items: AppLanguage.values,
        labelOf: (AppLanguage l) => l.label,
        value: current,
        label: AuthStrings.panelLanguageLabel.tr(),
        placeholder: AuthStrings.panelLanguageLabel.tr(),
        help: AuthStrings.panelLanguageHelp.tr(),
        onChanged: (AppLanguage l) {
          if (l != current) {
            unawaited(LanguageSwitcher.choose(context, l));
          }
        },
      ),
    );
  }
}

/// How big everything is drawn on this PC (kept on this PC only). The size in use is marked,
/// also while nobody chose one (this PC's default).
class _DisplaySizeCard extends StatelessWidget {
  const _DisplaySizeCard();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const ValueKey<String>('this_pc_display_size'),
      child: AppSegmented<int>(
        label: DevicesStrings.thisPcDisplaySize.tr(),
        description: DevicesStrings.thisPcDisplaySizeDescription.tr(),
        help: DevicesStrings.thisPcDisplaySizeHelp.tr(),
        value: AppZoom.percentOf(context),
        segments: <AppSegment<int>>[
          for (final int p in DisplaySize.steps) AppSegment<int>(value: p, label: '$p%'),
        ],
        onChanged: (int p) => context.read<DisplaySizeCubit>().setSize(p),
      ),
    );
  }
}

/// How much glass, blur and glow this PC draws, and "Reduce motion" (kept on this PC only). Both
/// apply at once. While the choice is Automatic, the line under it says which level Automatic
/// is at and why.
class _EffectsCard extends StatelessWidget {
  const _EffectsCard();

  static String _word(EffectsLevel l) => switch (l) {
    EffectsLevel.full => DevicesStrings.thisPcEffectsFull.tr(),
    EffectsLevel.light => DevicesStrings.thisPcEffectsLight.tr(),
    EffectsLevel.off => DevicesStrings.thisPcEffectsOff.tr(),
  };

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EffectsCubit, EffectsState>(
      builder: (BuildContext context, EffectsState state) {
        final EffectsCubit cubit = context.read<EffectsCubit>();
        final String description = <String>[
          DevicesStrings.thisPcEffectsDescription.tr(),
          if (state.setting == EffectsSetting.auto)
            state.autoLevel == EffectsLevel.full
                ? DevicesStrings.thisPcEffectsAutoFull.tr()
                : DevicesStrings.thisPcEffectsAutoStepped.tr(
                    args: <String>[_word(state.autoLevel)],
                  ),
        ].join(' ');
        return AppCard(
          key: const ValueKey<String>('this_pc_effects'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s20,
            children: <Widget>[
              AppSegmented<EffectsSetting>(
                label: DevicesStrings.thisPcEffects.tr(),
                description: description,
                help: DevicesStrings.thisPcEffectsHelp.tr(),
                value: state.setting,
                segments: <AppSegment<EffectsSetting>>[
                  AppSegment<EffectsSetting>(
                    value: EffectsSetting.auto,
                    label: DevicesStrings.thisPcEffectsAuto.tr(),
                  ),
                  AppSegment<EffectsSetting>(
                    value: EffectsSetting.full,
                    label: DevicesStrings.thisPcEffectsFull.tr(),
                  ),
                  AppSegment<EffectsSetting>(
                    value: EffectsSetting.light,
                    label: DevicesStrings.thisPcEffectsLight.tr(),
                  ),
                  AppSegment<EffectsSetting>(
                    value: EffectsSetting.off,
                    label: DevicesStrings.thisPcEffectsOff.tr(),
                  ),
                ],
                onChanged: cubit.setSetting,
              ),
              AppCheckbox(
                key: const ValueKey<String>('this_pc_reduce_motion'),
                label: DevicesStrings.thisPcReduceMotion.tr(),
                description: DevicesStrings.thisPcReduceMotionDescription.tr(),
                help: DevicesStrings.thisPcReduceMotionHelp.tr(),
                value: state.reduceMotion,
                onChanged: cubit.setReduceMotion,
              ),
            ],
          ),
        );
      },
    );
  }
}
