import 'package:equatable/equatable.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';

/// The state of a weekly report (FR-040, FR-044).
enum WeeklyState {
  ready('ready'),
  noActivity('no_activity'),
  clinicOff('clinic_off');

  const WeeklyState(this.code);

  final String code;

  static WeeklyState of(Object? code) => switch (code) {
    'no_activity' => WeeklyState.noActivity,
    'clinic_off' => WeeklyState.clinicOff,
    _ => WeeklyState.ready,
  };
}

/// One figure of a weekly report: the week's value and the week before's (null when it could not be worked out).
class WeeklyFigure extends Equatable {
  const WeeklyFigure({this.thisWeek, this.before});

  final int? thisWeek;
  final int? before;

  static int? _n(Object? v) => v is num ? v.toInt() : null;

  /// From the server's `{this, before}` (growth_report's comparison).
  static WeeklyFigure of(Object? raw) => raw is Map
      ? WeeklyFigure(thisWeek: _n(raw['this']), before: _n(raw['before']))
      : const WeeklyFigure();

  @override
  List<Object?> get props => <Object?>[thisWeek, before];
}

/// An alert open during the week, as the report keeps it.
class WeeklyAlert extends Equatable {
  const WeeklyAlert({
    required this.kind,
    this.subjectLabel,
    this.reason,
    this.openedDay,
    this.closed = false,
  });

  final String kind;
  final String? subjectLabel;
  final String? reason;
  final DateTime? openedDay;
  final bool closed;

  @override
  List<Object?> get props => <Object?>[kind, subjectLabel, reason, openedDay, closed];
}

/// A frozen weekly report (`growth_weekly_reports`, reports.money_ads). Its figures never change; only
/// [lateEntries] is recounted nightly (FR-042).
class WeeklyReport extends Equatable {
  const WeeklyReport({
    required this.id,
    required this.weekStart,
    required this.state,
    required this.preparedAt,
    this.figures = const <String, Object?>{},
    this.alerts = const <WeeklyAlert>[],
    this.suggestions = const <Suggestion>[],
    this.lateEntries = 0,
  });

  final String id;
  final DateTime weekStart;
  final WeeklyState state;
  final DateTime preparedAt;

  /// Each figure with `this` and `before` (research R21).
  final Map<String, Object?> figures;
  final List<WeeklyAlert> alerts;

  /// The top 3 suggestions at preparation.
  final List<Suggestion> suggestions;
  final int lateEntries;

  DateTime get weekEnd => DateTime(weekStart.year, weekStart.month, weekStart.day + 6);

  /// A figure by its key (`leads`, `bookings`, `arrivals`, `revenue_minor`, `spend_minor`, `roas_x1000`,
  /// `message_cost_minor`, `noshow_permille`), or a nested one (`unanswered.late_share_permille`).
  WeeklyFigure figure(String key) {
    Object? v = figures;
    for (final String part in key.split('.')) {
      v = v is Map ? v[part] : null;
    }
    return WeeklyFigure.of(v);
  }

  Map<String, Object?> get _earned => figures['earned'] is Map
      ? (figures['earned']! as Map).cast<String, Object?>()
      : const <String, Object?>{};

  /// "Synapse earned you" this week and the week before.
  WeeklyFigure get earned => WeeklyFigure.of(_earned);

  /// One part of it (`ads`, `flows_new`, `brought_back`) this week and the week before.
  WeeklyFigure earnedPart(String part) {
    final Object? t = _earned['parts_this'];
    final Object? b = _earned['parts_before'];
    return WeeklyFigure(
      thisWeek: t is Map && t[part] is num ? (t[part] as num).toInt() : null,
      before: b is Map && b[part] is num ? (b[part] as num).toInt() : null,
    );
  }

  /// Since the start date to the week's end; null before the start.
  int? get sinceStartMinor {
    final Object? s = figures['earned_since_start'];
    return s is Map && s['amount_minor'] is num ? (s['amount_minor'] as num).toInt() : null;
  }

  bool get adsConnected => figures['ads_connected'] == true;

  /// The WhatsApp number's quality at the end of the week and of the week before.
  (String?, String?) get waQuality {
    final Object? q = figures['wa_quality'];
    return q is Map ? (q['this'] as String?, q['before'] as String?) : (null, null);
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    weekStart,
    state,
    preparedAt,
    figures,
    alerts,
    suggestions,
    lateEntries,
  ];
}
