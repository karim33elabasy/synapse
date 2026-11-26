import 'package:equatable/equatable.dart';

/// What the plain ROAS card can say (specs/023 US4).
enum RoasState {
  /// No ad account is connected: the card explains that Meta is not connected yet.
  notConnected,

  /// Connected, but the ads spent nothing in the period.
  noSpend,

  /// The ad account spends in another currency and a month of the period has no rate.
  noRate,

  /// Spend and money back can be compared.
  ready,
}

/// One campaign of the card's short list.
class RoasCampaign extends Equatable {
  const RoasCampaign({
    required this.name,
    required this.spendMinor,
    required this.revenueMinor,
    this.roasX1000,
  });

  final String name;

  /// In the clinic's currency; null when a month has no rate.
  final int? spendMinor;

  /// Paid within 90 days by the new people this campaign brought.
  final int revenueMinor;

  /// Null is a dash (no spend, or no rate).
  final int? roasX1000;

  @override
  List<Object?> get props => <Object?>[name, spendMinor, revenueMinor, roasX1000];
}

/// "Every 1 pound you spent on ads brought you back X" for a period (specs/023 US4), from 018's report on this PC:
/// the account's spend in the clinic's currency against what new patients from ads paid within 90 days, and the
/// campaigns best first.
class RoasCard extends Equatable {
  const RoasCard({
    required this.state,
    this.spendMinor,
    this.revenueMinor = 0,
    this.roasX1000,
    this.campaigns = const <RoasCampaign>[],
    this.moreCampaigns = 0,
    this.stillCounting = false,
  });

  const RoasCard.notConnected() : this(state: RoasState.notConnected);

  final RoasState state;
  final int? spendMinor;
  final int revenueMinor;
  final int? roasX1000;

  /// At most [RoasCard.listSize], best return first.
  final List<RoasCampaign> campaigns;

  /// Campaigns with spend or money not in [campaigns].
  final int moreCampaigns;

  /// The period ended less than 90 days ago: money can still come in.
  final bool stillCounting;

  static const int listSize = 5;

  @override
  List<Object?> get props => <Object?>[
    state,
    spendMinor,
    revenueMinor,
    roasX1000,
    campaigns,
    moreCampaigns,
    stillCounting,
  ];
}
