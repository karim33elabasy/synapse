import 'package:equatable/equatable.dart';

/// The report's period and who is counted (specs/018 ui-contract "Period" and "Who"). Days are the clinic's days;
/// [to] is included.
class AdReportFilter extends Equatable {
  const AdReportFilter({required this.from, required this.to, this.withReturning = false});

  /// The last full month before [today] (the default period).
  factory AdReportFilter.lastMonth(DateTime today) {
    final DateTime first = DateTime(today.year, today.month - 1);
    return AdReportFilter(from: first, to: DateTime(today.year, today.month, 0));
  }

  /// This month, from its first day to [today].
  factory AdReportFilter.thisMonth(DateTime today) => AdReportFilter(
    from: DateTime(today.year, today.month),
    to: DateTime(today.year, today.month, today.day),
  );

  /// The last three full months before [today].
  factory AdReportFilter.last3Months(DateTime today) => AdReportFilter(
    from: DateTime(today.year, today.month - 3),
    to: DateTime(today.year, today.month, 0),
  );

  /// The longest period the report accepts (the server's `ads_report` refuses more than 400 days).
  static const int maxDays = 400;

  final DateTime from;
  final DateTime to;

  /// Also count people who had a visit, a queue ticket or a payment before their first ad (FR-018).
  final bool withReturning;

  /// Whether the period can be worked out: [from] not after [to], at most [maxDays].
  bool get isValid => !from.isAfter(to) && to.difference(from).inDays <= maxDays;

  AdReportFilter copyWith({DateTime? from, DateTime? to, bool? withReturning}) => AdReportFilter(
    from: from ?? this.from,
    to: to ?? this.to,
    withReturning: withReturning ?? this.withReturning,
  );

  @override
  List<Object?> get props => <Object?>[from, to, withReturning];
}
