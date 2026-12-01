import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/desk/domain/do_now.dart';
import 'package:synapse/features/desk/presentation/widgets/desk_block.dart';
import 'package:synapse/features/desk/presentation/widgets/do_now_list.dart';
import 'package:synapse/features/guide/domain/guide_card.dart';
import 'package:synapse/features/guide/domain/guide_engine.dart';
import 'package:synapse/features/guide/presentation/manager/next_steps_cubit.dart';
import 'package:synapse/features/guide/presentation/widgets/guide_card_view.dart';

/// "Next steps" on the desk (specs/013 contracts/ui-contract.md): one list, most urgent first. A flow
/// is a card with its steps; an attention item is the desk's own line with its own button.
class NextStepsPanel extends StatefulWidget {
  const NextStepsPanel({
    required this.state,
    required this.now,
    required this.onStep,
    required this.onSkip,
    required this.onAttention,
    this.fmt,
    this.onProblem,
    this.doctorName,
    this.changeText,
    this.onAlt,
    this.onCall,
    this.upcoming = const <DoNowItem>[],
    this.showHints = false,
    this.trailing,
    super.key,
  });

  final NextStepsState state;
  final DateTime now;
  final void Function(GuideCard card, GuideStep step) onStep;
  final void Function(GuideCard card, GuideStep step) onSkip;
  final ValueChanged<DoNowItem> onAttention;
  final String Function(num minor)? fmt;
  final ValueChanged<DoNowItem>? onProblem;
  final String? Function(String doctorId)? doctorName;
  final String? Function(DoNowItem item)? changeText;

  /// The second button of a message line (specs/016 US5).
  final ValueChanged<DoNowItem>? onAlt;

  /// The third button of a website request line.
  final ValueChanged<DoNowItem>? onCall;

  /// Later today (tasks and calls not due yet), shown folded under the list.
  final List<DoNowItem> upcoming;
  final bool showHints;

  /// Beside the title (the Help switch).
  final Widget? trailing;

  @override
  State<NextStepsPanel> createState() => _NextStepsPanelState();
}

class _NextStepsPanelState extends State<NextStepsPanel> {
  bool _all = false;
  bool _allLater = false;

  Widget _entry(GuideCard c) {
    final DoNowItem? item = c.item;
    if (item != null) {
      return DoNowRow(
        key: ValueKey<String>('next_line_${c.id}'),
        item: item,
        now: widget.now,
        onAct: widget.onAttention,
        fmt: widget.fmt,
        onProblem: widget.onProblem,
        doctorName: widget.doctorName,
        changeText: widget.changeText,
        onAlt: widget.onAlt,
        onCall: widget.onCall,
        groupCount: c.groupCount,
      );
    }
    return GuideCardView(
      card: c,
      showHints: widget.showHints,
      onDo: (GuideStep s) => widget.onStep(c, s),
      onSkip: (GuideStep s) => widget.onSkip(c, s),
    );
  }

  @override
  Widget build(BuildContext context) {
    final NextStepsState s = widget.state;
    final AppColors c = context.colors;
    if (!s.loaded) {
      return const AppSkeleton(rows: 3);
    }
    final List<GuideCard> shown = _all ? s.cards : s.cards.take(GuideEngine.cap).toList();
    final int hidden = s.cards.length - shown.length;
    final List<DoNowItem> later = widget.upcoming;
    return DeskBlock(
      key: const ValueKey<String>('next_steps'),
      title: GuideStrings.panelTitle.tr(),
      icon: AppIcons.hint,
      iconTone: context.colors.tag(2),
      emptyText: GuideStrings.panelEmpty.tr(),
      emptyKey: const ValueKey<String>('next_steps_empty'),
      tone: s.cards.isEmpty ? AppTone.neutral : AppTone.warning,
      trailing: widget.trailing,
      gap: s.cards.any((GuideCard c) => c.item == null),
      footer: hidden == 0 && later.isEmpty && s.notes.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                for (final ClosedNote n in s.notes)
                  Text(
                    GuideStrings.cardClosed.tr(args: <String>[n.name]),
                    key: ValueKey<String>('next_note_${n.id}'),
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
                if (hidden > 0)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton(
                      key: const ValueKey<String>('next_steps_more'),
                      label: GuideStrings.more.tr(args: <String>['$hidden']),
                      variant: AppButtonVariant.ghost,
                      onPressed: () => setState(() => _all = true),
                    ),
                  ),
                if (later.isNotEmpty) ...<Widget>[
                  Container(height: 1, color: c.border),
                  Row(
                    key: const ValueKey<String>('do_now_upcoming'),
                    spacing: AppSizes.s8,
                    children: <Widget>[
                      Icon(AppIcons.clock, size: AppSizes.iconDesktop, color: c.textSecondary),
                      Text(
                        TaskStrings.deskUpcoming.tr(),
                        style: context.type.bodyStrong.copyWith(color: c.textSecondary),
                      ),
                      AppStatusChip(label: '${later.length}'),
                    ],
                  ),
                  for (final DoNowItem i in _allLater ? later : later.take(kUpcomingMax))
                    DoNowRow(
                      key: ValueKey<String>('next_later_${i.id}'),
                      item: i,
                      now: widget.now,
                      onAct: widget.onAttention,
                      fmt: widget.fmt,
                      onProblem: widget.onProblem,
                      doctorName: widget.doctorName,
                      changeText: widget.changeText,
                      onAlt: widget.onAlt,
                      onCall: widget.onCall,
                      later: true,
                    ),
                  if (!_allLater && later.length > kUpcomingMax)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppButton(
                        key: const ValueKey<String>('do_now_upcoming_all'),
                        label: GuideStrings.showAll.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: () => setState(() => _allLater = true),
                      ),
                    ),
                ],
              ],
            ),
      children: <Widget>[for (final GuideCard card in shown) _entry(card)],
    );
  }
}
