import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/features/guide/domain/guide_card.dart';
import 'package:synapse/features/guide/presentation/widgets/guide_step_tile.dart';

/// A flow's card in "Next steps": who or what it is about, "2 of 3", then its steps in order.
class GuideCardView extends StatelessWidget {
  const GuideCardView({
    required this.card,
    required this.onDo,
    required this.onSkip,
    this.showHints = false,
    super.key,
  });

  final GuideCard card;
  final void Function(GuideStep step) onDo;
  final void Function(GuideStep step) onSkip;
  final bool showHints;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final GuideStep? next = card.next;
    return Container(
      key: ValueKey<String>('guide_card_${card.id}'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.rLg),
        border: Border.all(color: card.urgency == 0 ? c.danger : c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              Expanded(
                child: Text(
                  trCounted(card.titleKey, card.titleArgs),
                  style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                ),
              ),
              if (card.shown > 1)
                AppStatusChip(
                  label: GuideStrings.progress.tr(args: <String>['${card.done}', '${card.shown}']),
                  tone: card.done == 0 ? AppTone.neutral : AppTone.info,
                ),
            ],
          ),
          for (final GuideStep s in card.steps)
            GuideStepTile(
              step: s,
              current: identical(s, next),
              showHint: showHints,
              keyPrefix: 'guide_${card.id}',
              onDo: () => onDo(s),
              onSkip: s.required ? null : () => onSkip(s),
            ),
        ],
      ),
    );
  }
}
