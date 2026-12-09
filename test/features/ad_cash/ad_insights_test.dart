import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/rules/ad_insights.dart';

/// specs/029 US3: where people are lost and what a patient who came costs, from the report's own figures.
void main() {
  const AdFigures f = AdFigures(
    spendMinor: 100000,
    spendClinicMinor: 100000,
    leads: 20,
    booked: 12,
    came: 8,
    paying: 5,
  );

  test('leakage counts who was lost at each step, never below zero', () {
    final AdLeak l = AdInsightsRules.leakOf(f);
    expect(l.leads, 20);
    expect(l.notBooked, 8);
    expect(l.noShow, 4);
    expect(l.cameNotPaid, 3);
    final AdLeak odd = AdInsightsRules.leakOf(
      const AdFigures(leads: 2, booked: 5, came: 6, paying: 7),
    );
    expect(odd.notBooked, 0);
    expect(odd.noShow, 0);
    expect(odd.cameNotPaid, 0);
  });

  test('cost per patient who came is spend divided by arrivals, a dash without a base', () {
    expect(AdInsightsRules.costPerCame(f), 12500);
    expect(
      AdInsightsRules.costPerCame(const AdFigures(spendMinor: 100, spendClinicMinor: 100)),
      isNull,
    );
    expect(AdInsightsRules.costPerCame(const AdFigures(came: 3)), isNull);
  });
}
