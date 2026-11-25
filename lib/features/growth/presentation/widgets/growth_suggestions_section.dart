import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_suggestion_card.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/presentation/manager/growth_suggestions_cubit.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_suggestion_text.dart';

/// The suggestions on the Growth dashboard (ui-contract "Suggestions", FR-034 to FR-039): one card each with the
/// sentence and its count, the money at stake ("estimate" when it is one), the button and Done / Not now. A button
/// only opens a screen or makes reception's call tasks after asking once with the count (FR-037, FR-038); "Turn on"
/// opens the paused flow for a member who manages automation, everyone else reads whom to ask. None → "Nothing to
/// suggest now" with why. Needs a [GrowthSuggestionsCubit].
class GrowthSuggestionsSection extends StatelessWidget {
  const GrowthSuggestionsSection({
    required this.currency,
    required this.onOpen,
    required this.canManageFlows,
    super.key,
  });

  final String currency;
  final ValueChanged<String> onOpen;

  /// automation.manage: "Turn on" opens the paused flow; otherwise the ask line.
  final bool canManageFlows;

  @override
  Widget build(BuildContext context) => BlocBuilder<GrowthSuggestionsCubit, GrowthSuggestionsState>(
    builder: (BuildContext context, GrowthSuggestionsState s) {
      final List<Suggestion>? list = s.suggestions;
      return Column(
        key: const ValueKey<String>('growth_suggestions'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s4,
            children: <Widget>[
              Text(GrowthStrings.suggTitle.tr(), style: context.type.title),
              AppInfoTip(title: GrowthStrings.suggTitle.tr(), body: GrowthStrings.suggHelp.tr()),
            ],
          ),
          if (list == null && s.failure != null)
            AppEmptyState(icon: AppIcons.info, title: GrowthStrings.errorTitle.tr())
          else if (list == null)
            AppSuggestionCard(sentence: GrowthStrings.loading.tr(), loading: true)
          else if (list.isEmpty)
            AppEmptyState(
              key: const ValueKey<String>('growth_suggestions_none'),
              icon: AppIcons.suggestion,
              title: GrowthStrings.suggNothing.tr(),
              body: GrowthStrings.suggNothingWhy.tr(),
            )
          else
            for (final Suggestion x in list) _card(context, x),
        ],
      );
    },
  );

  Widget _card(BuildContext context, Suggestion s) {
    final bool ask =
        s.button == SuggestionButton.askTeam ||
        (s.button == SuggestionButton.turnOnFlow && !canManageFlows);
    final String? route = GrowthSuggestionText.route(s);
    return AppSuggestionCard(
      key: ValueKey<String>('growth_suggestion_${s.rule.key}'),
      sentence: GrowthSuggestionText.sentence(s),
      money: s.moneyAtStakeMinor == null
          ? null
          : GrowthFormat.money(s.moneyAtStakeMinor!, currency),
      estimate: s.estimate,
      actionLabel: ask ? null : GrowthSuggestionText.action(s),
      askLine: ask ? GrowthStrings.suggAskTeam.tr() : null,
      onAction: ask
          ? null
          : s.button == SuggestionButton.makeCallTasks
          ? () => makeCalls(context, s)
          : route == null
          ? null
          : () => onOpen(route),
      onMark: (AppSuggestionMark m) => _mark(context, s, done: m == AppSuggestionMark.done),
    );
  }

  Future<void> _mark(BuildContext context, Suggestion s, {required bool done}) async {
    if (await context.read<GrowthSuggestionsCubit>().mark(s, done: done) && context.mounted) {
      AppToast.show(context, message: GrowthStrings.suggMarkHelp.tr());
    }
  }

  /// Asks once with the count (FR-037), then makes the tasks of the people still matching and says how many.
  static Future<void> makeCalls(BuildContext context, Suggestion s) async {
    final GrowthSuggestionsCubit cubit = context.read<GrowthSuggestionsCubit>();
    final bool yes = await showAppConfirm(
      context,
      title: GrowthStrings.callsAsk.tr(args: <String>['${s.count}']),
      body: GrowthStrings.callsAskBody.tr(),
      confirmLabel: GrowthStrings.callsMake.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
    );
    if (!yes || !context.mounted) {
      return;
    }
    final Either<Failure, int> r = await cubit.calls(s);
    if (!context.mounted) {
      return;
    }
    r.fold(
      (Failure _) =>
          AppToast.show(context, message: GrowthStrings.errorTitle.tr(), tone: AppTone.danger),
      (int made) => AppToast.show(
        context,
        message: made == 0
            ? GrowthStrings.callsNone.tr()
            : GrowthStrings.callsMade.tr(args: <String>['$made']),
      ),
    );
  }
}
