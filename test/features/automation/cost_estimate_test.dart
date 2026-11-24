import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/automation/domain/rules/cost_estimate.dart';

// The seeded prices of migration 20261220100000 (research R15, unverified third-party figures).
final List<PriceRow> _prices = <PriceRow>[
  PriceRow(country: 'EG', category: 'marketing', usdMicro: 64400, validFrom: DateTime(2026, 10, 1)),
  PriceRow(country: 'EG', category: 'utility', usdMicro: 3600, validFrom: DateTime(2026, 10, 1)),
  PriceRow(country: 'SA', category: 'marketing', usdMicro: 45500, validFrom: DateTime(2026, 10, 1)),
  PriceRow(country: 'SA', category: 'utility', usdMicro: 11500, validFrom: DateTime(2026, 10, 1)),
  // A new rate from next year is not used before then.
  PriceRow(country: 'EG', category: 'utility', usdMicro: 5000, validFrom: DateTime(2027, 1, 1)),
];
final DateTime _today = DateTime(2026, 11, 24);

void main() {
  test('the country comes from the number, else the clinic', () {
    expect(CostEstimate.countryOf('+966501234567', 'EG'), 'SA');
    expect(CostEstimate.countryOf('+201001234567', 'SA'), 'EG');
    expect(CostEstimate.countryOf(null, 'EG'), 'EG');
  });

  test('the latest price valid today', () {
    expect(CostEstimate.priceOf(_prices, 'EG', 'utility', _today), 3600);
    expect(CostEstimate.priceOf(_prices, 'EG', 'utility', DateTime(2027, 2, 1)), 5000);
    expect(CostEstimate.priceOf(_prices, 'KW', 'utility', _today), 0);
  });

  test('free inside the free window; conversation messages free until the month\'s 1,000', () {
    int cost(String category, {bool free = false, int used = 0}) => CostEstimate.sendCost(
      prices: _prices,
      country: 'EG',
      category: category,
      today: _today,
      insideFreeWindow: free,
      freeServiceUsed: used,
    );
    expect(cost('marketing', free: true), 0);
    expect(cost('marketing'), 64400);
    expect(cost('service', used: 999), 0);
    expect(cost('service', used: 1000), 3600);
  });

  test('per person and per month; replacing a marketing template by a utility one lowers it', () {
    FlowCost flow(String category) => CostEstimate.forFlow(
      steps: <CostStep>[
        const CostStep(stepId: 'm1', category: 'utility', insideFreeWindow: true),
        CostStep(stepId: 'm2', category: category),
      ],
      prices: _prices,
      country: 'SA',
      today: _today,
      peoplePerMonth: 20,
    );
    expect(flow('marketing').perPersonUsdMicro, 45500);
    expect(flow('marketing').perMonthUsdMicro, 910000);
    expect(flow('marketing').steps.first.free, isTrue);
    expect(flow('utility').perPersonUsdMicro, 11500);
  });

  test('a step sent by hand costs nothing; the prices\' date is the latest valid today', () {
    final FlowCost f = CostEstimate.forFlow(
      steps: const <CostStep>[
        CostStep(stepId: 'm1', category: 'marketing', byHand: true),
        CostStep(stepId: 'm2', category: 'utility'),
      ],
      prices: _prices,
      country: 'EG',
      today: _today,
      peoplePerMonth: 0,
    );
    expect(f.steps.first.free, isTrue);
    expect(f.perPersonUsdMicro, 3600);
    expect(CostEstimate.updatedOn(_prices, 'EG', _today), DateTime(2026, 10, 1));
    expect(CostEstimate.updatedOn(_prices, 'EG', DateTime(2027, 1, 2)), DateTime(2027, 1, 1));
    expect(CostEstimate.updatedOn(_prices, 'KW', _today), isNull);
  });
}
