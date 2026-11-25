import 'package:equatable/equatable.dart';

/// The ten rules of FR-036, in their tie-break order.
enum SuggestionRule {
  answerFaster('answer_faster'),
  turnOnRace('turn_on_race'),
  turnOnReminders('turn_on_reminders'),
  callReady('call_ready'),
  recallNotBooked('recall_not_booked'),
  planNotDone('plan_not_done'),
  serviceNoNextStep('service_no_next_step'),
  weakAd('weak_ad'),
  changeMessage('change_message'),
  oldBalances('old_balances');

  const SuggestionRule(this.key);

  /// The key stored in `growth_suggestion_marks.rule_key` and `flow_tasks.suggestion_key`.
  final String key;

  static SuggestionRule? of(String? key) {
    for (final SuggestionRule r in values) {
      if (r.key == key) return r;
    }
    return null;
  }
}

/// What a suggestion's button does (FR-038: never sends, pays, edits an ad or applies a preset).
enum SuggestionButton { openList, makeCallTasks, turnOnFlow, openAd, openMessage, openPresets }

/// One suggestion that holds now, with its count and money at stake.
class Suggestion extends Equatable {
  const Suggestion({
    required this.rule,
    required this.count,
    required this.button,
    this.subjectKey = '',
    this.subjectLabel,
    this.moneyAtStakeMinor,
    this.estimate = false,
    this.contactIds = const <String>[],
  });

  final SuggestionRule rule;
  final int count;
  final SuggestionButton button;
  final String subjectKey;
  final String? subjectLabel;
  final int? moneyAtStakeMinor;
  final bool estimate;

  /// The people behind it (call tasks are made for them).
  final List<String> contactIds;

  @override
  List<Object?> get props => <Object?>[
    rule,
    count,
    button,
    subjectKey,
    moneyAtStakeMinor,
    estimate,
    contactIds,
  ];
}
