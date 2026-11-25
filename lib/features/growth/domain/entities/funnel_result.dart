import 'package:equatable/equatable.dart';

/// The funnel's steps (research R12).
enum FunnelStep { lead, talked, ready, booked, arrived, paid }

/// Why a person of the cohort was lost (the nine reasons of a lost journey, the old free text, and the signals).
enum LossReason {
  price,
  otherClinic,
  farOrTiming,
  fear,
  later,
  noAnswer,
  wrongNumber,
  notInterested,
  other,
  otherWritten,
  stop,
  cantReach,
  wentQuiet,
  aiConcern,
}

/// The funnel of a cohort: per step the people who reached it and those who reached a later step without it.
class FunnelResult extends Equatable {
  const FunnelResult({
    required this.counts,
    required this.skipped,
    this.medianMinutesToBooking,
    this.loss = const <LossReason, int>{},
  });

  final Map<FunnelStep, int> counts;
  final Map<FunnelStep, int> skipped;
  final int? medianMinutesToBooking;
  final Map<LossReason, int> loss;

  @override
  List<Object?> get props => <Object?>[counts, skipped, medianMinutesToBooking, loss];
}
