import 'package:equatable/equatable.dart';

enum ScheduleKind {
  regular('regular'),
  dated('dated');

  const ScheduleKind(this.value);

  final String value;

  static ScheduleKind fromValue(String? value) =>
      value == 'dated' ? ScheduleKind.dated : ScheduleKind.regular;
}

/// A doctor's week of hours. The regular week always applies; a dated schedule replaces it for its
/// date range (specs/003 data-model "doctor_schedules"). Dates are calendar days, without a time.
class ScheduleEntity extends Equatable {
  const ScheduleEntity({
    required this.id,
    required this.doctorId,
    required this.kind,
    this.validFrom,
    this.validTo,
    this.label,
  });

  final String id;
  final String doctorId;
  final ScheduleKind kind;
  final DateTime? validFrom;
  final DateTime? validTo;
  final String? label;

  static DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Regular covers every date; a dated schedule covers its range, both ends included.
  bool covers(DateTime date) {
    if (kind == ScheduleKind.regular) {
      return true;
    }
    final DateTime d = dayOf(date);
    return !d.isBefore(dayOf(validFrom!)) && !d.isAfter(dayOf(validTo!));
  }

  @override
  List<Object?> get props => <Object?>[id, doctorId, kind, validFrom, validTo, label];
}
