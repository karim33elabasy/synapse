import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';

/// **How many would this affect?** (ui-contract "Rules"): online, it counts who the conditions match now, the
/// rule's fires of 30 days, and their WhatsApp states and permission; offline it says it needs the internet.
class RulePreviewBox extends StatelessWidget {
  const RulePreviewBox({
    required this.online,
    required this.busy,
    required this.onPreview,
    this.result,
    this.error,
    super.key,
  });

  final bool online;
  final bool busy;
  final VoidCallback onPreview;
  final EntryPreview? result;

  /// The failure's words, when the count could not be made.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final EntryPreview? r = result;
    Widget pair(String label, int n) => Row(
      children: <Widget>[
        Expanded(
          child: Text(label, style: t.body.copyWith(color: c.textSecondary)),
        ),
        Text(n.toString(), style: t.numeric(t.bodyStrong)),
      ],
    );
    return AppSection(
      title: AutomationStrings.rulePreview.tr(),
      help: AutomationStrings.rulePreviewHelp.tr(),
      action: AppButton(
        key: const ValueKey<String>('rule_preview'),
        label: AutomationStrings.rulePreviewCount.tr(),
        icon: AppIcons.retry,
        variant: AppButtonVariant.secondary,
        isLoading: busy,
        onPressed: online && !busy ? onPreview : null,
        disabledReason: online
            ? AutomationStrings.rulePreviewCounting.tr()
            : AutomationStrings.msgNeedsInternet.tr(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          if (error != null)
            Text(error!, style: t.caption.copyWith(color: c.danger))
          else if (r == null)
            Text(
              online
                  ? AutomationStrings.rulePreviewNone.tr()
                  : AutomationStrings.msgNeedsInternet.tr(),
              style: t.caption.copyWith(color: c.textMuted),
            )
          else ...<Widget>[
            if (r.now != null) pair(AutomationStrings.coachNow.tr(), r.now!),
            pair(AutomationStrings.coachLast30.tr(), r.last30),
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s4,
              children: <Widget>[
                AppStatusChip(
                  label: '${r.confirmed} ${AutomationStrings.coachWaConfirmed.tr()}',
                  tone: AppTone.success,
                  icon: AppIcons.check,
                ),
                AppStatusChip(
                  label: '${r.unknown} ${AutomationStrings.coachWaUnknown.tr()}',
                  icon: AppIcons.info,
                ),
                AppStatusChip(
                  label: '${r.none} ${AutomationStrings.coachWaNone.tr()}',
                  tone: AppTone.danger,
                  icon: AppIcons.close,
                ),
              ],
            ),
            if (r.noPermission > 0)
              Text(
                AutomationStrings.coachNoPermission.tr(args: <String>['${r.noPermission}']),
                style: t.caption.copyWith(color: c.warning),
              ),
          ],
        ],
      ),
    );
  }
}
