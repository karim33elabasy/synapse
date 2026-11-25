import 'package:equatable/equatable.dart';

/// The period presets of the Growth screens (specs/019 R7); `custom` is any range of at most [GrowthPeriod.maxDays].
enum GrowthPreset { today, thisWeek, lastWeek, thisMonth, lastMonth, custom }

/// A range of clinic days, both ends included, as dates (no time of day).
class GrowthPeriod extends Equatable {
  GrowthPeriod({required DateTime from, required DateTime to, this.preset = GrowthPreset.custom})
    : from = DateTime(from.year, from.month, from.day),
      to = DateTime(to.year, to.month, to.day);

  /// The longest range the server's growth_report accepts.
  static const int maxDays = 400;

  final DateTime from;
  final DateTime to;
  final GrowthPreset preset;

  /// Days in the period, both ends included (calendar days, so a clock change never shortens it).
  int get days =>
      DateTime.utc(
        to.year,
        to.month,
        to.day,
      ).difference(DateTime.utc(from.year, from.month, from.day)).inDays +
      1;

  bool get isValid => !to.isBefore(from) && days <= maxDays;

  bool contains(DateTime day) {
    final DateTime d = DateTime(day.year, day.month, day.day);
    return !d.isBefore(from) && !d.isAfter(to);
  }

  /// The period of the same length that ends the day before [from] (every tile is compared with it).
  GrowthPeriod previous() {
    final DateTime end = DateTime(from.year, from.month, from.day - 1);
    return GrowthPeriod(from: DateTime(end.year, end.month, end.day - (days - 1)), to: end);
  }

  @override
  List<Object?> get props => <Object?>[from, to, preset];
}
