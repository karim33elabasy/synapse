import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/growth/domain/entities/roas_card.dart';

/// Turns 018's report into the plain ROAS card (specs/023 US4). The figures are the report's own (spend in the
/// clinic's currency, money paid within 90 days by new people from ads, ROAS × 1000), so the card and From ad to cash
/// never disagree.
abstract final class RoasRules {
  static RoasCard card({required AdConnection connection, AdReport? report}) {
    if (!connection.isConnected || report == null) {
      return const RoasCard.notConnected();
    }
    final AdFigures a = report.account;
    final List<RoasCampaign> all =
        <RoasCampaign>[
          for (final AdReportRow c in report.campaigns)
            if (c.figures.spendMinor > 0 || c.figures.paid90Minor > 0)
              RoasCampaign(
                name: c.name,
                spendMinor: c.figures.spendClinicMinor,
                revenueMinor: c.figures.paid90Minor,
                roasX1000: c.figures.roasX1000,
              ),
        ]..sort((RoasCampaign x, RoasCampaign y) {
          // Best return first; a dash last; then the bigger spend, then the name.
          final int byRoas = (y.roasX1000 ?? -1).compareTo(x.roasX1000 ?? -1);
          if (byRoas != 0) {
            return byRoas;
          }
          final int bySpend = (y.spendMinor ?? 0).compareTo(x.spendMinor ?? 0);
          return bySpend != 0 ? bySpend : x.name.compareTo(y.name);
        });
    final RoasState state = a.spendMinor <= 0
        ? RoasState.noSpend
        : a.spendClinicMinor == null
        ? RoasState.noRate
        : RoasState.ready;
    return RoasCard(
      state: state,
      spendMinor: a.spendClinicMinor,
      revenueMinor: a.paid90Minor,
      roasX1000: state == RoasState.ready ? a.roasX1000 : null,
      campaigns: all.take(RoasCard.listSize).toList(),
      moreCampaigns: all.length > RoasCard.listSize ? all.length - RoasCard.listSize : 0,
      stillCounting: report.stillCounting,
    );
  }

  /// ROAS × 1000 as the money one unit brought back, in hundredths, rounded half away from zero (3,405 → 341).
  static int backPerUnitHundredths(int roasX1000) {
    final int sign = roasX1000 < 0 ? -1 : 1;
    return sign * ((roasX1000.abs() + 5) ~/ 10);
  }
}
