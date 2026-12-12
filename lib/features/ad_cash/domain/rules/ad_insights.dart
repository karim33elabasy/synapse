import 'package:equatable/equatable.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/rules/figures.dart';

/// What the owner could do about a campaign, in the order the card lists them (specs/029 US3).
enum AdAdviceKind {
  /// It spent a real share of the budget and brought no one.
  pauseNoLeads,

  /// Its period is closed (90 days passed) and it brought back less than it cost.
  pauseLosing,

  /// Most of its leads never booked: the leak is at the reception, not in the ad.
  leadsNotBooking,

  /// Many of its bookings did not come.
  noShows,

  /// The best campaign and already paying well: more budget goes here first.
  moreBudget,

  /// Too many new people have no known source, so every figure above is partial.
  weakTracking,
}

/// One suggestion with the numbers its sentence needs. [metaId] is null for clinic-wide advice.
class AdAdvice extends Equatable {
  const AdAdvice({
    required this.kind,
    this.metaId,
    this.name = '',
    this.spendClinicMinor = 0,
    this.roasX1000,
    this.a = 0,
    this.b = 0,
  });

  final AdAdviceKind kind;
  final String? metaId;
  final String name;
  final int spendClinicMinor;
  final int? roasX1000;

  /// The two counts of the sentence (for example "[a] of [b] leads did not book").
  final int a;
  final int b;

  /// Whether the app can act on it itself (pause, change the daily budget) from the campaign's panel.
  bool get actionable =>
      metaId != null &&
      (kind == AdAdviceKind.pauseNoLeads ||
          kind == AdAdviceKind.pauseLosing ||
          kind == AdAdviceKind.moreBudget);

  @override
  List<Object?> get props => <Object?>[kind, metaId, name, spendClinicMinor, roasX1000, a, b];
}

/// Where people were lost on the way from the ad to the cash drawer.
class AdLeak extends Equatable {
  const AdLeak({this.leads = 0, this.notBooked = 0, this.noShow = 0, this.cameNotPaid = 0});

  final int leads;

  /// Leads who never booked.
  final int notBooked;

  /// People who booked and did not come.
  final int noShow;

  /// People who came and have not paid yet.
  final int cameNotPaid;

  @override
  List<Object?> get props => <Object?>[leads, notBooked, noShow, cameNotPaid];
}

/// The plain reading of the report (specs/029 US3): the cost of a patient who actually came, where people were
/// lost, the best and the weakest ad, and at most four suggestions. Worked out from the same report the table
/// shows, on this PC, with no AI and no cost.
class AdInsights extends Equatable {
  const AdInsights({
    this.costPerCameMinor,
    this.leak = const AdLeak(),
    this.best,
    this.worst,
    this.advice = const <AdAdvice>[],
  });

  /// Spend ÷ people who came; null without spend, a rate or arrivals.
  final int? costPerCameMinor;
  final AdLeak leak;
  final AdReportRow? best;
  final AdReportRow? worst;
  final List<AdAdvice> advice;

  bool get isEmpty => costPerCameMinor == null && best == null && advice.isEmpty && leak.leads == 0;

  @override
  List<Object?> get props => <Object?>[costPerCameMinor, leak, best, worst, advice];
}

abstract final class AdInsightsRules {
  /// A campaign must hold at least this share (%) of the period's spend before the card suggests pausing it.
  static const int minSharePct = 15;

  /// At least this many leads or bookings before a rate is called a leak (small numbers are noise).
  static const int minBase = 5;

  static const int maxAdvice = 4;

  static AdLeak leakOf(AdFigures f) => AdLeak(
    leads: f.leads,
    notBooked: f.leads > f.booked ? f.leads - f.booked : 0,
    noShow: f.booked > f.came ? f.booked - f.came : 0,
    cameNotPaid: f.came > f.paying ? f.came - f.paying : 0,
  );

  /// Spend ÷ arrivals in the clinic's currency; null when there is no base (the cell is then a dash).
  static int? costPerCame(AdFigures f) =>
      f.spendClinicMinor != null && f.spendMinor > 0 && f.came > 0
      ? AdFiguresRules.roundDiv(f.spendClinicMinor!, f.came)
      : null;

  static Iterable<AdReportRow> _ads(List<AdReportRow> campaigns) sync* {
    for (final AdReportRow c in campaigns) {
      for (final AdReportRow s in c.children) {
        yield* s.children;
      }
    }
  }

  static AdInsights build(AdReport r) {
    final AdFigures total = r.account;
    final int spend = total.spendClinicMinor ?? 0;
    bool big(AdFigures f) => spend > 0 && (f.spendClinicMinor ?? 0) * 100 >= spend * minSharePct;

    // Best: the highest real ROAS among ads that brought money. Weakest: the lowest among ads holding a real share
    // of the spend (a tiny test ad is never "the worst").
    AdReportRow? best;
    AdReportRow? worst;
    for (final AdReportRow ad in _ads(r.campaigns)) {
      final int? roas = ad.figures.roasX1000;
      if (roas == null) {
        continue;
      }
      if (ad.figures.paying > 0 && (best == null || roas > best.figures.roasX1000!)) {
        best = ad;
      }
      if (big(ad.figures) && (worst == null || roas < worst.figures.roasX1000!)) {
        worst = ad;
      }
    }
    if (worst != null && (identical(worst, best) || worst.figures.roasX1000! >= 1000)) {
      worst = null;
    }

    final List<AdAdvice> advice = <AdAdvice>[];
    AdAdvice of(AdAdviceKind k, AdReportRow c, {int a = 0, int b = 0}) => AdAdvice(
      kind: k,
      metaId: c.metaId,
      name: c.name,
      spendClinicMinor: c.figures.spendClinicMinor ?? 0,
      roasX1000: c.figures.roasX1000,
      a: a,
      b: b,
    );
    AdReportRow? top;
    for (final AdReportRow c in r.campaigns) {
      final AdFigures f = c.figures;
      if (f.roasX1000 != null &&
          f.paying >= 3 &&
          (top == null || f.roasX1000! > top.figures.roasX1000!)) {
        top = c;
      }
    }
    for (final AdReportRow c in r.campaigns) {
      final AdFigures f = c.figures;
      if (c.removedAtMeta) {
        continue;
      }
      if (big(f) && f.leads == 0 && f.conversations == 0) {
        advice.add(of(AdAdviceKind.pauseNoLeads, c));
      } else if (big(f) && !r.stillCounting && f.roasX1000 != null && f.roasX1000! < 1000) {
        advice.add(of(AdAdviceKind.pauseLosing, c));
      }
    }
    for (final AdReportRow c in r.campaigns) {
      final AdFigures f = c.figures;
      if (f.leads >= minBase && f.booked * 100 < f.leads * 30) {
        advice.add(of(AdAdviceKind.leadsNotBooking, c, a: f.leads - f.booked, b: f.leads));
      }
    }
    for (final AdReportRow c in r.campaigns) {
      final AdFigures f = c.figures;
      if (f.booked >= minBase && f.came * 100 < f.booked * 60) {
        advice.add(of(AdAdviceKind.noShows, c, a: f.booked - f.came, b: f.booked));
      }
    }
    if (top != null &&
        top.figures.roasX1000! >= 3000 &&
        !top.removedAtMeta &&
        r.campaigns.length > 1) {
      advice.add(of(AdAdviceKind.moreBudget, top));
    }
    if (r.newPeople >= 10 && r.unknown * 100 >= r.newPeople * 40) {
      advice.add(AdAdvice(kind: AdAdviceKind.weakTracking, a: r.unknown, b: r.newPeople));
    }

    return AdInsights(
      costPerCameMinor: costPerCame(total),
      leak: leakOf(total),
      best: best,
      worst: worst,
      advice: advice.length > maxAdvice ? advice.sublist(0, maxAdvice) : advice,
    );
  }
}
