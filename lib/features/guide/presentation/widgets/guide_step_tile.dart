import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/strings/today_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/features/guide/domain/guide_card.dart';

/// The label on a step's one button.
String guideActionLabel(String action) => switch (action) {
  'tick' || 'send_to_cashier' => GuideStrings.markDone,
  'open_file' => TodayStrings.actOpenFile,
  'complete_profile' => DeskStrings.deskActComplete,
  'collect' || 'checkout' || 'practice_collect' => TodayStrings.actCollect,
  'record_visit' => TodayStrings.actVisit,
  'book_next' || 'practice_book' => TodayStrings.actBook,
  'open_queue' || 'practice_queue' => TodayStrings.actQueue,
  'open_day' => TodayStrings.openDayAction,
  'close_day' => TodayStrings.closeDayAction,
  'call_doctor' => DeskStrings.deskActPhone,
  'start_for_real' => SetupStrings.startForReal,
  _ => DeskStrings.deskActOpen,
};

/// One step of a card. The step to do now is shown in full (text, its explanation when Help is on,
/// one button and "Skip" when it is optional); the others are one muted line.
class GuideStepTile extends StatelessWidget {
  const GuideStepTile({
    required this.step,
    required this.current,
    required this.onDo,
    this.onSkip,
    this.showHint = false,
    this.keyPrefix = 'guide_step',
    super.key,
  });

  final GuideStep step;

  /// The first open step of its card.
  final bool current;
  final VoidCallback onDo;
  final VoidCallback? onSkip;

  /// Help is on: the step's explanation is shown under it.
  final bool showHint;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String text = trCounted(step.textKey, step.args);
    final String hint = step.hintKey.tr();
    final bool done = step.state == GuideStepState.done || step.state == GuideStepState.skipped;
    final bool ask = step.state == GuideStepState.askRole;
    final IconData icon = done
        ? (step.state == GuideStepState.skipped ? AppIcons.next(context) : AppIcons.checkCircle)
        : (ask ? AppIcons.lock : (current ? AppIcons.pulse : AppIcons.clock));
    final Color tone = done ? c.success : (ask ? c.textMuted : (current ? c.primary : c.textMuted));
    final Widget line = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: AppSizes.iconDesktop, color: tone),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s4,
            children: <Widget>[
              Text(
                text,
                style: (current && !done ? context.type.bodyStrong : context.type.body).copyWith(
                  color: done || ask || !current ? c.textSecondary : c.textPrimary,
                  decoration: step.state == GuideStepState.skipped
                      ? TextDecoration.lineThrough
                      : null,
                ),
              ),
              if (ask)
                Text(
                  GuideStrings.askRole.tr(args: <String>['permissions.${step.role}.title'.tr()]),
                  style: context.type.caption.copyWith(color: c.textMuted),
                ),
              if (showHint && !done && hint.isNotEmpty)
                Text(hint, style: context.type.caption.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
        if (!done && !ask) AppInfoTip(title: text, body: hint),
      ],
    );
    if (!current || done || ask) {
      return Semantics(
        label: '$text, ${done ? GuideStrings.markDone.tr() : ''}',
        child: KeyedSubtree(key: ValueKey<String>('${keyPrefix}_${step.key}'), child: line),
      );
    }
    return Column(
      key: ValueKey<String>('${keyPrefix}_${step.key}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        line,
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            AppButton(
              key: ValueKey<String>('${keyPrefix}_${step.key}_do'),
              label: step.action == 'collect' && step.args.isNotEmpty && step.args.first.isNotEmpty
                  ? DeskStrings.deskActCollectAmount.tr(args: <String>[step.args.first])
                  : guideActionLabel(step.action).tr(),
              variant: AppButtonVariant.soft,
              onPressed: onDo,
            ),
            if (onSkip != null && !step.required)
              AppButton(
                key: ValueKey<String>('${keyPrefix}_${step.key}_skip'),
                label: GuideStrings.skip.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: onSkip,
              ),
          ],
        ),
      ],
    );
  }
}
