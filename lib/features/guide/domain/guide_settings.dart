import 'package:equatable/equatable.dart';

/// The owner's choices for the clinic's guided steps (`organizations.settings.guide`, specs/013 R10).
class GuideSettings extends Equatable {
  const GuideSettings({
    this.offFlows = const <String>{},
    this.offSteps = const <String>{},
    this.longWaitMin,
    this.closeWarnMin = 30,
    this.closeAt,
    this.offlineWarnH = 2,
    this.doctorLateMin = 20,
  });

  factory GuideSettings.fromJson(Object? raw) {
    if (raw is! Map) {
      return const GuideSettings();
    }
    Set<String> strings(Object? v) => v is List ? v.whereType<String>().toSet() : const <String>{};
    int? number(Object? v, int min, int max) {
      final int? n = v is int ? v : (v is num ? v.round() : int.tryParse('$v'));
      return n == null || n < min || n > max ? null : n;
    }

    final Object? close = raw['close_at'];
    final int? closeAt = close is String ? _minutesOf(close) : null;
    return GuideSettings(
      offFlows: strings(raw['off_flows']),
      offSteps: strings(raw['off_steps']),
      longWaitMin: number(raw['long_wait_min'], 5, 240),
      closeWarnMin: number(raw['close_warn_min'], 0, 180) ?? 30,
      closeAt: closeAt,
      offlineWarnH: number(raw['offline_warn_h'], 1, 48) ?? 2,
      doctorLateMin: number(raw['doctor_late_min'], 5, 120) ?? 20,
    );
  }

  final Set<String> offFlows;

  /// `flow.step` keys turned off (never a required step: the server refuses those).
  final Set<String> offSteps;

  /// Minutes before a wait counts as long; null keeps each doctor's own booking setting.
  final int? longWaitMin;
  final int closeWarnMin;

  /// A fixed closing time in minutes since midnight; null means "from the doctors' hours".
  final int? closeAt;
  final int offlineWarnH;
  final int doctorLateMin;

  bool flowOff(String flow) => offFlows.contains(flow);

  bool stepOff(String flow, String step) => offSteps.contains('$flow.$step');

  /// The patch `set_clinic_rules` takes (`{"guide": …}`); a cleared closing time is sent as null.
  Map<String, Object?> toJson() => <String, Object?>{
    'off_flows': (offFlows.toList()..sort()),
    'off_steps': (offSteps.toList()..sort()),
    'long_wait_min': longWaitMin,
    'close_warn_min': closeWarnMin,
    'close_at': closeAt == null ? null : hhmm(closeAt!),
    'offline_warn_h': offlineWarnH,
    'doctor_late_min': doctorLateMin,
  };

  GuideSettings copyWith({
    Set<String>? offFlows,
    Set<String>? offSteps,
    int? longWaitMin,
    bool clearLongWait = false,
    int? closeWarnMin,
    int? closeAt,
    bool clearCloseAt = false,
    int? offlineWarnH,
    int? doctorLateMin,
  }) => GuideSettings(
    offFlows: offFlows ?? this.offFlows,
    offSteps: offSteps ?? this.offSteps,
    longWaitMin: clearLongWait ? null : (longWaitMin ?? this.longWaitMin),
    closeWarnMin: closeWarnMin ?? this.closeWarnMin,
    closeAt: clearCloseAt ? null : (closeAt ?? this.closeAt),
    offlineWarnH: offlineWarnH ?? this.offlineWarnH,
    doctorLateMin: doctorLateMin ?? this.doctorLateMin,
  );

  static int? _minutesOf(String v) {
    final RegExpMatch? m = RegExp(r'^([01][0-9]|2[0-3]):([0-5][0-9])$').firstMatch(v);
    return m == null ? null : int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  }

  static String hhmm(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  @override
  List<Object?> get props => <Object?>[
    offFlows,
    offSteps,
    longWaitMin,
    closeWarnMin,
    closeAt,
    offlineWarnH,
    doctorLateMin,
  ];
}
