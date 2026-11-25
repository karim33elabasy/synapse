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

  /// The rule's place in the tie-break order (1–10, FR-035).
  int get rank => index + 1;

  static SuggestionRule? of(String? key) {
    for (final SuggestionRule r in values) {
      if (r.key == key) return r;
    }
    return null;
  }
}

/// What a suggestion's button does (FR-038: never sends, pays, edits an ad or applies a preset). Only
/// [makeCallTasks] writes anything (reception's call tasks); every other button opens a screen, and [askTeam] is the
/// line "Ask the Synapse team to turn it on" instead of a button.
enum SuggestionButton {
  openList('open_list'),
  turnOnFlow('turn_on_flow'),
  askTeam('ask_team'),
  makeCallTasks('make_call_tasks'),
  openNextSteps('open_next_steps'),
  openAd('open_ad'),
  openMessage('open_message'),
  openDebts('open_debts');

  const SuggestionButton(this.code);

  /// The server's `button` value (`growth_suggestions`).
  final String code;

  static SuggestionButton? of(String? code) {
    for (final SuggestionButton b in values) {
      if (b.code == code) return b;
    }
    return null;
  }
}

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
    this.numbers = const <String, Object?>{},
    this.marked = false,
  });

  final SuggestionRule rule;
  final int count;
  final SuggestionButton button;

  /// The flow, item, ad or message step the suggestion is about ('' when the rule has none).
  final String subjectKey;
  final String? subjectLabel;
  final int? moneyAtStakeMinor;
  final bool estimate;

  /// The people behind it (call tasks are made for them).
  final List<String> contactIds;

  /// The figures behind the sentence (days, hours, rate, the weak ad's multiple and the best ad …).
  final Map<String, Object?> numbers;

  /// A Done / Not now mark still hides it (only when marked ones were asked for).
  final bool marked;

  /// The server's form (`growth_weekly_reports.suggestions`, `growth_suggestions`): rule, count, money at stake,
  /// estimate, subject, label, button and numbers.
  static Suggestion? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final SuggestionRule? rule = SuggestionRule.of(raw['rule'] as String?);
    final SuggestionButton? button = SuggestionButton.of(raw['button'] as String?);
    if (rule == null || button == null) {
      return null;
    }
    final Object? money = raw['money_minor'];
    final Object? numbers = raw['numbers'];
    return Suggestion(
      rule: rule,
      count: (raw['count'] as num?)?.toInt() ?? 0,
      button: button,
      subjectKey: (raw['subject'] as String?) ?? '',
      subjectLabel: raw['label'] as String?,
      moneyAtStakeMinor: money is num ? money.toInt() : null,
      estimate: raw['estimate'] == true,
      numbers: numbers is Map ? numbers.cast<String, Object?>() : const <String, Object?>{},
      marked: raw['marked'] == true,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    rule,
    count,
    button,
    subjectKey,
    subjectLabel,
    moneyAtStakeMinor,
    estimate,
    contactIds,
    numbers,
    marked,
  ];
}

/// A Done / Not now mark (`growth_suggestion_marks`): it hides its rule (or only its subject) until [until].
class SuggestionMark extends Equatable {
  const SuggestionMark({
    required this.rule,
    required this.until,
    required this.createdAt,
    this.subjectKey = '',
  });

  final String rule;
  final String subjectKey;
  final DateTime until;
  final DateTime createdAt;

  @override
  List<Object?> get props => <Object?>[rule, subjectKey, until, createdAt];
}
