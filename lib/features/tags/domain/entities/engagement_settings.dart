import 'package:equatable/equatable.dart';

/// One threshold of the temperature (a column of `engagement_settings`), with the range the
/// server accepts and its shipped default.
enum EngagementField {
  hotReplyMinutes('hot_reply_minutes', 1, 1440, 30),
  hotWithinDays('hot_within_days', 1, 30, 2),
  readsNoReplyAfter('reads_no_reply_after', 1, 20, 3),
  doesNotReadAfter('does_not_read_after', 1, 20, 3),
  coldAfterDays('cold_after_days', 1, 365, 14);

  const EngagementField(this.column, this.min, this.max, this.fallback);

  final String column;
  final int min;
  final int max;

  /// The shipped default ("Back to defaults").
  final int fallback;

  bool accepts(int? v) => v != null && v >= min && v <= max;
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
  });

  static const EngagementSettings defaults = EngagementSettings();

  final int hotReplyMinutes;
  final int hotWithinDays;
  final int readsNoReplyAfter;
  final int doesNotReadAfter;
  final int coldAfterDays;

  int valueOf(EngagementField f) => switch (f) {
    EngagementField.hotReplyMinutes => hotReplyMinutes,
    EngagementField.hotWithinDays => hotWithinDays,
    EngagementField.readsNoReplyAfter => readsNoReplyAfter,
    EngagementField.doesNotReadAfter => doesNotReadAfter,
    EngagementField.coldAfterDays => coldAfterDays,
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
    );
  }

  /// The fields of typed [text] that are not a whole number in range (empty when all are fine).
  static Set<EngagementField> invalid(Map<EngagementField, String> text) => <EngagementField>{
    for (final EngagementField f in EngagementField.values)
      if (!f.accepts(int.tryParse((text[f] ?? '').trim()))) f,
  };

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
  ];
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
