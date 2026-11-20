import 'package:equatable/equatable.dart';

/// The quick choices of a report's dates (contracts/ui-contract.md "/reports").
enum ReportPeriodPreset { today, thisWeek, thisMonth, lastMonth, custom }

/// How a report's rows are grouped (each report offers the ones that make sense for it).
enum ReportGroupBy { day, month, method, doctor, service, category, branch, source, hour, weekday }

/// The dates a report covers, both ends included, as clinic days (`yyyy-MM-dd`).
class ReportPeriod extends Equatable {
  const ReportPeriod({required this.preset, required this.fromDay, required this.toDay});

  /// [preset] around [today] (the clinic's date). A week starts on [weekStart]
  /// (`DateTime.saturday` in Egypt); "this week" and "this month" end today.
  factory ReportPeriod.of(
    ReportPeriodPreset preset,
    DateTime today, {
    int weekStart = DateTime.saturday,
  }) {
    final DateTime t = DateTime(today.year, today.month, today.day);
    switch (preset) {
      case ReportPeriodPreset.today:
      case ReportPeriodPreset.custom:
        return ReportPeriod(preset: preset, fromDay: day(t), toDay: day(t));
      case ReportPeriodPreset.thisWeek:
        final int back = (t.weekday - weekStart + 7) % 7;
        return ReportPeriod(
          preset: preset,
          fromDay: day(DateTime(t.year, t.month, t.day - back)),
          toDay: day(t),
        );
      case ReportPeriodPreset.thisMonth:
        return ReportPeriod(preset: preset, fromDay: day(DateTime(t.year, t.month)), toDay: day(t));
      case ReportPeriodPreset.lastMonth:
        return ReportPeriod(
          preset: preset,
          fromDay: day(DateTime(t.year, t.month - 1)),
          toDay: day(DateTime(t.year, t.month, 0)),
        );
    }
  }

  /// A range the person picked; the ends are put in order.
  factory ReportPeriod.custom(DateTime from, DateTime to) {
    final String a = day(from);
    final String b = day(to);
    return ReportPeriod(
      preset: ReportPeriodPreset.custom,
      fromDay: a.compareTo(b) <= 0 ? a : b,
      toDay: a.compareTo(b) <= 0 ? b : a,
    );
  }

  final ReportPeriodPreset preset;
  final String fromDay;
  final String toDay;

  bool get isOneDay => fromDay == toDay;

  /// `yyyy-MM-dd` of [d].
  static String day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// [dayText] moved by [days].
  static String shift(String dayText, int days) {
    final DateTime d = DateTime.parse(dayText);
    return day(DateTime(d.year, d.month, d.day + days));
  }

  /// Whole days from [a] to [b] (`b − a`).
  static int daysBetween(String a, String b) =>
      DateTime.utc(
            int.parse(b.substring(0, 4)),
            int.parse(b.substring(5, 7)),
            int.parse(b.substring(8, 10)),
          )
          .difference(
            DateTime.utc(
              int.parse(a.substring(0, 4)),
              int.parse(a.substring(5, 7)),
              int.parse(a.substring(8, 10)),
            ),
          )
          .inDays;

  @override
  List<Object?> get props => <Object?>[preset, fromDay, toDay];
}

/// Everything a report is asked for: dates, and the branch, doctor, grouping, member and action
/// where the report offers them (null = all).
class ReportFilter extends Equatable {
  const ReportFilter({
    required this.period,
    this.branchId,
    this.doctorId,
    this.groupBy,
    this.memberId,
    this.action,
  });

  final ReportPeriod period;
  final String? branchId;
  final String? doctorId;
  final ReportGroupBy? groupBy;

  /// The activity log: one member, one action.
  final String? memberId;
  final String? action;

  String get fromDay => period.fromDay;
  String get toDay => period.toDay;

  ReportFilter copyWith({
    ReportPeriod? period,
    String? Function()? branchId,
    String? Function()? doctorId,
    ReportGroupBy? Function()? groupBy,
    String? Function()? memberId,
    String? Function()? action,
  }) => ReportFilter(
    period: period ?? this.period,
    branchId: branchId == null ? this.branchId : branchId(),
    doctorId: doctorId == null ? this.doctorId : doctorId(),
    groupBy: groupBy == null ? this.groupBy : groupBy(),
    memberId: memberId == null ? this.memberId : memberId(),
    action: action == null ? this.action : action(),
  );

  @override
  List<Object?> get props => <Object?>[period, branchId, doctorId, groupBy, memberId, action];
}
