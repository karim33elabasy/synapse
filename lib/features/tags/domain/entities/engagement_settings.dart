import 'package:equatable/equatable.dart';

/// One threshold of the temperature (a column of `engagement_settings`), with the range the
/// server accepts and its shipped default.
enum EngagementField {
  hotReplyMinutes('hot_reply_minutes', 1, 1440, 30),
  hotWithinDays('hot_within_days', 1, 30, 2),
  readsNoReplyAfter('reads_no_reply_after', 1, 20, 3),
  doesNotReadAfter('does_not_read_after', 1, 20, 3),
  coldAfterDays('cold_after_days', 1, 365, 14),

  // The final temperature (specs/017 decision 6, research R30): the weight of the AI rating and the two minimums.
  // The weight's shipped value is 0 until trial T5 passes (T046); the decided 50 is set then (T053).
  intentWeight('intent_weight', 0, 100, 0),
  hotMin('hot_min', 1, 100, 70),
  warmMin('warm_min', 0, 99, 40);

  const EngagementField(this.column, this.min, this.max, this.fallback);

  final String column;
  final int min;
  final int max;

  /// The shipped default ("Back to defaults").
  final int fallback;

  bool accepts(int? v) => v != null && v >= min && v <= max;

  /// The three fields of the AI rating in the temperature (shown under their own heading).
  bool get isIntent => this == intentWeight || this == hotMin || this == warmMin;
}

/// The clinic's temperature thresholds (specs/016 data-model `engagement_settings`): one row per
/// clinic, written by a member with `tags.manage` through `merge_row`; the server recomputes the
/// temperatures when it changes. A clinic that never changed them uses [defaults].
class EngagementSettings extends Equatable {
  const EngagementSettings({
    this.hotReplyMinutes = 30,
    this.hotWithinDays = 2,
    this.readsNoReplyAfter = 3,
    this.doesNotReadAfter = 3,
    this.coldAfterDays = 14,
    this.intentWeight = 0,
    this.hotMin = 70,
    this.warmMin = 40,
  });

  static const EngagementSettings defaults = EngagementSettings();

  final int hotReplyMinutes;
  final int hotWithinDays;
  final int readsNoReplyAfter;
  final int doesNotReadAfter;
  final int coldAfterDays;

  /// 0–100: how much the conversation's rating counts against what the person does.
  final int intentWeight;

  /// Ready at this joined score or more; Interested at [warmMin] or more (below [hotMin]).
  final int hotMin;
  final int warmMin;

  int valueOf(EngagementField f) => switch (f) {
    EngagementField.hotReplyMinutes => hotReplyMinutes,
    EngagementField.hotWithinDays => hotWithinDays,
    EngagementField.readsNoReplyAfter => readsNoReplyAfter,
    EngagementField.doesNotReadAfter => doesNotReadAfter,
    EngagementField.coldAfterDays => coldAfterDays,
    EngagementField.intentWeight => intentWeight,
    EngagementField.hotMin => hotMin,
    EngagementField.warmMin => warmMin,
  };

  /// From the five values by field; a missing or broken one keeps its default.
  static EngagementSettings fromValues(Map<EngagementField, int?> v) {
    int pick(EngagementField f) => f.accepts(v[f]) ? v[f]! : f.fallback;
    return EngagementSettings(
      hotReplyMinutes: pick(EngagementField.hotReplyMinutes),
      hotWithinDays: pick(EngagementField.hotWithinDays),
      readsNoReplyAfter: pick(EngagementField.readsNoReplyAfter),
      doesNotReadAfter: pick(EngagementField.doesNotReadAfter),
      coldAfterDays: pick(EngagementField.coldAfterDays),
      intentWeight: pick(EngagementField.intentWeight),
      hotMin: pick(EngagementField.hotMin),
      warmMin: pick(EngagementField.warmMin),
    );
  }

  /// The fields of typed [text] that are not a whole number in range (empty when all are fine).
  static Set<EngagementField> invalid(Map<EngagementField, String> text) {
    final Set<EngagementField> bad = <EngagementField>{
      for (final EngagementField f in EngagementField.values)
        if (!f.accepts(int.tryParse((text[f] ?? '').trim()))) f,
    };
    if (orderBroken(text)) {
      bad.add(EngagementField.warmMin);
    }
    return bad;
  }

  /// Interested must start below Ready (the server's check `warm_min < hot_min`).
  static bool orderBroken(Map<EngagementField, String> text) {
    final int? hot = int.tryParse((text[EngagementField.hotMin] ?? '').trim());
    final int? warm = int.tryParse((text[EngagementField.warmMin] ?? '').trim());
    return hot != null && warm != null && warm >= hot;
  }

  /// [text] as settings; null when one of them is not valid.
  static EngagementSettings? parse(Map<EngagementField, String> text) {
    if (invalid(text).isNotEmpty) {
      return null;
    }
    return fromValues(<EngagementField, int?>{
      for (final EngagementField f in EngagementField.values) f: int.parse(text[f]!.trim()),
    });
  }

  Map<String, Object?> toRow() => <String, Object?>{
    for (final EngagementField f in EngagementField.values) f.column: valueOf(f),
  };

  @override
  List<Object?> get props => <Object?>[
    hotReplyMinutes,
    hotWithinDays,
    readsNoReplyAfter,
    doesNotReadAfter,
    coldAfterDays,
    intentWeight,
    hotMin,
    warmMin,
  ];
}

/// AI rating for this clinic (owner's decision 2026-11-25, specs/017 decision 13): the clinic's own switch
/// (`engagement_settings.ai_rating`, written by a member with `tags.manage`) under the platform: Synapse's
/// `ai_settings` (on with a key, mirrored on the row as `ai_platform_on`) and the remote switch "ai" of
/// `app_config`. Conversations are rated only when [effective].
class AiRatingSwitch extends Equatable {
  const AiRatingSwitch({this.clinicOn = true, this.platformOn = false});

  /// The clinic's own choice; on until the owner turns it off.
  final bool clinicOn;

  /// Synapse has the feature on for this clinic.
  final bool platformOn;

  bool get effective => clinicOn && platformOn;

  @override
  List<Object?> get props => <Object?>[clinicOn, platformOn];
}

/// How many people are hot, warm and cold with some thresholds.
class TemperatureCounts extends Equatable {
  const TemperatureCounts({this.hot = 0, this.warm = 0, this.cold = 0});

  final int hot;
  final int warm;
  final int cold;

  @override
  List<Object?> get props => <Object?>[hot, warm, cold];
}
