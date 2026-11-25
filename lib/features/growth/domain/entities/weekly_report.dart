import 'package:equatable/equatable.dart';

/// The state of a weekly report (FR-040).
enum WeeklyState { ready, noActivity, clinicOff }

/// A frozen weekly report (`growth_weekly_reports`, reports.money_ads). Its figures never change; only
/// [lateEntries] is recounted nightly.
class WeeklyReport extends Equatable {
  const WeeklyReport({
    required this.id,
    required this.weekStart,
    required this.state,
    required this.preparedAt,
    this.figures = const <String, Object?>{},
    this.alerts = const <Object?>[],
    this.suggestions = const <Object?>[],
    this.lateEntries = 0,
  });

  final String id;
  final DateTime weekStart;
  final WeeklyState state;
  final DateTime preparedAt;

  /// Each figure with `this` and `before` (research R21).
  final Map<String, Object?> figures;
  final List<Object?> alerts;
  final List<Object?> suggestions;
  final int lateEntries;

  DateTime get weekEnd => DateTime(weekStart.year, weekStart.month, weekStart.day + 6);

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
