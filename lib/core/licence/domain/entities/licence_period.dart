import 'package:equatable/equatable.dart';

/// One row of `subscriptions`. Dates are date-only (UTC midnight of the clinic date).
class LicencePeriod extends Equatable {
  const LicencePeriod({
    required this.id,
    required this.plan,
    required this.period,
    required this.status,
    required this.startsOn,
    required this.endsOn,
    required this.amountMinor,
    required this.currency,
    required this.createdAt,
  });

  final String id;
  final String plan;
  final String period;

  /// `trial`, `active`, `grace`, `expired` or `suspended`.
  final String status;
  final DateTime startsOn;
  final DateTime endsOn;
  final int? amountMinor;
  final String currency;

  /// A real instant (UTC). It decides which row is latest.
  final DateTime createdAt;

  @override
  List<Object?> get props => <Object?>[
    id,
    plan,
    period,
    status,
    startsOn,
    endsOn,
    amountMinor,
    currency,
    createdAt,
  ];
}
