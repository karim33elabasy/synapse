import 'package:equatable/equatable.dart';

/// Where a conversation's rating came from (`conversations.rating_source`).
enum RatingSource {
  ai('ai'),
  automatic('automatic'),
  manual('manual');

  const RatingSource(this.value);

  final String value;

  static RatingSource? fromValue(String? v) {
    for (final RatingSource s in values) {
      if (s.value == v) {
        return s;
      }
    }
    return null;
  }
}

/// The fixed concerns of a rating (FR-050) and their bit in `conversations.ai_concerns`.
enum RatingConcern {
  price(1),
  clean(2),
  fear(4),
  place(8),
  doctor(16),
  length(32);

  const RatingConcern(this.bit);

  final int bit;

  /// The concerns set in [mask], in the fixed order.
  static List<RatingConcern> of(int mask) => <RatingConcern>[
    for (final RatingConcern c in values)
      if (mask & c.bit != 0) c,
  ];

  /// The mask of [concerns].
  static int maskOf(Iterable<RatingConcern> concerns) =>
      concerns.fold(0, (int m, RatingConcern c) => m | c.bit);
}

/// The service of a rating: one of the clinic's services, a general check-up, or not clear (decision 7).
abstract final class RatingServiceKey {
  static const String item = 'item';
  static const String generalCheckup = 'general_checkup';
  static const String unclear = 'unclear';
}

/// One of the clinic's services, to pick in the change dialog.
class RatingServiceOption extends Equatable {
  const RatingServiceOption({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => <Object?>[id, name];
}

/// A conversation's rating as this PC has it (specs/017 US8, synced `conversations` columns): grade, score, service,
/// concerns, the reason sentence, confidence, where it came from, and whether something waits for the AI.
class ConversationRating extends Equatable {
  const ConversationRating({
    required this.conversationId,
    this.grade,
    this.source,
    this.score,
    this.itemId,
    this.itemName,
    this.serviceKey,
    this.concerns = 0,
    this.reason,
    this.confidence,
    this.checked = false,
    this.needsRating = false,
    this.ratedAt,
    this.byName,
    this.rateNowUsedToday = 0,
  });

  final String conversationId;

  /// `hot`, `warm` or `cold`; null when not rated yet.
  final String? grade;
  final RatingSource? source;

  /// 0–100, from the AI only.
  final int? score;
  final String? itemId;

  /// The service's name in the clinic's catalogue.
  final String? itemName;

  /// [RatingServiceKey]; null when none.
  final String? serviceKey;
  final int concerns;

  /// The AI's sentence, or the note of a hand rating.
  final String? reason;

  /// `high`, `medium`, `low`; AI only.
  final String? confidence;

  /// A low-confidence rating reception checked ("Looks right").
  final bool checked;

  /// Something waits for the AI (Rate now has work).
  final bool needsRating;
  final DateTime? ratedAt;

  /// Who changed it by hand (the member's name), when known.
  final String? byName;

  /// Rate now presses of the clinic's day (`messaging_settings.rate_now_used`).
  final int rateNowUsedToday;

  bool get rated => grade != null;

  /// A low-confidence AI rating nobody checked: it does not count in the temperature yet.
  bool get needsCheck => source == RatingSource.ai && confidence == 'low' && !checked;

  @override
  List<Object?> get props => <Object?>[
    conversationId,
    grade,
    source,
    score,
    itemId,
    itemName,
    serviceKey,
    concerns,
    reason,
    confidence,
    checked,
    needsRating,
    ratedAt,
    byName,
    rateNowUsedToday,
  ];
}
