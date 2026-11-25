import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// One problem the coach found: a sentence, whether it blocks activation, and its buttons.
class AppCoachProblem {
  const AppCoachProblem({
    required this.text,
    required this.blocks,
    this.onShow,
    this.fixLabel,
    this.onFix,
  });

  final String text;
  final bool blocks;

  /// Scrolls to and highlights the step.
  final VoidCallback? onShow;

  /// A one-click fix ("Use the utility template"), when there is one.
  final String? fixLabel;
  final VoidCallback? onFix;
}

/// One line of the cost: what (step and category) and the price already formatted, or null for free.
class AppCoachCost {
  const AppCoachCost({required this.label, this.amount});

  final String label;
  final String? amount;
}

/// Who would enter: counts now and in the last 30 days, and their WhatsApp states (FR-042).
class AppCoachWho {
  const AppCoachWho({
    required this.last30,
    this.now,
    this.confirmed = 0,
    this.unknown = 0,
    this.none = 0,
    this.noPermission = 0,
  });

  final int last30;
  final int? now;
  final int confirmed;
  final int unknown;
  final int none;
  final int noPermission;
}

/// The selected step's explanation from the catalogue (FR-039), already translated.
class AppCoachExplanation {
  const AppCoachExplanation({
    required this.title,
    required this.description,
    this.example,
    this.when,
  });

  final String title;
  final String description;
  final String? example;
  final String? when;
}

/// The coach beside the flow editor (ui-contract.md "Coach panel"): problems (must fix / to consider) with Show and
/// one-click fixes, the cost estimate with its source, who would enter, the selected step's explanation, and
/// suggestions from the numbers. 360 wide at 1366 and up; the same widget goes in a side sheet below 1280.
class AppCoachPanel extends StatelessWidget {
  const AppCoachPanel({
    required this.problems,
    this.costs = const <AppCoachCost>[],
    this.perPerson,
    this.perMonth,
    this.priceTip,
    this.who,
    this.whoOffline = false,
    this.explanation,
    this.suggestions = const <String>[],
    super.key,
  });

  final List<AppCoachProblem> problems;
  final List<AppCoachCost> costs;
  final String? perPerson;
  final String? perMonth;

  /// "Prices of Meta for Egypt, updated 1 October 2026 by the Synapse team. Estimate."
  final String? priceTip;

  /// Null while not counted; [whoOffline] says it needs the internet.
  final AppCoachWho? who;
  final bool whoOffline;
  final AppCoachExplanation? explanation;
  final List<String> suggestions;

  @override
  Widget build(BuildContext context) {
    final int blocks = problems.where((AppCoachProblem p) => p.blocks).length;
    final int warns = problems.length - blocks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Section(
          child: Row(
            children: <Widget>[
              const _IconTile(),
              const SizedBox(width: AppSizes.s8),
              Text(
                AutomationStrings.coachTitle.tr(),
                style: context.type.subtitle.copyWith(color: context.colors.textPrimary),
              ),
            ],
          ),
        ),
        _Section(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s8,
            children: <Widget>[
              if (problems.isEmpty)
                AppStatusChip(
                  label: AutomationStrings.coachNoProblems.tr(),
                  tone: AppTone.success,
                  icon: AppIcons.checkCircle,
                )
              else
                Wrap(
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s4,
                  children: <Widget>[
                    if (blocks > 0)
                      AppStatusChip(
                        label: AutomationStrings.coachMustFix.tr(args: <String>['$blocks']),
                        tone: AppTone.danger,
                        icon: AppIcons.error,
                      ),
                    if (warns > 0)
                      AppStatusChip(
                        label: AutomationStrings.coachToConsider.tr(args: <String>['$warns']),
                        tone: AppTone.warning,
                        icon: AppIcons.warning,
                      ),
                  ],
                ),
              for (final AppCoachProblem p in problems) _ProblemRow(problem: p),
            ],
          ),
        ),
        if (costs.isNotEmpty || perPerson != null) _CostSection(panel: this),
        _WhoSection(who: who, offline: whoOffline),
        if (explanation != null) _ExplainSection(explanation: explanation!),
        if (suggestions.isNotEmpty)
          _Section(
            last: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                _Heading(AutomationStrings.coachSuggestionsTitle.tr()),
                for (final String s in suggestions)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(AppIcons.suggestion, size: AppSizes.s16, color: context.colors.primary),
                      const SizedBox(width: AppSizes.s8),
                      Expanded(child: Text(s, style: context.type.body)),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.child, this.last = false});

  final Widget child;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsetsDirectional.symmetric(
      horizontal: AppSizes.s16,
      vertical: AppSizes.s12,
    ),
    decoration: BoxDecoration(
      border: last ? null : Border(bottom: BorderSide(color: context.colors.border)),
    ),
    child: child,
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: context.type.label.copyWith(
        color: context.colors.textSecondary,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _IconTile extends StatelessWidget {
  const _IconTile();

  @override
  Widget build(BuildContext context) => Container(
    width: AppSizes.s32,
    height: AppSizes.s32,
    alignment: AlignmentDirectional.center,
    decoration: BoxDecoration(
      color: context.colors.primarySoft,
      borderRadius: BorderRadius.circular(AppSizes.rMd),
    ),
    child: Icon(AppIcons.coach, size: AppSizes.s16 + AppSizes.s2, color: context.colors.primary),
  );
}

class _ProblemRow extends StatelessWidget {
  const _ProblemRow({required this.problem});

  final AppCoachProblem problem;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final (Color fg, Color bg) = problem.blocks
        ? (c.danger, c.dangerSoft)
        : (c.warning, c.warningSoft);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: AppSizes.s20,
          height: AppSizes.s20,
          alignment: AlignmentDirectional.center,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Icon(
            problem.blocks ? AppIcons.error : AppIcons.warning,
            size: AppSizes.chipIcon,
            color: fg,
          ),
        ),
        const SizedBox(width: AppSizes.s8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s4,
            children: <Widget>[
              Semantics(
                label: problem.blocks
                    ? AutomationStrings.stepMustFix.tr()
                    : AutomationStrings.stepToConsider.tr(),
                child: Text(problem.text, style: context.type.body.copyWith(color: c.textPrimary)),
              ),
              if (problem.onFix != null || problem.onShow != null)
                Wrap(
                  spacing: AppSizes.s4,
                  runSpacing: AppSizes.s4,
                  children: <Widget>[
                    if (problem.onFix != null && problem.fixLabel != null)
                      AppButton(
                        label: problem.fixLabel!,
                        variant: AppButtonVariant.soft,
                        onPressed: problem.onFix,
                      ),
                    if (problem.onShow != null)
                      AppButton(
                        label: AutomationStrings.coachShow.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: problem.onShow,
                      ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CostSection extends StatelessWidget {
  const _CostSection({required this.panel});

  final AppCoachPanel panel;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          _Heading(AutomationStrings.coachCostTitle.tr()),
          for (final AppCoachCost line in panel.costs)
            _KeyValue(
              label: line.label,
              value: line.amount ?? AutomationStrings.coachFree.tr(),
              valueColor: line.amount == null ? c.success : c.textPrimary,
            ),
          if (panel.perPerson != null)
            _KeyValue(
              label: AutomationStrings.coachPerPerson.tr(),
              value: panel.perPerson!,
              valueStyle: t.subtitle.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
            ),
          if (panel.perMonth != null)
            _KeyValue(label: AutomationStrings.coachPerMonth.tr(), value: panel.perMonth!),
          if (panel.priceTip != null)
            Text(panel.priceTip!, style: t.caption.copyWith(color: c.textMuted)),
        ],
      ),
    );
  }
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({required this.label, required this.value, this.valueColor, this.valueStyle});

  final String label;
  final String value;
  final Color? valueColor;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    final AppTypography t = context.type;
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(label, style: t.label.copyWith(color: context.colors.textSecondary)),
        ),
        Text(
          value,
          style: valueStyle ?? t.label.copyWith(color: valueColor ?? context.colors.textPrimary),
        ),
      ],
    );
  }
}

class _WhoSection extends StatelessWidget {
  const _WhoSection({required this.who, required this.offline});

  final AppCoachWho? who;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final AppCoachWho? w = who;
    return _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          _Heading(AutomationStrings.coachWhoTitle.tr()),
          if (w == null)
            Text(
              offline
                  ? AutomationStrings.coachNeedsInternet.tr()
                  : AutomationStrings.coachWaUnknown.tr(),
              style: context.type.body.copyWith(color: context.colors.textMuted),
            )
          else ...<Widget>[
            if (w.now != null) _KeyValue(label: AutomationStrings.coachNow.tr(), value: '${w.now}'),
            _KeyValue(label: AutomationStrings.coachLast30.tr(), value: '${w.last30}'),
            Wrap(
              spacing: AppSizes.s4 + AppSizes.s2,
              runSpacing: AppSizes.s4,
              children: <Widget>[
                AppStatusChip(
                  label: '${w.confirmed} ${AutomationStrings.coachWaConfirmed.tr()}',
                  tone: AppTone.success,
                  icon: AppIcons.check,
                ),
                AppStatusChip(
                  label: '${w.unknown} ${AutomationStrings.coachWaUnknown.tr()}',
                  icon: AppIcons.info,
                ),
                AppStatusChip(
                  label: '${w.none} ${AutomationStrings.coachWaNone.tr()}',
                  tone: AppTone.danger,
                  icon: AppIcons.close,
                ),
              ],
            ),
            if (w.noPermission > 0)
              _ProblemRow(
                problem: AppCoachProblem(
                  text: AutomationStrings.coachNoPermission.tr(args: <String>['${w.noPermission}']),
                  blocks: false,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ExplainSection extends StatelessWidget {
  const _ExplainSection({required this.explanation});

  final AppCoachExplanation explanation;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    TextSpan labelled(String label, String text) => TextSpan(
      children: <InlineSpan>[
        TextSpan(
          text: '$label ',
          style: t.bodyStrong.copyWith(color: c.textSecondary),
        ),
        TextSpan(
          text: text,
          style: t.body.copyWith(color: c.textSecondary),
        ),
      ],
    );
    return _Section(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s4 + AppSizes.s2,
        children: <Widget>[
          _Heading(AutomationStrings.coachExplainTitle.tr()),
          Text(explanation.title, style: t.bodyStrong.copyWith(color: c.textPrimary)),
          Text(explanation.description, style: t.body.copyWith(color: c.textSecondary)),
          if (explanation.example != null)
            Text.rich(labelled(AutomationStrings.coachExample.tr(), explanation.example!)),
          if (explanation.when != null)
            Text.rich(labelled(AutomationStrings.coachWhen.tr(), explanation.when!)),
        ],
      ),
    );
  }
}
