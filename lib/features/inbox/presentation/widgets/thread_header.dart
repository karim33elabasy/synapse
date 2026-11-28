import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/messaging/window_rules.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_lead_chip.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/core/widgets/app_window_chip.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/presentation/widgets/channel_chip.dart';
import 'package:synapse/features/inbox/presentation/widgets/inbox_labels.dart';

/// The top of a thread: who (opens the profile), temperature, WhatsApp on the number, the ad
/// line, then the window strip (and the free window beside it after an ad; its countdown is what the 72-hour race
/// runs against), then the flows the person is inside (specs/017). **Back** on one pane,
/// **Details** where the person pane is not shown beside the thread.
class ThreadHeader extends StatelessWidget {
  const ThreadHeader({
    required this.conversation,
    required this.window,
    this.onBack,
    this.onDetails,
    this.onOpenProfile,
    this.flows,
    super.key,
  });

  final ConversationEntity conversation;
  final WindowState window;
  final VoidCallback? onBack;
  final VoidCallback? onDetails;
  final VoidCallback? onOpenProfile;

  /// The flows the person is inside ("In: 72-hour race · step 3" with **Stop**, specs/017 T032).
  final Widget? flows;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final ConversationEntity cv = conversation;
    final AppTemperature? temp = InboxLabels.temperature(cv.temperature);
    final String? name = cv.name;
    final TextStyle nameStyle = t.subtitle.copyWith(color: c.textPrimary);
    final Widget who = name == null
        ? AppPhoneText(cv.address, style: nameStyle)
        : Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: nameStyle);
    final AppWindowChip free = AppWindowChip(state: window, kind: AppWindowKind.free);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSizes.s16,
        AppSizes.s12,
        AppSizes.s16,
        AppSizes.s12,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              if (onBack != null)
                AppButton(
                  key: const ValueKey<String>('inbox_back'),
                  label: InboxStrings.threadBack.tr(),
                  icon: AppIcons.back(context),
                  variant: AppButtonVariant.ghost,
                  onPressed: onBack,
                ),
              Expanded(
                child: Row(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    Flexible(
                      child: onOpenProfile == null
                          ? who
                          : AppPressable(
                              onPressed: onOpenProfile,
                              radius: AppSizes.rSm,
                              semanticLabel: name ?? cv.address,
                              builder: (BuildContext context, PressState s) => who,
                            ),
                    ),
                    if (cv.isLead) const AppLeadChip(),
                    if (cv.channel.isMeta) ChannelChip(cv.channel),
                    if (temp != null) AppTemperatureChip(temp, reason: InboxLabels.reasonLine(cv)),
                    if (!cv.channel.isMeta)
                      AppStatusChip(
                        label: InboxLabels.waState(cv.waState),
                        tone: switch (cv.waState) {
                          WaState.confirmed => AppTone.success,
                          WaState.none => AppTone.danger,
                          WaState.unknown => AppTone.neutral,
                        },
                        icon: cv.waState == WaState.confirmed ? AppIcons.check : null,
                      ),
                  ],
                ),
              ),
              if (onDetails != null)
                AppButton(
                  key: const ValueKey<String>('inbox_details'),
                  label: InboxStrings.threadDetails.tr(),
                  icon: AppIcons.details,
                  variant: AppButtonVariant.secondary,
                  onPressed: onDetails,
                ),
            ],
          ),
          if (temp != null && cv.ratingSource != null && InboxLabels.reasonLine(cv) != null)
            Text(
              InboxLabels.reasonLine(cv)!,
              key: const ValueKey<String>('inbox_reason_line'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.caption.copyWith(color: c.textSecondary),
            ),
          if (cv.adHeadline != null)
            Row(
              spacing: AppSizes.s4,
              children: <Widget>[
                Flexible(
                  child: Text(
                    InboxStrings.threadFromAd.tr(args: <String>[cv.adHeadline!]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(color: c.textMuted),
                  ),
                ),
                AppInfoTip(body: InboxStrings.threadFromAdTip.tr()),
              ],
            ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AppWindowChip(key: const ValueKey<String>('inbox_window'), state: window),
              if (free.visible) free,
              AppInfoTip(body: InboxStrings.windowTip.tr()),
            ],
          ),
          ?flows,
        ],
      ),
    );
  }
}
