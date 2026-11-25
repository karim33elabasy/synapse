import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_shadows.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_value_mark.dart';

/// What the member can do with a suggestion from its menu (specs/019 FR-039).
enum AppSuggestionMark { done, notNow }

/// One suggestion (specs/019 ui-contract "Suggestions"): an icon, the sentence with its count, the money at stake
/// with an "estimate" mark when it is one, the primary button, or — when the member may not press it — a line
/// saying whom to ask, and a menu with Done / Not now. While [loading], quiet placeholders keep its size.
class AppSuggestionCard extends StatelessWidget {
  const AppSuggestionCard({
    required this.sentence,
    this.icon = AppIcons.suggestion,
    this.money,
    this.estimate = false,
    this.actionLabel,
    this.onAction,
    this.askLine,
    this.onMark,
    this.loading = false,
    super.key,
  });

  final IconData icon;

  /// Already translated, with its count ("5 people in recall have not booked").
  final String sentence;

  /// The money at stake, already formatted with its currency; null when the rule has none.
  final String? money;
  final bool estimate;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Shown instead of the button when the member cannot use it ("Ask the Synapse team to turn it on").
  final String? askLine;
  final void Function(AppSuggestionMark mark)? onMark;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Container(
      padding: const EdgeInsetsDirectional.all(AppSizes.s12 + AppSizes.s2),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(AppSizes.rLg),
        boxShadow: AppShadows.level1(c),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          Container(
            width: AppSizes.s32 + AppSizes.s4,
            height: AppSizes.s32 + AppSizes.s4,
            decoration: BoxDecoration(
              color: c.primarySoft,
              borderRadius: BorderRadius.circular(AppSizes.rMd),
            ),
            alignment: AlignmentDirectional.center,
            child: Icon(icon, size: AppSizes.s16 + AppSizes.s2, color: c.primary),
          ),
          Expanded(
            child: loading
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSizes.s8,
                    children: <Widget>[_bone(c, double.infinity), _bone(c, AppSizes.s64 * 2)],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSizes.s8,
                    children: <Widget>[
                      Text(sentence, style: t.body),
                      if (money != null)
                        Wrap(
                          spacing: AppSizes.s8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            Text(
                              money!,
                              textDirection: TextDirection.ltr,
                              style: t.numeric(t.bodyStrong),
                            ),
                            if (estimate)
                              AppValueMark(
                                label: GrowthStrings.suggEstimate.tr(),
                                icon: AppIcons.info,
                                help: GrowthStrings.suggEstimateHelp.tr(),
                              ),
                          ],
                        ),
                      if (actionLabel != null && onAction != null)
                        AppButton(label: actionLabel!, onPressed: onAction)
                      else if (askLine != null)
                        Text(askLine!, style: t.caption.copyWith(color: c.textMuted)),
                    ],
                  ),
          ),
          if (!loading && onMark != null)
            PopupMenuButton<AppSuggestionMark>(
              tooltip: '${GrowthStrings.suggDone.tr()} / ${GrowthStrings.suggNotNow.tr()}',
              icon: Icon(AppIcons.more, size: AppSizes.s20, color: c.textMuted),
              onSelected: onMark,
              itemBuilder: (BuildContext context) => <PopupMenuEntry<AppSuggestionMark>>[
                PopupMenuItem<AppSuggestionMark>(
                  value: AppSuggestionMark.done,
                  child: Text(GrowthStrings.suggDone.tr()),
                ),
                PopupMenuItem<AppSuggestionMark>(
                  value: AppSuggestionMark.notNow,
                  child: Text(GrowthStrings.suggNotNow.tr()),
                ),
              ],
            ),
        ],
      ),
    );
  }

  static Widget _bone(AppColors c, double width) => Container(
    height: AppSizes.s16,
    width: width,
    decoration: BoxDecoration(
      color: c.surfaceSunken,
      borderRadius: BorderRadius.circular(AppSizes.rSm),
    ),
  );
}
