import 'package:equatable/equatable.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';

/// The funnel's steps (research R12).
enum FunnelStep { lead, talked, ready, booked, arrived, paid }

/// Why a person of the cohort was lost: the nine reasons of a lost journey, the old free text, and the signals
/// (R12). [key] is the server's key in `growth_report`'s loss table.
enum LossReason {
  price('price'),
  otherClinic('other_clinic'),
  farOrTiming('far_or_timing'),
  fear('fear'),
  later('later'),
  noAnswer('no_answer'),
  wrongNumber('wrong_number'),
  notInterested('not_interested'),
  other('other'),
  otherWritten('other_written'),
  stop('stop'),
  cantReach('cant_reach'),
  wentQuiet('went_quiet'),
  aiConcern('ai_concern');

  const LossReason(this.key);

  final String key;

  /// The nine reasons a member picks when marking a journey lost (FR-023), in the list's order.
  static const List<LossReason> lostCodes = <LossReason>[
    price,
    otherClinic,
    farOrTiming,
    fear,
    later,
    noAnswer,
    wrongNumber,
    notInterested,
    other,
  ];

  static LossReason? fromKey(String? key) {
    for (final LossReason r in values) {
      if (r.key == key) {
        return r;
      }
    }
    return null;
  }
}

/// The funnel's filter: a source (null = all) and, for reports.money_ads, one campaign.
class FunnelFilter extends Equatable {
  const FunnelFilter({this.source, this.campaignId});

  final LeadSource? source;
  final String? campaignId;

  @override
  List<Object?> get props => <Object?>[source, campaignId];
}

/// The funnel of a cohort: per step the people who reached it and those who reached a later step without it, the
/// median minutes from the first message to the booking and the loss table with the people behind each reason.
class FunnelResult extends Equatable {
  const FunnelResult({
    required this.counts,
    required this.skipped,
    this.medianMinutesToBooking,
    this.loss = const <LossReason, int>{},
    this.lossPeople = const <LossReason, List<String>>{},
  });

  final Map<FunnelStep, int> counts;
  final Map<FunnelStep, int> skipped;
  final int? medianMinutesToBooking;
  final Map<LossReason, int> loss;
  final Map<LossReason, List<String>> lossPeople;

  int count(FunnelStep s) => counts[s] ?? 0;

  /// The share of the cohort that reached [s], in permille, rounded down (null without leads).
  int? overallPermille(FunnelStep s) {
    final int lead = count(FunnelStep.lead);
    return lead == 0 ? null : count(s) * 1000 ~/ lead;
  }

  @override
  List<Object?> get props => <Object?>[counts, skipped, medianMinutesToBooking, loss, lossPeople];
}
