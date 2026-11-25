import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/settings/presentation/manager/ads_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/ads_settings_view.dart';

/// Settings › Ads (specs/018 T016, ui-contract "Settings › Ads"): the clinic's Meta ad account as the Synapse team
/// connected it (state, names, currency, zone, dataset, last spend update) and the owner's "Send outcomes to Meta"
/// switch. No token and no money here. Works offline.
class AdsSettingsScreen extends StatelessWidget {
  const AdsSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AdsSettingsCubit, AdsSettingsState>(
      buildWhen: (AdsSettingsState a, AdsSettingsState b) =>
          a.loaded != b.loaded || a.settings != b.settings,
      builder: (BuildContext context, AdsSettingsState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(
            leading: AppIconButton(
              key: const ValueKey<String>('back_to_settings'),
              icon: AppIcons.back(context),
              tooltip: CommonStrings.back.tr(),
              onPressed: () => context.go(AppRoutes.settings),
            ),
            title: AdCashStrings.settingsTitle.tr(),
            subtitle: AdCashStrings.settingsSubtitle.tr(),
            help: AdCashStrings.settingsConnectionHelp.tr(),
          ),
          Expanded(
            child: !s.loaded
                ? const AppSkeleton(rows: 5)
                : s.settings == null
                ? AppEmptyState(
                    icon: AppIcons.megaphone,
                    title: AdCashStrings.emptyNotConnected.tr(),
                    body: AdCashStrings.settingsNotConnectedBody.tr(),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
                    child: Align(
                      alignment: AlignmentDirectional.topStart,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                        child: AdsSettingsView(settings: s.settings!),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
