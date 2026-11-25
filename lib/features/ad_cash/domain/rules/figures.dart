import 'package:synapse/features/ad_cash/domain/entities/ad_person_row.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';

/// One person of the period, grouped per person first (research R23): their bucket, first-touch moment and what
/// they did after it. Made by the data source; the rules below never read the database.
class AdPersonFact {
  const AdPersonFact({
    required this.contactId,
    required this.name,
    required this.bucket,
    required this.firstTouch,
    this.code,
    this.adId,
    this.returning = false,
    this.booked = false,
    this.came = false,
    this.paid90Minor = 0,
    this.paidTotalMinor = 0,
  });

  final String contactId;
  final String? code;
  final String name;

  /// `ad` (an ad of a connected account), `post`, `not_connected`, `direct` or `unknown`.
  final String bucket;
  final String? adId;

  /// The clinic day of the first touch (or of the record, for unknown people).
  final DateTime firstTouch;
  final bool returning;
  final bool booked;
  final bool came;
  final int paid90Minor;
  final int paidTotalMinor;
}

/// Spend of one ad in one month of the period, in its account's currency.
class AdSpendFact {
  const AdSpendFact({
    required this.adId,
    required this.month,
    required this.currency,
    required this.spendMinor,
    this.metaConversations,
  });

  final String adId;

  /// The first day of the month.
  final DateTime month;
  final String currency;
  final int spendMinor;

  /// Meta's conversations of these days; null when Meta gave none.
  final int? metaConversations;
}

/// A campaign, ad set or ad as Meta names it.
class AdObjectFact {
  const AdObjectFact({
    required this.level,
    required this.metaId,
    required this.name,
    this.parentMetaId,
    this.removed = false,
  });

  final AdLevel level;
  final String metaId;
  final String? parentMetaId;
  final String name;
  final bool removed;
}

/// A monthly rate entered by the Synapse team (research R21).
class AdRateFact {
  const AdRateFact({
    required this.month,
    required this.fromCurrency,
    required this.toCurrency,
    required this.ratePpm,
  });

  final DateTime month;
  final String fromCurrency;
  final String toCurrency;
  final int ratePpm;
}

/// Everything the report needs for one period, read from this PC's tables.
class AdReportInput {
  const AdReportInput({
    required this.filter,
    required this.today,
    required this.clinicCurrency,
    this.objects = const <AdObjectFact>[],
    this.spend = const <AdSpendFact>[],
    this.rates = const <AdRateFact>[],
    this.people = const <AdPersonFact>[],
    this.adConversations = const <String, int>{},
    this.bucketConversations = const <String, int>{},
    this.alsoTouched = const <String, int>{},
    this.accountCurrencies = const <String>[],
    this.latestSpendDay,
  });

  final AdReportFilter filter;

  /// The clinic's day today.
  final DateTime today;
  final String clinicCurrency;
  final List<AdObjectFact> objects;
  final List<AdSpendFact> spend;
  final List<AdRateFact> rates;

  /// Everyone of the period, returning people included; the rules drop them unless the filter asks.
  final List<AdPersonFact> people;

  /// Ad touches of the period per ad of a connected account.
  final Map<String, int> adConversations;

  /// Touches of the period per bucket (`post`, `not_connected`, `direct`).
  final Map<String, int> bucketConversations;
  final Map<String, int> alsoTouched;
  final List<String> accountCurrencies;

  /// The latest day of the period with a spend row.
  final DateTime? latestSpendDay;
}

/// The figures and rules of the report (research R21–R22), the same as the server's `ads_report` and
/// `_ads_figures`: integer minor units, division rounded half away from zero, a dash with its reason wherever a
/// division has no base or a month has no rate.
abstract final class AdFiguresRules {
  /// [n] ÷ [d] rounded half away from zero ([d] > 0), without floating point.
  static int roundDiv(int n, int d) {
    final BigInt bn = BigInt.from(n).abs();
    final BigInt bd = BigInt.from(d);
    final BigInt q = (bn * BigInt.two + bd) ~/ (bd * BigInt.two);
    return n < 0 ? -q.toInt() : q.toInt();
  }

  /// Minor units of the account's currency in the clinic's, at [ratePpm] (research R21).
  static int convert(int minor, int ratePpm) {
    final BigInt p = BigInt.from(minor) * BigInt.from(ratePpm);
    final BigInt m = BigInt.from(1000000);
    final BigInt q = (p.abs() * BigInt.two + m) ~/ (m * BigInt.two);
    return p.isNegative ? -q.toInt() : q.toInt();
  }

  /// Costs, ROAS and their dashes from the sums of a line.
  static AdFigures figures({
    required int spendMinor,
    required int? spendClinicMinor,
    required int conversations,
    required int? metaConversations,
    required int leads,
    required int booked,
    required int came,
    required int paying,
    required int paid90Minor,
    required int paidTotalMinor,
  }) {
    final AdDash? base = spendClinicMinor == null && spendMinor > 0
        ? AdDash.noRate
        : (spendMinor == 0 ? AdDash.noSpend : null);
    int? cost(int count) => base == null && count > 0 ? roundDiv(spendClinicMinor!, count) : null;
    final Map<String, AdDash> dashes = <String, AdDash>{
      if (base != null) ...<String, AdDash>{
        'cost_per_lead_minor': base,
        'cost_per_booking_minor': base,
        'cost_per_paying_minor': base,
        'roas_x1000': base,
      } else ...<String, AdDash>{
        if (leads == 0) 'cost_per_lead_minor': AdDash.noLeads,
        if (booked == 0) 'cost_per_booking_minor': AdDash.noBookings,
        if (paying == 0) 'cost_per_paying_minor': AdDash.noPaying,
      },
    };
    return AdFigures(
      spendMinor: spendMinor,
      spendClinicMinor: spendClinicMinor,
      conversations: conversations,
      metaConversations: metaConversations,
      leads: leads,
      booked: booked,
      came: came,
      paying: paying,
      paid90Minor: paid90Minor,
      paidTotalMinor: paidTotalMinor,
      costPerLeadMinor: cost(leads),
      costPerBookingMinor: cost(booked),
      costPerPayingMinor: cost(paying),
      roasX1000: base == null ? roundDiv(paid90Minor * 1000, spendClinicMinor!) : null,
      dashes: dashes,
    );
  }

  static AdStage stage(AdPersonFact p) => p.paid90Minor > 0
      ? AdStage.paid
      : (p.came ? AdStage.came : (p.booked ? AdStage.booked : AdStage.lead));

  /// The rate for [currency] in [month]: that month's or the latest earlier one.
  static AdRateUse rateFor(
    List<AdRateFact> rates,
    String currency,
    String clinicCurrency,
    DateTime month,
  ) {
    AdRateFact? best;
    for (final AdRateFact r in rates) {
      if (r.fromCurrency == currency && r.toCurrency == clinicCurrency && !r.month.isAfter(month)) {
        if (best == null || r.month.isAfter(best.month)) {
          best = r;
        }
      }
    }
    return AdRateUse(
      fromCurrency: currency,
      month: month,
      ratePpm: best?.ratePpm,
      rateMonth: best?.month,
    );
  }

  /// The whole report from this PC's facts.
  static AdReport build(AdReportInput input) {
    final bool still = input.today.isBefore(input.filter.to.add(const Duration(days: 90)));
    final List<AdPersonFact> people = <AdPersonFact>[
      for (final AdPersonFact p in input.people)
        if (input.filter.withReturning || !p.returning) p,
    ];
    final Map<String, AdObjectFact> byId = <String, AdObjectFact>{
      for (final AdObjectFact o in input.objects) '${o.level.name}:${o.metaId}': o,
    };

    // Spend per ad, converted month by month.
    final Map<String, _Spend> spend = <String, _Spend>{};
    final Map<String, AdRateUse> rateUses = <String, AdRateUse>{};
    for (final AdSpendFact s in input.spend) {
      final _Spend a = spend.putIfAbsent(s.adId, () => _Spend(s.currency));
      a.spend += s.spendMinor;
      if (s.metaConversations != null) {
        a.meta = (a.meta ?? 0) + s.metaConversations!;
      }
      if (s.currency == input.clinicCurrency) {
        a.clinic = a.clinic == null ? null : a.clinic! + s.spendMinor;
      } else {
        final AdRateUse use = rateFor(input.rates, s.currency, input.clinicCurrency, s.month);
        rateUses['${s.currency}:${s.month}'] = use;
        a.lastMonthRate = a.lastMonthRate || use.isLastMonth;
        a.clinic = use.ratePpm == null || a.clinic == null
            ? null
            : a.clinic! + convert(s.spendMinor, use.ratePpm!);
      }
    }

    // People per ad, first touch first.
    final Map<String, List<AdPersonFact>> perAd = <String, List<AdPersonFact>>{};
    for (final AdPersonFact p in people) {
      if (p.bucket == 'ad' && p.adId != null) {
        perAd.putIfAbsent(p.adId!, () => <AdPersonFact>[]).add(p);
      }
    }
    for (final List<AdPersonFact> l in perAd.values) {
      l.sort((AdPersonFact a, AdPersonFact b) {
        final int c = a.firstTouch.compareTo(b.firstTouch);
        return c != 0 ? c : (a.code ?? a.contactId).compareTo(b.code ?? b.contactId);
      });
    }

    final Set<String> adIds = <String>{
      ...spend.keys,
      ...input.adConversations.keys,
      ...input.alsoTouched.keys,
      ...perAd.keys,
    }.where((String id) => byId.containsKey('ad:$id')).toSet();

    final Map<String, List<_Line>> adsBySet = <String, List<_Line>>{};
    for (final String id in adIds) {
      final AdObjectFact o = byId['ad:$id']!;
      final List<AdPersonFact> ps = perAd[id] ?? const <AdPersonFact>[];
      final _Spend s = spend[id] ?? _Spend(null);
      final _Line line = _Line(
        id: id,
        name: o.name,
        spend: s.spend,
        clinic: spend[id] == null ? 0 : s.clinic,
        meta: s.meta,
        metaSum: s.meta ?? 0,
        conv: input.adConversations[id] ?? 0,
        leads: ps.length,
        booked: ps.where((AdPersonFact p) => p.booked).length,
        came: ps.where((AdPersonFact p) => p.came).length,
        paying: ps.where((AdPersonFact p) => p.paid90Minor > 0).length,
        paid90: ps.fold(0, (int t, AdPersonFact p) => t + p.paid90Minor),
        paidTotal: ps.fold(0, (int t, AdPersonFact p) => t + p.paidTotalMinor),
        lastMonthRate: s.lastMonthRate,
        currency: s.currency,
      );
      line.row = AdReportRow(
        level: AdLevel.ad,
        metaId: id,
        name: o.name,
        figures: line.figures(),
        removedAtMeta: o.removed,
        alsoTouched: input.alsoTouched[id] ?? 0,
        lastMonthRate: s.lastMonthRate,
        currency: s.currency,
        people: <AdPersonRow>[
          for (final AdPersonFact p in ps)
            AdPersonRow(
              contactId: p.contactId,
              code: p.code,
              name: p.name,
              firstTouch: p.firstTouch,
              stage: stage(p),
              paid90Minor: p.paid90Minor,
              paidTotalMinor: p.paidTotalMinor,
              returning: p.returning,
            ),
        ],
      );
      adsBySet.putIfAbsent(o.parentMetaId ?? '', () => <_Line>[]).add(line);
    }

    final Map<String, List<_Line>> setsByCampaign = <String, List<_Line>>{};
    adsBySet.forEach((String setId, List<_Line> ads) {
      final AdObjectFact? o = byId['adset:$setId'];
      final _Line set = _Line.sum(setId, o?.name ?? '', ads);
      set.row = AdReportRow(
        level: AdLevel.adset,
        metaId: setId,
        name: set.name,
        figures: set.figures(),
        lastMonthRate: set.lastMonthRate,
        currency: set.currency,
        children: _sorted(ads),
      );
      setsByCampaign.putIfAbsent(o?.parentMetaId ?? '', () => <_Line>[]).add(set);
    });

    final List<_Line> campaigns = <_Line>[];
    setsByCampaign.forEach((String cId, List<_Line> sets) {
      final _Line c = _Line.sum(cId, byId['campaign:$cId']?.name ?? '', sets);
      c.row = AdReportRow(
        level: AdLevel.campaign,
        metaId: cId,
        name: c.name,
        figures: c.figures(),
        lastMonthRate: c.lastMonthRate,
        currency: c.currency,
        children: _sorted(sets),
      );
      campaigns.add(c);
    });
    final _Line account = _Line.sum('', '', campaigns, emptyClinic: 0);

    AdFigures bucket(String key) {
      final List<AdPersonFact> ps = <AdPersonFact>[
        for (final AdPersonFact p in people)
          if (p.bucket == key) p,
      ];
      return AdFigures(
        conversations: input.bucketConversations[key] ?? 0,
        leads: ps.length,
        booked: ps.where((AdPersonFact p) => p.booked).length,
        came: ps.where((AdPersonFact p) => p.came).length,
        paying: ps.where((AdPersonFact p) => p.paid90Minor > 0).length,
        paid90Minor: ps.fold(0, (int t, AdPersonFact p) => t + p.paid90Minor),
        paidTotalMinor: ps.fold(0, (int t, AdPersonFact p) => t + p.paidTotalMinor),
      );
    }

    final Set<String> currencies = input.accountCurrencies.toSet();
    final DateTime? latest = input.latestSpendDay;
    return AdReport(
      campaigns: _sorted(campaigns),
      account: account.figures(),
      buckets: <AdBucket, AdFigures>{
        AdBucket.notConnected: bucket('not_connected'),
        AdBucket.post: bucket('post'),
        AdBucket.direct: bucket('direct'),
        AdBucket.unknown: bucket('unknown'),
      },
      knownAd: people
          .where((AdPersonFact p) => p.bucket != 'direct' && p.bucket != 'unknown')
          .length,
      direct: people.where((AdPersonFact p) => p.bucket == 'direct').length,
      unknown: people.where((AdPersonFact p) => p.bucket == 'unknown').length,
      returningPeople: people.where((AdPersonFact p) => p.returning).length,
      stillCounting: still,
      mayChange: latest != null && !latest.isBefore(input.today.subtract(const Duration(days: 6))),
      rates: rateUses.values.toList(),
      accountCurrency: currencies.length == 1 ? currencies.first : null,
      clinicCurrency: input.clinicCurrency,
    );
  }

  /// Highest spend first, then by name and id (as the server).
  static List<AdReportRow> _sorted(List<_Line> lines) {
    final List<_Line> l = List<_Line>.of(lines)
      ..sort((_Line a, _Line b) {
        final int s = b.spend.compareTo(a.spend);
        if (s != 0) {
          return s;
        }
        final int n = a.name.compareTo(b.name);
        return n != 0 ? n : a.id.compareTo(b.id);
      });
    return <AdReportRow>[for (final _Line x in l) x.row!];
  }
}

class _Spend {
  _Spend(this.currency);

  final String? currency;
  int spend = 0;
  int? clinic = 0;
  int? meta;
  bool lastMonthRate = false;
}

class _Line {
  _Line({
    required this.id,
    required this.name,
    required this.spend,
    required this.clinic,
    required this.meta,
    required this.metaSum,
    required this.conv,
    required this.leads,
    required this.booked,
    required this.came,
    required this.paying,
    required this.paid90,
    required this.paidTotal,
    required this.lastMonthRate,
    required this.currency,
  });

  /// A parent: the sum of its children (Meta's missing counts as 0; a missing rate anywhere is a missing rate).
  factory _Line.sum(String id, String name, List<_Line> kids, {int? emptyClinic}) {
    int add(int Function(_Line l) f) => kids.fold(0, (int t, _Line l) => t + f(l));
    final bool noRate = kids.any((_Line l) => l.clinic == null);
    final Set<String?> ccy = kids.map((_Line l) => l.currency).toSet();
    final int metaSum = add((_Line l) => l.metaSum);
    return _Line(
      id: id,
      name: name,
      spend: add((_Line l) => l.spend),
      clinic: noRate ? null : (kids.isEmpty ? emptyClinic ?? 0 : add((_Line l) => l.clinic!)),
      meta: metaSum,
      metaSum: metaSum,
      conv: add((_Line l) => l.conv),
      leads: add((_Line l) => l.leads),
      booked: add((_Line l) => l.booked),
      came: add((_Line l) => l.came),
      paying: add((_Line l) => l.paying),
      paid90: add((_Line l) => l.paid90),
      paidTotal: add((_Line l) => l.paidTotal),
      lastMonthRate: kids.any((_Line l) => l.lastMonthRate),
      currency: ccy.length == 1 ? ccy.first : null,
    );
  }

  final String id;
  final String name;
  final int spend;
  final int? clinic;
  final int? meta;
  final int metaSum;
  final int conv;
  final int leads;
  final int booked;
  final int came;
  final int paying;
  final int paid90;
  final int paidTotal;
  final bool lastMonthRate;
  final String? currency;
  AdReportRow? row;

  AdFigures figures() => AdFiguresRules.figures(
    spendMinor: spend,
    spendClinicMinor: clinic,
    conversations: conv,
    metaConversations: meta,
    leads: leads,
    booked: booked,
    came: came,
    paying: paying,
    paid90Minor: paid90,
    paidTotalMinor: paidTotal,
  );
}
