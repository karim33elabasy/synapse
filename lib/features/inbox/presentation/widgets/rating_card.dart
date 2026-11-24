import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_rating_card.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_rating.dart';
import 'package:synapse/features/inbox/domain/params/rating_params.dart';
import 'package:synapse/features/inbox/presentation/manager/rating_cubit.dart';
import 'package:synapse/features/inbox/presentation/widgets/rating_change_dialog.dart';
import 'package:synapse/features/inbox/presentation/widgets/rating_labels.dart';

/// The conversation's rating in the Inbox person pane (specs/017 T049, ui-contract "Rating card"): grade, score,
/// service, concerns, reason, confidence and source on [AppRatingCard]; **Change** (works offline); **Rate now**
/// (online, disabled with its reason); "Not rated yet" in words; **Looks right** on a low-confidence rating.
class ConversationRatingCard extends StatelessWidget {
  const ConversationRatingCard({required this.create, this.canChange = true, super.key});

  final RatingCubit Function() create;

  /// `inbox.view` (the server's rule for a hand rating).
  final bool canChange;

  @override
  Widget build(BuildContext context) => BlocProvider<RatingCubit>(
    create: (_) => create()..start(),
    child: _Card(canChange: canChange),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.canChange});

  final bool canChange;

  static String? _blockWord(RateNowBlock? b) => switch (b) {
    null => null,
    RateNowBlock.offline => AutomationStrings.ratingOffline.tr(),
    RateNowBlock.running => AutomationStrings.ratingRunning.tr(),
    RateNowBlock.limit => AutomationStrings.ratingLimit.tr(),
    RateNowBlock.nothing => AutomationStrings.ratingNothing.tr(),
  };

  static void _told(
    BuildContext context,
    Failure? f,
    String done, {
    AppTone tone = AppTone.success,
  }) {
    if (!context.mounted) {
      return;
    }
    AppToast.show(
      context,
      message: f == null ? done.tr() : f.messageKey.tr(),
      tone: f == null ? tone : (f is NeedsInternetFailure ? AppTone.info : AppTone.danger),
    );
  }

  Future<void> _change(BuildContext context, RatingCubit cubit) async {
    final ConversationRating? r = cubit.state.rating;
    if (r == null) {
      return;
    }
    final HandRatingParams? p = await showRatingChangeDialog(
      context,
      current: r,
      services: cubit.state.services,
    );
    if (p == null || !context.mounted) {
      return;
    }
    final Failure? f = await cubit.rateByHand(p);
    if (context.mounted) {
      _told(context, f, AutomationStrings.ratingSaved);
    }
  }

  Future<void> _rateNow(BuildContext context, RatingCubit cubit) async {
    final ({Failure? failure, bool done}) r = await cubit.rateNow();
    if (!context.mounted) {
      return;
    }
    if (r.failure != null) {
      _told(context, r.failure, '');
    } else {
      _told(
        context,
        null,
        r.done ? AutomationStrings.ratingDone : AutomationStrings.ratingStillRunning,
        tone: r.done ? AppTone.success : AppTone.info,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final RatingCubit cubit = context.read<RatingCubit>();
    final String lang = Localizations.localeOf(context).languageCode;
    return BlocBuilder<RatingCubit, RatingState>(
      builder: (BuildContext context, RatingState s) {
        final ConversationRating? r = s.rating;
        if (!s.loaded || r == null) {
          return const SizedBox.shrink();
        }
        final RateNowBlock? block = cubit.rateNowBlock;
        final bool rated = r.rated && r.source != null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            AppRatingCard(
              key: const ValueKey<String>('inbox_rating_card'),
              grade: rated ? RatingLabels.grade(r.grade) : null,
              score: r.source == RatingSource.ai ? r.score : null,
              service: RatingLabels.service(r),
              concerns: <String>[
                for (final RatingConcern c in RatingConcern.of(r.concerns)) RatingLabels.concern(c),
              ],
              reason: r.reason,
              confidence: r.source == RatingSource.ai
                  ? RatingLabels.confidence(r.confidence)
                  : null,
              source: RatingLabels.source(r, lang),
              onChange: canChange && !s.running ? () => unawaited(_change(context, cubit)) : null,
              onRateNow: block == null ? () => unawaited(_rateNow(context, cubit)) : null,
              rateNowDisabledReason: _blockWord(block),
            ),
            if (r.needsCheck) _CheckLine(canChange: canChange),
          ],
        );
      },
    );
  }
}

/// A low-confidence rating: it waits for reception before the temperature counts it.
class _CheckLine extends StatelessWidget {
  const _CheckLine({required this.canChange});

  final bool canChange;

  @override
  Widget build(BuildContext context) {
    final RatingCubit cubit = context.read<RatingCubit>();
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(AutomationStrings.ratingCheckHint.tr(), style: t.caption.copyWith(color: c.warning)),
        AppButton(
          key: const ValueKey<String>('inbox_rating_looks_right'),
          label: AutomationStrings.ratingLooksRight.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: canChange
              ? () async {
                  final Failure? f = await cubit.looksRight();
                  if (context.mounted) {
                    _Card._told(context, f, AutomationStrings.ratingCheckedSaved);
                  }
                }
              : null,
          disabledReason: AutomationStrings.ratingNoPermission.tr(),
        ),
      ],
    );
  }
}
