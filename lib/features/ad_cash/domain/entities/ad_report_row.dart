import 'package:equatable/equatable.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_person_row.dart';

/// Why a figure is a dash (FR-021), each with its words on the screen.
enum AdDash { noSpend, noRate, noLeads, noBookings, noPaying }

/// The figures of one line (an ad, ad set, campaign, the account, or a bucket without spend), in integer minor
/// units: spend in the ad account's currency, money and costs in the clinic's (research R21, R22).
class AdFigures extends Equatable {
  const AdFigures({
    this.spendMinor = 0,
    this.spendClinicMinor = 0,
    this.conversations = 0,
    this.metaConversations,
    this.leads = 0,
    this.booked = 0,
    this.came = 0,
    this.paying = 0,
    this.paid90Minor = 0,
    this.paidTotalMinor = 0,
    this.costPerLeadMinor,
    this.costPerBookingMinor,
    this.costPerPayingMinor,
    this.roasX1000,
    this.dashes = const <String, AdDash>{},
  });

  final int spendMinor;

  /// Spend converted to the clinic's currency; null when a month has no rate.
  final int? spendClinicMinor;
  final int conversations;

  /// Meta's own count of conversations started; null when Meta gives none for the ad.
  final int? metaConversations;
  final int leads;
  final int booked;
  final int came;
  final int paying;
  final int paid90Minor;
  final int paidTotalMinor;
  final int? costPerLeadMinor;
  final int? costPerBookingMinor;
  final int? costPerPayingMinor;

  /// Real ROAS × 1000 (2484 is shown as ×2.5); null is a dash.
  final int? roasX1000;

  /// The reason of each dash, by figure (`cost_per_lead_minor`, `cost_per_booking_minor`, `cost_per_paying_minor`,
  /// `roas_x1000`).
  final Map<String, AdDash> dashes;

  @override
  List<Object?> get props => <Object?>[
    spendMinor,
    spendClinicMinor,
    conversations,
    metaConversations,
    leads,
    booked,
    came,
    paying,
    paid90Minor,
    paidTotalMinor,
    costPerLeadMinor,
    costPerBookingMinor,
    costPerPayingMinor,
    roasX1000,
    dashes,
  ];
}

enum AdLevel { campaign, adset, ad }

/// A campaign, ad set or ad of the report's tree; a parent's figures are the sum of its children (FR-016).
class AdReportRow extends Equatable {
  const AdReportRow({
    required this.level,
    required this.metaId,
    required this.name,
    required this.figures,
    this.children = const <AdReportRow>[],
    this.people = const <AdPersonRow>[],
    this.alsoTouched = 0,
    this.removedAtMeta = false,
    this.lastMonthRate = false,
    this.currency,
  });

  final AdLevel level;
  final String metaId;
  final String name;
  final AdFigures figures;
  final List<AdReportRow> children;

  /// The people of an ad (FR-023), first touch first.
  final List<AdPersonRow> people;

  /// People whose later touch was this ad (their first ad was another); never in the totals (FR-015).
  final int alsoTouched;
  final bool removedAtMeta;

  /// A month of this line used an earlier month's rate.
  final bool lastMonthRate;

  /// The ad account's currency of the spend.
  final String? currency;

  @override
  List<Object?> get props => <Object?>[
    level,
    metaId,
    name,
    figures,
    children,
    people,
    alsoTouched,
    removedAtMeta,
    lastMonthRate,
    currency,
  ];
}

/// The buckets under the tree (FR-019): outcomes only, no spend.
enum AdBucket { notConnected, post, direct, unknown }

/// A rate used for a month (FR-022): [rateMonth] earlier than [month] is "last month's rate"; null [ratePpm] is
/// "rate not entered".
class AdRateUse extends Equatable {
  const AdRateUse({required this.fromCurrency, required this.month, this.ratePpm, this.rateMonth});

  final String fromCurrency;
  final DateTime month;
  final int? ratePpm;
  final DateTime? rateMonth;

  bool get isLastMonth => rateMonth != null && rateMonth!.isBefore(month);

  @override
  List<Object?> get props => <Object?>[fromCurrency, month, ratePpm, rateMonth];
}

/// Money collected from the period's new ad patients for one service (specs/029 US3). A part payment of an invoice
/// is split over its lines in proportion to their totals (integer arithmetic, rounded down).
class AdServiceRow extends Equatable {
  const AdServiceRow({
    required this.name,
    required this.people,
    required this.collectedMinor,
    this.itemId,
  });

  final String? itemId;

  /// The service as the invoice line names it; empty when the line has no name.
  final String name;
  final int people;
  final int collectedMinor;

  @override
  List<Object?> get props => <Object?>[itemId, name, people, collectedMinor];
}

/// The whole report of one period (research R22): the same figures as the server's `ads_report`.
class AdReport extends Equatable {
  const AdReport({
    required this.campaigns,
    required this.account,
    required this.buckets,
    required this.knownAd,
    required this.direct,
    required this.unknown,
    required this.returningPeople,
    required this.stillCounting,
    required this.mayChange,
    this.rates = const <AdRateUse>[],
    this.accountCurrency,
    this.clinicCurrency = 'EGP',
    this.services = const <AdServiceRow>[],
  });

  /// What the period's new ad patients paid for, most money first (at most 12 services).
  final List<AdServiceRow> services;

  AdReport withServices(List<AdServiceRow> rows) => AdReport(
    campaigns: campaigns,
    account: account,
    buckets: buckets,
    knownAd: knownAd,
    direct: direct,
    unknown: unknown,
    returningPeople: returningPeople,
    stillCounting: stillCounting,
    mayChange: mayChange,
    rates: rates,
    accountCurrency: accountCurrency,
    clinicCurrency: clinicCurrency,
    services: rows,
  );

  final List<AdReportRow> campaigns;
  final AdFigures account;
  final Map<AdBucket, AdFigures> buckets;

  /// The tracking rate (FR-020): new people of the period with a known ad, a direct message, or unknown.
  final int knownAd;
  final int direct;
  final int unknown;
  int get newPeople => knownAd + direct + unknown;
  final int returningPeople;

  /// The 90-day figures of a period ended less than 90 days ago can still grow.
  final bool stillCounting;

  /// The period holds spend of the last 7 days, which Meta may still correct.
  final bool mayChange;
  final List<AdRateUse> rates;

  /// The ad accounts' currency when they share one; null when they differ.
  final String? accountCurrency;
  final String clinicCurrency;

  bool get isEmpty => campaigns.isEmpty && newPeople == 0;

  @override
  List<Object?> get props => <Object?>[
    campaigns,
    account,
    buckets,
    knownAd,
    direct,
    unknown,
    returningPeople,
    stillCounting,
    mayChange,
    rates,
    accountCurrency,
    clinicCurrency,
    services,
  ];
}
