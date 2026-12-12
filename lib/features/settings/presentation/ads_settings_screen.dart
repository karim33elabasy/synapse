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
import 'package:synapse/features/ad_cash/presentation/widgets/ads_connect_card.dart';
import 'package:synapse/features/settings/domain/entities/ads_settings.dart';
import 'package:synapse/features/settings/presentation/manager/ads_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/ads_settings_view.dart';

/// Settings › Ads (specs/018 T016, ui-contract "Settings › Ads"): the clinic's Meta ad account as the Synapse team
/// connected it (state, names, currency, zone, dataset, last spend update) and the owner's "Send outcomes to Meta"
/// switch. No token and no money here. Works offline.
class AdsSettingsScreen extends StatelessWidget {
  const AdsSettingsScreen({this.isOwner = false, this.onOpenMeta, super.key});

  /// `reports.money_ads` and the online ads actions are available: the owner chooses the ad accounts here
  /// (specs/029 US1). Needs an `AdsManagerCubit` above the screen.
  final bool isOwner;

  /// Opens the shared Meta connection (one sign-in for WhatsApp, the inbox and ads).
  final VoidCallback? onOpenMeta;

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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: AppSizes.s16,
                          children: <Widget>[
                            if (onOpenMeta != null)
                              AdsConnectCard(
                                connected: <ConnectedAdAccount>[
                                  for (final AdsAccount a in s.settings!.accounts)
                                    (metaAccountId: a.metaAccountId, name: a.name),
                                ],
                                isSample: s.settings!.connection == AdsConnection.sample,
                                isOwner: isOwner,
                                onOpenMeta: onOpenMeta!,
                              ),
                            AdsSettingsView(settings: s.settings!),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
