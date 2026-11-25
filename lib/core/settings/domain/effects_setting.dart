/// The "Visual effects" choice of this PC (Settings › This PC). `auto` lets the app measure
/// this PC and step down by itself (specs/020 research R5); the other three are a hand choice.
enum EffectsSetting {
  auto('auto'),
  full('full'),
  light('light'),
  off('off');

  const EffectsSetting(this.value);

  /// Stored text code. Never store the enum name or index.
  final String value;

  /// An unknown or missing value reads as [auto].
  static EffectsSetting fromValue(String? value) {
    for (final EffectsSetting s in EffectsSetting.values) {
      if (s.value == value) {
        return s;
      }
    }
    return EffectsSetting.auto;
  }
}

/// The level the interface is drawn at (resolved from [EffectsSetting]). Full = real blur on
/// floating layers, ambient light and glow; Light = no blur; Off = solid surfaces only.
enum EffectsLevel {
  full('full'),
  light('light'),
  off('off');

  const EffectsLevel(this.value);

  final String value;

  /// An unknown or missing value reads as [full] (the starting level of Automatic).
  static EffectsLevel fromValue(String? value) {
    for (final EffectsLevel l in EffectsLevel.values) {
      if (l.value == value) {
        return l;
      }
    }
    return EffectsLevel.full;
  }

  /// One step down: full, light, off (off stays off).
  EffectsLevel get lower => switch (this) {
    EffectsLevel.full => EffectsLevel.light,
    EffectsLevel.light => EffectsLevel.off,
    EffectsLevel.off => EffectsLevel.off,
  };

  /// One step up (off, light, full; full stays full).
  EffectsLevel get higher => switch (this) {
    EffectsLevel.off => EffectsLevel.light,
    EffectsLevel.light => EffectsLevel.full,
    EffectsLevel.full => EffectsLevel.full,
  };
}

/// Why the governor stepped down; stored with the level.
enum AutoEffectsReason {
  p90Raster('p90_raster'),
  overBudget('over_budget'),
  none('none');

  const AutoEffectsReason(this.value);

  final String value;

  static AutoEffectsReason fromValue(String? value) {
    for (final AutoEffectsReason r in AutoEffectsReason.values) {
      if (r.value == value) {
        return r;
      }
    }
    return AutoEffectsReason.none;
  }
}

/// What the Automatic level learned about this PC, kept between sessions.
class AutoEffects {
  const AutoEffects({required this.level, required this.reason, required this.at});

  final EffectsLevel level;
  final AutoEffectsReason reason;
  final DateTime at;

  /// The stored JSON, or null for anything missing or malformed (the PC then starts at full).
  static AutoEffects? tryParse(Map<String, Object?>? json) {
    if (json == null) {
      return null;
    }
    final Object? at = json['at'];
    final DateTime? when = at is String ? DateTime.tryParse(at) : null;
    if (when == null) {
      return null;
    }
    return AutoEffects(
      level: EffectsLevel.fromValue(json['level'] as String?),
      reason: AutoEffectsReason.fromValue(json['reason'] as String?),
      at: when,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'level': level.value,
    'reason': reason.value,
    'at': at.toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      other is AutoEffects && other.level == level && other.reason == reason && other.at == at;

  @override
  int get hashCode => Object.hash(level, reason, at);
}
