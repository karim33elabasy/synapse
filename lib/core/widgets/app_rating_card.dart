import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';

/// How sure the AI was. A low one is ignored by the temperature until reception checks it (decision 6).
enum AppRatingConfidence { high, medium, low }

/// A conversation's rating in the Inbox person pane (ui-contract.md "Rating card"): grade with the temperature
/// words (Ready, Interested, Quiet), score, service, concerns, the reason sentence, confidence and source; Change
/// and Rate now. Not rated yet says so in words, never an empty score.
class AppRatingCard extends StatelessWidget {
  const AppRatingCard({
    required this.source,
    this.grade,
    this.score,
    this.service,
    this.concerns = const <String>[],
    this.reason,
    this.confidence,
    this.onChange,
    this.onRateNow,
    this.rateNowDisabledReason,
    super.key,
  });

  /// `hot`, `warm` or `cold` as a temperature; null when not rated yet.
  final AppTemperature? grade;
  final int? score;

  /// The service asked about, already a word ("Implants", "General check-up").
  final String? service;
  final List<String> concerns;
  final String? reason;
  final AppRatingConfidence? confidence;

  /// "AI · today 23:10", "Automatic", "Changed by Mona".
  final String source;
  final VoidCallback? onChange;

  /// Null when Rate now cannot run; [rateNowDisabledReason] says why (offline, running, limit, nothing to rate).
  final VoidCallback? onRateNow;
  final String? rateNowDisabledReason;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final AppTemperature? g = grade;
    final String? confidenceText = switch (confidence) {
      AppRatingConfidence.high => AutomationStrings.ratingConfidenceHigh.tr(),
      AppRatingConfidence.medium => AutomationStrings.ratingConfidenceMedium.tr(),
      AppRatingConfidence.low => AutomationStrings.ratingConfidenceLow.tr(),
      null => null,
    };
    return Container(
      padding: const EdgeInsets.all(AppSizes.s16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.rLg),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s8,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(
              AutomationStrings.ratingTitle.tr(),
              style: t.label.copyWith(color: c.textSecondary, fontWeight: FontWeight.w600),
            ),
          ),
          if (g == null)
            Text(AutomationStrings.ratingNotYet.tr(), style: t.body.copyWith(color: c.textMuted))
          else
            Wrap(
              spacing: AppSizes.s4 + AppSizes.s2,
              runSpacing: AppSizes.s4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                AppTemperatureChip(g),
                if (score != null)
                  Text(
                    AutomationStrings.ratingScore.tr(args: <String>['$score']),
                    style: t.bodyStrong.copyWith(color: c.textPrimary),
                  ),
                if (service != null) AppStatusChip(label: service!, icon: AppIcons.tag),
                for (final String concern in concerns) AppStatusChip(label: concern),
              ],
            ),
          if (reason != null && reason!.isNotEmpty)
            Text(reason!, style: t.body.copyWith(color: c.textPrimary)),
          Text(
            <String?>[confidenceText, source].whereType<String>().join(' · '),
            style: t.caption.copyWith(
              color: confidence == AppRatingConfidence.low ? c.warning : c.textMuted,
            ),
          ),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              if (onChange != null)
                AppButton(
                  label: AutomationStrings.ratingChange.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: onChange,
                ),
              AppButton(
                label: AutomationStrings.ratingRateNow.tr(),
                variant: AppButtonVariant.soft,
                icon: AppIcons.suggestion,
                onPressed: onRateNow,
                disabledReason: rateNowDisabledReason,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
