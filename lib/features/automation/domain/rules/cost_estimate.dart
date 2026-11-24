import 'package:equatable/equatable.dart';

/// One row of Meta's price table (research R15): the price of one message of a category to a country, valid from a
/// day. The row with the latest [validFrom] on or before today wins.
class PriceRow extends Equatable {
  const PriceRow({
    required this.country,
    required this.category,
    required this.usdMicro,
    required this.validFrom,
  });

  final String country;

  /// `marketing`, `utility`, `authentication` or `service`.
  final String category;

  /// Millionths of a US dollar.
  final int usdMicro;
  final DateTime validFrom;

  @override
  List<Object?> get props => <Object?>[country, category, usdMicro, validFrom];
}

/// What one message step costs: its category and price, or free.
class StepCost extends Equatable {
  const StepCost({required this.stepId, required this.category, required this.usdMicro});

  final String stepId;

  /// The message's category (`service` for a conversation message).
  final String category;

  /// 0 when free (inside the free window, or within the month's free conversation messages).
  final int usdMicro;

  bool get free => usdMicro == 0;

  @override
  List<Object?> get props => <Object?>[stepId, category, usdMicro];
}

/// A flow's estimate: per step, per person (every message step once) and per month.
class FlowCost extends Equatable {
  const FlowCost({
    required this.steps,
    required this.perPersonUsdMicro,
    required this.perMonthUsdMicro,
  });

  final List<StepCost> steps;
  final int perPersonUsdMicro;
  final int perMonthUsdMicro;

  @override
  List<Object?> get props => <Object?>[steps, perPersonUsdMicro, perMonthUsdMicro];
}

/// One message step as the estimate needs it.
class CostStep extends Equatable {
  const CostStep({
    required this.stepId,
    required this.category,
    this.insideFreeWindow = false,
    this.byHand = false,
  });

  final String stepId;

  /// The category of its template, or `service` for a conversation message.
  final String category;

  /// Sent while the free entry window is open (all categories are free then).
  final bool insideFreeWindow;

  /// Sent by hand from the clinic's phone or turned into a call task: nothing goes through Meta's paid API.
  final bool byHand;

  @override
  List<Object?> get props => <Object?>[stepId, category, insideFreeWindow, byHand];
}

/// The coach's cost estimate (FR-041), the same prices and rules as the server's `_engine_cost`. Pure.
abstract final class CostEstimate {
  /// Free conversation messages per number and month (research R15).
  static const int freeServicePerMonth = 1000;

  /// The country of an E.164 number (its prefix), else the clinic's country.
  static String countryOf(String? e164, String clinicCountry) {
    const Map<String, String> prefixes = <String, String>{
      '+20': 'EG',
      '+966': 'SA',
      '+971': 'AE',
      '+965': 'KW',
      '+974': 'QA',
      '+973': 'BH',
      '+968': 'OM',
    };
    for (final MapEntry<String, String> p in prefixes.entries) {
      if (e164 != null && e164.startsWith(p.key)) {
        return p.value;
      }
    }
    return clinicCountry;
  }

  /// The price valid on [today] for a country and category, or 0 when the table has none.
  static int priceOf(List<PriceRow> prices, String country, String category, DateTime today) {
    PriceRow? best;
    final DateTime day = DateTime(today.year, today.month, today.day);
    for (final PriceRow r in prices) {
      if (r.country == country && r.category == category && !r.validFrom.isAfter(day)) {
        if (best == null || r.validFrom.isAfter(best.validFrom)) {
          best = r;
        }
      }
    }
    return best?.usdMicro ?? 0;
  }

  /// The day the Synapse team last updated [country]'s prices that are valid on [today] (null when it has none).
  static DateTime? updatedOn(List<PriceRow> prices, String country, DateTime today) {
    final DateTime day = DateTime(today.year, today.month, today.day);
    DateTime? last;
    for (final PriceRow r in prices) {
      if (r.country == country &&
          !r.validFrom.isAfter(day) &&
          (last == null || r.validFrom.isAfter(last))) {
        last = r.validFrom;
      }
    }
    return last;
  }

  /// One send: free inside the free window; a conversation message is free while the month's free service messages
  /// last, then costs the utility rate; a template costs its category's rate.
  static int sendCost({
    required List<PriceRow> prices,
    required String country,
    required String category,
    required DateTime today,
    bool insideFreeWindow = false,
    int freeServiceUsed = 0,
  }) {
    if (insideFreeWindow) {
      return 0;
    }
    if (category == 'service') {
      return freeServiceUsed < freeServicePerMonth ? 0 : priceOf(prices, country, 'utility', today);
    }
    return priceOf(prices, country, category, today);
  }

  /// A flow's estimate for [country]: each message step once per person, times the people expected in a month
  /// (from the last 30 days of its trigger).
  static FlowCost forFlow({
    required List<CostStep> steps,
    required List<PriceRow> prices,
    required String country,
    required DateTime today,
    required int peoplePerMonth,
    int freeServiceUsed = 0,
  }) {
    final List<StepCost> costs = <StepCost>[
      for (final CostStep s in steps)
        StepCost(
          stepId: s.stepId,
          category: s.category,
          usdMicro: s.byHand
              ? 0
              : sendCost(
                  prices: prices,
                  country: country,
                  category: s.category,
                  today: today,
                  insideFreeWindow: s.insideFreeWindow,
                  freeServiceUsed: freeServiceUsed,
                ),
        ),
    ];
    final int perPerson = costs.fold<int>(0, (int sum, StepCost c) => sum + c.usdMicro);
    return FlowCost(
      steps: costs,
      perPersonUsdMicro: perPerson,
      perMonthUsdMicro: perPerson * (peoplePerMonth < 0 ? 0 : peoplePerMonth),
    );
  }
}
