import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/rules/figures.dart';
import 'package:synapse/features/growth/domain/entities/earned_row.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';

/// The payer's first touch, as the attribution needs it (specs/019 R2).
class EarnedTouchFact {
  const EarnedTouchFact({
    required this.touchedAt,
    required this.label,
    this.adId,
    this.sourceType,
    this.knownBefore = false,
  });

  final String? adId;

  /// `ad`, `post` or null (null with an ad id is an ad).
  final String? sourceType;
  final DateTime touchedAt;

  /// The ad's name (its ad object, else the touch's headline, else the ad id).
  final String label;

  /// The payer had a visit, a queue ticket or a payment / deposit before the touch ("returning via ad").
  final bool knownBefore;

  bool get isAd => adId != null && (sourceType == null || sourceType == 'ad');
}

/// One of the payer's runs (specs/019 R1.2).
class EarnedRunFact {
  const EarnedRunFact({
    required this.runId,
    required this.flowId,
    required this.nameEn,
    required this.nameAr,
    required this.reportGroup,
    required this.enteredAt,
    this.reached = false,
    this.isTest = false,
    this.broughtBack = false,
  });

  final String runId;
  final String flowId;
  final String nameEn;
  final String nameAr;

  /// The flow's group when the person entered.
  final String reportGroup;
  final DateTime enteredAt;
  final bool reached;
  final bool isTest;

  /// A visit or an arrived queue ticket came before the entry.
  final bool broughtBack;

  EarnedSource get source => EarnedSource(kind: 'run', ref: flowId, nameEn: nameEn, nameAr: nameAr);
}

/// A payment or deposit a money row is attributed through: itself, or the payment a refund reverses (R4).
class EarnedBaseFact {
  const EarnedBaseFact({
    required this.paymentId,
    required this.contactId,
    required this.paidAt,
    required this.anchor,
    this.testPerson = false,
    this.touch,
    this.runs = const <EarnedRunFact>[],
  });

  final String paymentId;
  final String contactId;
  final DateTime paidAt;

  /// When the booking it pays for was made (R3).
  final DateTime anchor;

  /// The payer's phone is one of the clinic's test numbers (R10).
  final bool testPerson;
  final EarnedTouchFact? touch;
  final List<EarnedRunFact> runs;
}

/// One money row of the period, with the base it is attributed through (null for a refund that reverses nothing).
class EarnedMoneyFact {
  const EarnedMoneyFact({
    required this.paymentId,
    required this.contactId,
    required this.paidAt,
    required this.kind,
    required this.amountMinor,
    this.branchId,
    this.baseId,
  });

  final String paymentId;
  final String contactId;
  final DateTime paidAt;
  final String kind;
  final int amountMinor;
  final String? branchId;
  final String? baseId;
}

/// The cost of flow messages in one month of the period (R9).
class MessageCostFact {
  const MessageCostFact({required this.month, required this.usdMicro});

  /// The first day of the month.
  final DateTime month;
  final int usdMicro;
}

/// "Synapse earned you" worked out on this PC (specs/019 R1–R10), line by line the server's
/// `growth_attributed_payments` and `_growth_earned`: ads first within the ad window of the first touch; else the
/// eligible run with the latest entry; refunds take their payment's attribution; people are payers with a positive
/// net; money in integer minor units.
abstract final class GrowthAttribution {
  /// Report groups that count; reminders and care never do (FR-011).
  static const Set<String> countedGroups = <String>{'new_leads', 'bring_back', 'next_treatment'};

  /// The part, source and "also" of a payment or deposit.
  static (EarnedPart?, EarnedSource?, List<EarnedSource>) attribute(
    EarnedBaseFact b, {
    required int adWindowDays,
    required int flowWindowDays,
  }) {
    if (b.testPerson) {
      return (null, null, const <EarnedSource>[]);
    }
    final EarnedTouchFact? t = b.touch;
    final bool ad =
        t != null &&
        t.isAd &&
        !t.knownBefore &&
        !b.paidAt.isBefore(t.touchedAt) &&
        b.paidAt.isBefore(t.touchedAt.add(Duration(days: adWindowDays)));
    final List<EarnedRunFact> runs =
        <EarnedRunFact>[
          for (final EarnedRunFact r in b.runs)
            if (countedGroups.contains(r.reportGroup) &&
                !r.isTest &&
                r.reached &&
                !r.enteredAt.isAfter(b.anchor) &&
                b.paidAt.isBefore(r.enteredAt.add(Duration(days: flowWindowDays))))
              r,
        ]..sort((EarnedRunFact x, EarnedRunFact y) {
          final int c = y.enteredAt.compareTo(x.enteredAt);
          return c != 0 ? c : x.runId.compareTo(y.runId);
        });
    if (ad) {
      return (
        EarnedPart.ads,
        EarnedSource(kind: 'ad', ref: t.adId!, nameEn: t.label, nameAr: t.label),
        <EarnedSource>[for (final EarnedRunFact r in runs) r.source],
      );
    }
    if (runs.isEmpty) {
      return (null, null, const <EarnedSource>[]);
    }
    final EarnedRunFact w = runs.first;
    return (
      w.broughtBack ? EarnedPart.broughtBack : EarnedPart.flowsNew,
      w.source,
      <EarnedSource>[for (final EarnedRunFact r in runs.skip(1)) r.source],
    );
  }

  /// Every money row of the period with its part (refunds through the payment they reverse).
  static List<EarnedRow> rows(
    List<EarnedMoneyFact> money,
    Map<String, EarnedBaseFact> bases, {
    required int adWindowDays,
    required int flowWindowDays,
  }) {
    final Map<String, (EarnedPart?, EarnedSource?, List<EarnedSource>)> done =
        <String, (EarnedPart?, EarnedSource?, List<EarnedSource>)>{};
    return <EarnedRow>[
      for (final EarnedMoneyFact m in money)
        () {
          final EarnedBaseFact? b = m.baseId == null ? null : bases[m.baseId];
          final (EarnedPart?, EarnedSource?, List<EarnedSource>) a = b == null
              ? (null, null, const <EarnedSource>[])
              : done.putIfAbsent(
                  b.paymentId,
                  () => attribute(b, adWindowDays: adWindowDays, flowWindowDays: flowWindowDays),
                );
          return EarnedRow(
            paymentId: m.paymentId,
            contactId: m.contactId,
            paidAt: m.paidAt,
            kind: m.kind,
            amountMinor: m.amountMinor,
            branchId: m.branchId,
            part: a.$1,
            source: a.$2,
            also: a.$1 == null ? const <EarnedSource>[] : a.$3,
          );
        }(),
    ];
  }

  /// Message cost in the clinic's currency: per month with that month's USD rate or the latest earlier one,
  /// minor = usd_micro × rate_ppm ÷ 10^10, half away from zero (R9). Null when a month with a cost has no rate.
  static (int?, MessageRate) messageCost(
    List<MessageCostFact> months,
    List<AdRateFact> rates,
    String clinicCurrency,
  ) {
    int total = 0;
    bool missing = false;
    bool earlier = false;
    bool any = false;
    for (final MessageCostFact m in months) {
      if (m.usdMicro == 0) {
        continue;
      }
      any = true;
      if (clinicCurrency == 'USD') {
        total += AdFiguresRules.roundDiv(m.usdMicro, 10000);
        continue;
      }
      final AdRateUse use = AdFiguresRules.rateFor(rates, 'USD', clinicCurrency, m.month);
      if (use.ratePpm == null) {
        missing = true;
        continue;
      }
      earlier = earlier || use.isLastMonth;
      total += usdMicroToMinor(m.usdMicro, use.ratePpm!);
    }
    if (!any) {
      return (0, MessageRate.none);
    }
    if (missing) {
      return (null, MessageRate.missing);
    }
    return (total, earlier ? MessageRate.lastMonth : MessageRate.ofTheMonth);
  }

  /// µUSD at [ratePpm] in the clinic's minor units, half away from zero, without overflow.
  static int usdMicroToMinor(int usdMicro, int ratePpm) {
    final BigInt p = BigInt.from(usdMicro) * BigInt.from(ratePpm);
    final BigInt d = BigInt.from(10).pow(10);
    final BigInt q = (p.abs() * BigInt.two + d) ~/ (d * BigInt.two);
    return p.isNegative ? -q.toInt() : q.toInt();
  }

  /// The figures of a period from its rows (R8): each part's net, the payers with a positive net, still counting
  /// while the period began under the part's window before [today].
  static EarnedSummary summarise(
    List<EarnedRow> rows, {
    required DateTime from,
    required DateTime today,
    required int adWindowDays,
    required int flowWindowDays,
    String? branchId,
    int? spendAdsMinor,
    bool adsConnected = true,
    (int?, MessageRate) messageCost = (0, MessageRate.none),
    int messageUsdMicro = 0,
  }) {
    final Map<EarnedPart, Map<String, int>> nets = <EarnedPart, Map<String, int>>{
      for (final EarnedPart p in EarnedPart.values) p: <String, int>{},
    };
    for (final EarnedRow r in rows) {
      if (r.part != null && (branchId == null || r.branchId == branchId)) {
        nets[r.part]![r.contactId] = (nets[r.part]![r.contactId] ?? 0) + r.amountMinor;
      }
    }
    return fromNets(
      nets,
      from: from,
      today: today,
      adWindowDays: adWindowDays,
      flowWindowDays: flowWindowDays,
      spendAdsMinor: spendAdsMinor,
      adsConnected: adsConnected,
      messageCost: messageCost,
      messageUsdMicro: messageUsdMicro,
    );
  }

  /// A summary from each part's per-person nets.
  static EarnedSummary fromNets(
    Map<EarnedPart, Map<String, int>> nets, {
    required DateTime from,
    required DateTime today,
    required int adWindowDays,
    required int flowWindowDays,
    int? spendAdsMinor,
    bool adsConnected = true,
    (int?, MessageRate) messageCost = (0, MessageRate.none),
    int messageUsdMicro = 0,
    Map<EarnedPart, int>? amounts,
  }) {
    final DateTime start = DateTime(from.year, from.month, from.day);
    final DateTime day = DateTime(today.year, today.month, today.day);
    bool still(int days) => day.isBefore(DateTime(start.year, start.month, start.day + days));
    final Set<String> everyone = <String>{};
    final Map<EarnedPart, EarnedFigure> parts = <EarnedPart, EarnedFigure>{};
    for (final EarnedPart p in EarnedPart.values) {
      final Map<String, int> n = nets[p] ?? const <String, int>{};
      final Iterable<String> paying = n.entries
          .where((MapEntry<String, int> e) => e.value > 0)
          .map((e) => e.key);
      everyone.addAll(paying);
      parts[p] = EarnedFigure(
        amountMinor: amounts?[p] ?? n.values.fold(0, (int a, int b) => a + b),
        people: paying.length,
        stillCounting: still(p == EarnedPart.ads ? adWindowDays : flowWindowDays),
      );
    }
    return EarnedSummary(
      parts: parts,
      totalPeople: everyone.length,
      nets: nets,
      spendAdsMinor: spendAdsMinor,
      adsConnected: adsConnected,
      messageCostMinor: messageCost.$1,
      messageRate: messageCost.$2,
      messageUsdMicro: messageUsdMicro,
    );
  }

  /// Several periods joined into one (the server's months and this PC's days of "since the start"): nets summed per
  /// person, so the people are counted over the whole range; a cost unknown in any piece is unknown.
  static EarnedSummary join(
    List<EarnedSummary> pieces, {
    required DateTime from,
    required DateTime today,
    required int adWindowDays,
    required int flowWindowDays,
  }) {
    final Map<EarnedPart, Map<String, int>> nets = <EarnedPart, Map<String, int>>{
      for (final EarnedPart p in EarnedPart.values) p: <String, int>{},
    };
    final Map<EarnedPart, int> amounts = <EarnedPart, int>{
      for (final EarnedPart p in EarnedPart.values) p: 0,
    };
    int? spend = 0;
    int? cost = 0;
    int usd = 0;
    MessageRate rate = MessageRate.none;
    bool connected = false;
    for (final EarnedSummary s in pieces) {
      for (final EarnedPart p in EarnedPart.values) {
        amounts[p] = amounts[p]! + s.part(p).amountMinor;
        (s.nets[p] ?? const <String, int>{}).forEach((String id, int v) {
          nets[p]![id] = (nets[p]![id] ?? 0) + v;
        });
      }
      spend = spend == null || s.spendAdsMinor == null ? null : spend + s.spendAdsMinor!;
      cost = cost == null || s.messageCostMinor == null ? null : cost + s.messageCostMinor!;
      usd += s.messageUsdMicro;
      if (s.messageRate.index > rate.index) {
        rate = s.messageRate;
      }
      connected = connected || s.adsConnected;
    }
    return fromNets(
      nets,
      amounts: amounts,
      from: from,
      today: today,
      adWindowDays: adWindowDays,
      flowWindowDays: flowWindowDays,
      spendAdsMinor: spend,
      adsConnected: connected,
      messageCost: (cost, rate),
      messageUsdMicro: usd,
    );
  }
}
