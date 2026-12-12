import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';

/// The words and the place of each suggestion (ui-contract "Suggestions", FR-036): the sentence with its count, the
/// button's label and the route it opens. Used by the dashboard and the weekly report.
abstract final class GrowthSuggestionText {
  static String _s(Suggestion s, String k) => '${s.numbers[k] ?? ''}';

  /// The sentence's key and arguments.
  static (String, List<String>) sentenceKey(Suggestion s) => switch (s.rule) {
    SuggestionRule.answerFaster => (GrowthStrings.suggAnswerFaster, <String>['${s.count}']),
    SuggestionRule.turnOnRace => (
      GrowthStrings.suggTurnOnRace,
      <String>['${s.count}', _s(s, 'days')],
    ),
    SuggestionRule.turnOnReminders => (
      GrowthStrings.suggTurnOnReminders,
      <String>['${_s(s, 'rate_pct')}%'],
    ),
    SuggestionRule.callReady => (
      GrowthStrings.suggCallReady,
      <String>['${s.count}', _s(s, 'hours')],
    ),
    SuggestionRule.recallNotBooked => (GrowthStrings.suggRecallNotBooked, <String>['${s.count}']),
    SuggestionRule.planNotDone => (
      GrowthStrings.suggPlanNotDone,
      <String>['${s.count}', _s(s, 'days')],
    ),
    SuggestionRule.serviceNoNextStep => (
      GrowthStrings.suggServiceNoNextStep,
      <String>['${s.count}', s.subjectLabel ?? ''],
    ),
    SuggestionRule.weakAd => (
      GrowthStrings.suggWeakAd,
      <String>[s.subjectLabel ?? s.subjectKey, _s(s, 'multiple')],
    ),
    SuggestionRule.changeMessage => (GrowthStrings.suggChangeMessage, <String>['${s.count}']),
    SuggestionRule.oldBalances => (
      GrowthStrings.suggOldBalances,
      <String>['${s.count}', _s(s, 'days')],
    ),
  };

  static String sentence(Suggestion s) {
    final (String key, List<String> args) = sentenceKey(s);
    return trCounted(key, args);
  }

  /// The button's label; null for "ask the Synapse team" (no button, the ask line instead).
  static String? action(Suggestion s) => switch (s.button) {
    SuggestionButton.askTeam => null,
    SuggestionButton.openList => GrowthStrings.suggAnswerFasterAction,
    SuggestionButton.turnOnFlow =>
      s.rule == SuggestionRule.turnOnRace
          ? GrowthStrings.suggTurnOnRaceAction
          : GrowthStrings.suggTurnOnRemindersAction,
    SuggestionButton.makeCallTasks => GrowthStrings.suggCallReadyAction,
    SuggestionButton.openNextSteps => GrowthStrings.suggServiceOpen,
    SuggestionButton.openAd => GrowthStrings.suggWeakAdAction,
    SuggestionButton.openMessage => GrowthStrings.suggChangeMessageAction,
    SuggestionButton.openDebts => GrowthStrings.suggDebtsOpen,
  }?.tr();

  /// Where an opening button goes (null for call tasks and the ask line): the Inbox, the paused flow (where a member
  /// who manages automation turns it on), 017's Next steps, the ad in From ad to cash, the message's flow, Debts.
  static String? route(Suggestion s) => switch (s.button) {
    SuggestionButton.openList => AppRoutes.inbox,
    SuggestionButton.turnOnFlow =>
      s.subjectKey.isEmpty ? null : AppRoutes.automationFlow(s.subjectKey),
    SuggestionButton.openNextSteps => AppRoutes.automationNextSteps,
    SuggestionButton.openAd => Uri(
      path: AppRoutes.adToCash,
      queryParameters: <String, String>{'ad': s.subjectKey},
    ).toString(),
    SuggestionButton.openMessage =>
      s.numbers['flow_id'] is String
          ? AppRoutes.automationFlow(s.numbers['flow_id']! as String)
          : Uri(
              path: AppRoutes.growthFlows,
              queryParameters: <String, String>{'sort': 'stops'},
            ).toString(),
    SuggestionButton.openDebts => AppRoutes.reportOf('debts'),
    SuggestionButton.makeCallTasks || SuggestionButton.askTeam => null,
  };
}
