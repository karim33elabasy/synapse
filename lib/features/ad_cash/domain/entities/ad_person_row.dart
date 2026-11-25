import 'package:equatable/equatable.dart';

/// How far a person from an ad got (the people sheet's stage chip, FR-023).
enum AdStage { lead, booked, came, paid }

/// One person an ad brought in the period: their first-touch day and their money (specs/018 FR-023).
class AdPersonRow extends Equatable {
  const AdPersonRow({
    required this.contactId,
    required this.name,
    required this.firstTouch,
    required this.stage,
    required this.paid90Minor,
    required this.paidTotalMinor,
    this.code,
    this.returning = false,
  });

  final String contactId;
  final String? code;
  final String name;

  /// The clinic day of the person's first ad touch.
  final DateTime firstTouch;
  final AdStage stage;
  final int paid90Minor;
  final int paidTotalMinor;

  /// Had a visit, a queue ticket or a payment before the ad (counted only with "New and returning").
  final bool returning;

  @override
  List<Object?> get props => <Object?>[
    contactId,
    code,
    name,
    firstTouch,
    stage,
    paid90Minor,
    paidTotalMinor,
    returning,
  ];
}
