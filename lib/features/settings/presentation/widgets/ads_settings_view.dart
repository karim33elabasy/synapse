import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/domain/entities/ads_settings.dart';
import 'package:synapse/features/settings/presentation/manager/ads_settings_cubit.dart';

/// The body of Settings › Ads (specs/018 ui-contract): the connection's state with its reason in words, the ad
/// accounts with currency and time zone, the dataset, the last spend update, and the owner's "Send outcomes to
/// Meta" switch. No token field and no money (US1-5). Everything but the switch is the Synapse team's.
class AdsSettingsView extends StatelessWidget {
  const AdsSettingsView({required this.settings, super.key});

  final AdsSettings settings;

  static const Map<String, String> _reasons = <String, String>{
    'token_expired': AdCashStrings.reasonTokenExpired,
    'token_revoked': AdCashStrings.reasonTokenRevoked,
    'no_ads_read': AdCashStrings.reasonNoAdsRead,
    'no_events_permission': AdCashStrings.reasonNoEventsPermission,
    'account_not_assigned': AdCashStrings.reasonAccountNotAssigned,
    'dataset_not_found': AdCashStrings.reasonDatasetNotFound,
  };

  static (String, AppTone) _chip(AdsConnection c) => switch (c) {
    AdsConnection.notConnected => (AdCashStrings.stateNotConnected, AppTone.neutral),
    AdsConnection.connected => (AdCashStrings.stateConnected, AppTone.success),
    AdsConnection.sample => (AdCashStrings.stateSample, AppTone.info),
    AdsConnection.broken => (AdCashStrings.stateBroken, AppTone.danger),
  };

  Widget _readOnly(String label, String value, String help) => Row(
    spacing: AppSizes.s8,
    children: <Widget>[
      Expanded(
        child: AppInfoRow(label: label, value: value),
      ),
      AppInfoTip(title: label, body: help),
    ],
  );

  Future<void> _switch(BuildContext context, AdsSettingsCubit cubit, bool on) async {
    if (on) {
      // Turning it on asks once and names what is shared (ui-contract).
      final bool ok = await showAppConfirm(
        context,
        title: AdCashStrings.sendOutcomesConfirmTitle.tr(),
        body: AdCashStrings.sendOutcomesConfirmBody.tr(),
        confirmLabel: AdCashStrings.sendOutcomesConfirmYes.tr(),
        cancelLabel: CommonStrings.cancel.tr(),
      );
      if (!ok || !context.mounted) {
        return;
      }
    }
    final bool saved = await cubit.setSendOutcomes(on: on);
    if (!context.mounted) {
      return;
    }
    AppToast.show(
      context,
      message: saved
          ? (on ? AdCashStrings.sendOutcomesSaved : AdCashStrings.sendOutcomesOff).tr()
          : (cubit.state.failure?.messageKey ?? 'errors.generic').tr(),
      tone: saved ? AppTone.success : AppTone.danger,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AdsSettingsCubit cubit = context.read<AdsSettingsCubit>();
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = context.locale.languageCode;
    final AdsSettings s = settings;
    final (String chipKey, AppTone tone) = _chip(s.connection);
    final String? reason = s.connection == AdsConnection.broken ? _reasons[s.brokenReason] : null;
    final String notYet = AdCashStrings.settingsNotYet.tr();
    final bool busy = context.select((AdsSettingsCubit x) => x.state.busy);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Text(AdCashStrings.settingsConnection.tr(), style: t.title),
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Text(
                AdCashStrings.settingsState.tr(),
                style: t.body.copyWith(color: c.textSecondary),
              ),
              AppStatusChip(
                key: const ValueKey<String>('ads_state'),
                label: chipKey.tr(),
                tone: tone,
              ),
              const Spacer(),
              AppInfoTip(
                title: AdCashStrings.settingsConnection.tr(),
                body: AdCashStrings.settingsConnectionHelp.tr(),
              ),
            ],
          ),
          if (reason != null) Text(reason.tr(), style: t.body.copyWith(color: c.danger)),
          if (s.connection == AdsConnection.notConnected)
            Text(
              AdCashStrings.settingsNotConnectedBody.tr(),
              style: t.caption.copyWith(color: c.textMuted),
            ),
          _readOnly(
            AdCashStrings.settingsAccounts.tr(),
            s.accounts.isEmpty
                ? notYet
                : s.accounts
                      .map(
                        (AdsAccount a) => AdCashStrings.settingsAccountLine.tr(
                          args: <String>[a.name, a.currency, a.timezoneName],
                        ),
                      )
                      .join('\n'),
            AdCashStrings.settingsAccountsHelp.tr(),
          ),
          _readOnly(
            AdCashStrings.settingsDataset.tr(),
            s.datasetName ?? s.datasetId ?? notYet,
            AdCashStrings.settingsDatasetHelp.tr(),
          ),
          _readOnly(
            AdCashStrings.settingsLastPull.tr(),
            s.lastPullAt == null ? notYet : AppFormat.dateTime(s.lastPullAt!, lang),
            AdCashStrings.settingsLastPullHelp.tr(),
          ),
          Container(height: 1, color: c.border),
          AppCheckbox(
            key: const ValueKey<String>('ads_send_outcomes'),
            value: s.sendOutcomes,
            label: AdCashStrings.sendOutcomes.tr(),
            description: AdCashStrings.sendOutcomesDesc.tr(),
            help: AdCashStrings.sendOutcomesHelp.tr(),
            onChanged: cubit.canSend && !busy
                ? (bool v) => unawaited(_switch(context, cubit, v))
                : null,
          ),
          if (s.offUntilTurnedOn)
            Text(
              AdCashStrings.sendOutcomesGulf.tr(),
              style: t.caption.copyWith(color: c.textSecondary),
            ),
          if (!cubit.canSend)
            Text(
              AdCashStrings.sendOutcomesOwnerOnly.tr(),
              style: t.caption.copyWith(color: c.textMuted),
            ),
          if (s.testMode)
            Text(AdCashStrings.testMode.tr(), style: t.caption.copyWith(color: c.info)),
        ],
      ),
    );
  }
}
