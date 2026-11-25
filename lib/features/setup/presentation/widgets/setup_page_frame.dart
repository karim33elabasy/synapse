import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/features/setup/domain/clinic_kind.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/presentation/setup_texts.dart';

/// One page of the guide: its question, why it matters, the info icon, its state, the clinic kind
/// it is set up for, then the page's own content.
class SetupPageFrame extends StatelessWidget {
  const SetupPageFrame({
    required this.page,
    required this.status,
    required this.missing,
    required this.child,
    this.onChangeKind,
    super.key,
  });

  final SetupPage page;
  final SetupStatus status;

  /// How many required pages are still not done (for the last page's title).
  final int missing;
  final Widget child;

  /// "Change" on the "Set up for: …" chip (null hides the chip).
  final VoidCallback? onChangeKind;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final SetupPageTexts texts = SetupPageTexts.of(page);
    final bool finish = page == SetupPage.finish;
    final bool done = status.isPageDone(page);
    final ClinicKind? kind = status.kind;
    final String question = finish
        ? (missing == 0 ? SetupStrings.finishReady : SetupStrings.finishAlmost).tr()
        : texts.question.tr();
    return AppCard(
      padding: const EdgeInsets.all(AppSizes.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s12,
            children: <Widget>[
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppInfoLabel(
                    label: question,
                    help: texts.info?.tr(),
                    helpTitle: texts.name.tr(),
                    style: context.type.title.copyWith(color: c.textPrimary),
                  ),
                ),
              ),
              if (!finish && !status.reviewMode)
                AppStatusChip(
                  key: ValueKey<String>('setup_state_${page.wire}'),
                  label:
                      (done
                              ? SetupStrings.done
                              : page.required
                              ? SetupStrings.toDo
                              : SetupStrings.wizOptionalTag)
                          .tr(),
                  tone: done ? AppTone.success : AppTone.neutral,
                  icon: done ? AppIcons.check : null,
                ),
            ],
          ),
          if (texts.why != null)
            Text(
              SetupStrings.wizWhy.tr(args: <String>[texts.why!.tr()]),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          if (kind != null && onChangeKind != null && page != SetupPage.identity)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppChip(
                key: const ValueKey<String>('setup_kind_chip'),
                label: SetupStrings.kindSetFor.tr(args: <String>[kindNameKey(kind).tr()]),
                icon: AppIcons.edit,
                onPressed: onChangeKind,
              ),
            ),
          if (page.hasDefault && !done && !status.reviewMode) const _RecommendedNote(),
          child,
        ],
      ),
    );
  }
}

class _RecommendedNote extends StatelessWidget {
  const _RecommendedNote();

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Container(
      key: const ValueKey<String>('setup_recommended'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        color: c.primarySoft,
        borderRadius: BorderRadius.circular(AppSizes.rMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s8,
        children: <Widget>[
          Icon(AppIcons.checkCircle, size: AppSizes.iconDesktop, color: c.primary),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  SetupStrings.wizUseRecommended.tr(),
                  style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                ),
                Text(
                  SetupStrings.wizRecommendedHint.tr(),
                  style: context.type.body.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The numbered pages across the top: where the owner is and which pages are done. A tap jumps.
class SetupStepper extends StatelessWidget {
  const SetupStepper({
    required this.pages,
    required this.current,
    required this.status,
    required this.onTap,
    super.key,
  });

  final List<SetupPage> pages;
  final SetupPage current;
  final SetupStatus status;
  final ValueChanged<SetupPage> onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final int at = pages.indexOf(current);
    final bool review = status.reviewMode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        if (!review)
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSizes.rSm),
            child: SizedBox(
              height: AppSizes.s8,
              child: Row(
                children: <Widget>[
                  Expanded(
                    flex: at + 1,
                    child: ColoredBox(color: c.primary),
                  ),
                  Expanded(
                    flex: pages.length - at - 1,
                    child: ColoredBox(color: c.surfaceSunken),
                  ),
                ],
              ),
            ),
          ),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (int i = 0; i < pages.length; i++)
              _StepChip(
                number: i + 1,
                page: pages[i],
                selected: pages[i] == current,
                done: review || (pages[i] != SetupPage.finish && status.isPageDone(pages[i])),
                onTap: () => onTap(pages[i]),
              ),
          ],
        ),
      ],
    );
  }
}

class _StepChip extends StatelessWidget {
  const _StepChip({
    required this.number,
    required this.page,
    required this.selected,
    required this.done,
    required this.onTap,
  });

  final int number;
  final SetupPage page;
  final bool selected;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String name = SetupPageTexts.of(page).name.tr();
    return Semantics(
      button: true,
      selected: selected,
      label: done
          ? SetupStrings.stepDoneLabel.tr(args: <String>['$number', name])
          : '$number. $name',
      child: AppChip(
        key: ValueKey<String>('setup_step_${page.wire}${done ? '_done' : ''}'),
        label: '$number. $name',
        icon: done ? AppIcons.check : null,
        selected: selected,
        onPressed: onTap,
      ),
    );
  }
}

/// Back on the start side; Next on the end side, with a line saying what is still missing.
class SetupFooter extends StatelessWidget {
  const SetupFooter({
    required this.first,
    required this.last,
    required this.hint,
    required this.onBack,
    required this.onNext,
    super.key,
  });

  final bool first;
  final bool last;

  /// What is still missing on this page (translated), or null.
  final String? hint;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
      decoration: BoxDecoration(
        border: BorderDirectional(top: BorderSide(color: c.border)),
      ),
      child: Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          if (!first)
            AppButton(
              key: const ValueKey<String>('setup_back'),
              label: SetupStrings.wizBack.tr(),
              variant: AppButtonVariant.secondary,
              icon: AppIcons.back(context),
              onPressed: onBack,
            ),
          Expanded(
            child: hint == null
                ? const SizedBox.shrink()
                : Text(
                    hint!,
                    textAlign: TextAlign.end,
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
          ),
          if (!last)
            AppButton(
              key: const ValueKey<String>('setup_next'),
              label: SetupStrings.wizNext.tr(),
              icon: AppIcons.next(context),
              onPressed: onNext,
            ),
        ],
      ),
    );
  }
}
