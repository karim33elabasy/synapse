import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/automation/data/flow_models.dart';
import 'package:synapse/features/automation/data/flows_sql.dart';
import 'package:synapse/features/automation/domain/entities/flow_coach_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';
import 'package:synapse/features/automation/domain/rules/cost_estimate.dart';

/// Reads what the coach needs besides the checks (specs/017 US6) from this PC: the clinic's country and Meta's prices
/// there (synced price table), the month's free conversation messages used, and the flow's numbers of the last
/// [FlowCoachData.days] days for the suggestions.
abstract final class FlowCoachReader {
  static Future<FlowCoachData> read(
    AppDatabase db,
    String flowId, {
    required DateTime now,
    required int freeServiceUsed,
  }) async {
    final DbRow? org = await db.getOptional(FlowsSql.organization);
    final Object? settings = FlowModels.json(org?['settings']);
    final String country =
        settings is Map &&
            settings['country'] is String &&
            (settings['country'] as String).isNotEmpty
        ? (settings['country'] as String).toUpperCase()
        : 'EG';
    final String day = now
        .toUtc()
        .subtract(const Duration(days: FlowCoachData.days))
        .toIso8601String()
        .substring(0, 10);
    return FlowCoachData(
      country: country,
      prices: <PriceRow>[
        for (final DbRow r in await db.getAll(FlowsSql.countryPrices, <Object?>[country]))
          if (r['category'] is String && _day(r['valid_from']) != null)
            PriceRow(
              country: country,
              category: r['category']! as String,
              usdMicro: FlowModels.intOf(r['usd_micro']),
              validFrom: _day(r['valid_from'])!,
            ),
      ],
      freeServiceUsed: freeServiceUsed,
      today: DateTime(now.year, now.month, now.day),
      steps: <StepNumbers>[
        for (final DbRow r in await db.getAll(FlowsSql.stepStats, <Object?>[flowId, day]))
          FlowModels.stepNumbers(r),
      ],
      sides: <SplitSide>[
        for (final DbRow s in await db.getAll(FlowsSql.sides, <Object?>[flowId, day]))
          FlowModels.side(s),
      ],
    );
  }

  /// A `valid_from` (`YYYY-MM-DD…`) as a calendar day: the price table's days have no time zone.
  static DateTime? _day(Object? v) {
    final DateTime? d = v is String && v.length >= 10
        ? DateTime.tryParse(v.substring(0, 10))
        : null;
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }
}
