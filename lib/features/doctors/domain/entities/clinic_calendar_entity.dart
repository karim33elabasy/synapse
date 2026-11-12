import 'package:equatable/equatable.dart';

/// The clinic's calendar: its IANA time zone and the ISO weekday its week starts on (specs/003 R4).
class ClinicCalendarEntity extends Equatable {
  const ClinicCalendarEntity({required this.timezone, required this.weekStart});

  static const String defaultTimezone = 'Africa/Cairo';

  final String timezone;
  final int weekStart;

  @override
  List<Object?> get props => <Object?>[timezone, weekStart];
}
