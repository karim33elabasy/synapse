import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/today_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/today/domain/rules/guided_flows.dart';

String _actionLabel(GuidedAction a) {
  switch (a) {
    case GuidedAction.openFile:
      return TodayStrings.actOpenFile.tr();
    case GuidedAction.collect:
      return TodayStrings.actCollect.tr();
    case GuidedAction.openQueue:
      return TodayStrings.actQueue.tr();
    case GuidedAction.recordVisit:
      return TodayStrings.actVisit.tr();
    case GuidedAction.bookNext:
      return TodayStrings.actBook.tr();
    case GuidedAction.openDay:
      return TodayStrings.openDayAction.tr();
    case GuidedAction.closeDay:
      return TodayStrings.closeDayAction.tr();
    case GuidedAction.none:
      return TodayStrings.doStep.tr();
  }
}

/// The colleague: one card per flow, its steps in order, one button for the next step and a way to skip it.
/// It never blocks anything: the receptionist can ignore it (specs/006 US7).
class ColleaguePanel extends StatelessWidget {
  const ColleaguePanel({required this.flows, required this.onDo, required this.onSkip, super.key});

  final List<GuidedFlow> flows;
  final void Function(GuidedFlow flow, GuidedStep step) onDo;
  final void Function(GuidedStep step) onSkip;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppSection(
      title: TodayStrings.colleagueTitle.tr(),
      icon: AppIcons.pulse,
      child: flows.isEmpty
          ? Text(
              TodayStrings.colleagueEmpty.tr(),
              style: context.type.body.copyWith(color: c.textSecondary),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s16,
              children: <Widget>[
                for (final GuidedFlow f in flows) _FlowCard(flow: f, onDo: onDo, onSkip: onSkip),
              ],
            ),
    );
  }
}

class _FlowCard extends StatelessWidget {
  const _FlowCard({required this.flow, required this.onDo, required this.onSkip});

  final GuidedFlow flow;
  final void Function(GuidedFlow flow, GuidedStep step) onDo;
  final void Function(GuidedStep step) onSkip;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final GuidedStep? next = flow.next;
    return Container(
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Text(
            flow.titleKey.tr(args: flow.titleArgs),
            style: context.type.bodyStrong.copyWith(color: c.textPrimary),
          ),
          for (final GuidedStep s in flow.steps)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s8,
              children: <Widget>[
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    s.done ? AppIcons.checkCircle : AppIcons.info,
                    key: ValueKey<bool>(s.done),
                    size: 18,
                    color: s.done ? c.success : (identical(s, next) ? c.primary : c.textMuted),
                  ),
                ),
                Expanded(
                  child: Text(
                    s.textKey.tr(args: s.args),
                    style: context.type.body.copyWith(
                      color: s.done ? c.textMuted : c.textPrimary,
                      decoration: s.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
              ],
            ),
          if (next != null)
            Row(
              spacing: AppSizes.s8,
              children: <Widget>[
                AppButton(
                  key: ValueKey<String>('step_do_${next.id}'),
                  label: _actionLabel(next.action),
                  onPressed: () => onDo(flow, next),
                ),
                if (next.skippable)
                  AppButton(
                    key: ValueKey<String>('step_skip_${next.id}'),
                    label: TodayStrings.skipStep.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: () => onSkip(next),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
