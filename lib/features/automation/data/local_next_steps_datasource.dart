import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/automation/data/flow_models.dart';
import 'package:synapse/features/automation/data/next_steps_sql.dart';
import 'package:synapse/features/automation/domain/entities/next_step.dart';

/// The report "Services and diagnoses with no next step" and the backfill dialog's count, on this PC (offline).
class LocalNextStepsDatasource {
  const LocalNextStepsDatasource({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  /// The first day of the last [days] days (UTC), as `YYYY-MM-DD`.
  String _since(int days) =>
      clock.now().toUtc().subtract(Duration(days: days)).toIso8601String().substring(0, 10);

  /// Bookings and visits arrive all day and the report is heavy: changes within this time are worked out once.
  static const Duration refreshEvery = Duration(seconds: 2);

  Stream<List<NextStepRow>> watch(int days) => db
      .watch(NextStepsSql.report, parameters: <Object?>[_since(days)], throttle: refreshEvery)
      .map((List<DbRow> rows) => <NextStepRow>[for (final DbRow r in rows) row(r)]);

  /// Patients who had the item in the last [BackfillCountParams.days] days, like the server's `backfill_count`.
  Future<int> backfillCount(BackfillCountParams p) async {
    final DbRow? r = await db.getOptional(NextStepsSql.backfillCount, <Object?>[
      p.itemId,
      p.eventKey == 'diagnosis_recorded' ? 'diagnosis' : 'service',
      clock.now().toUtc().subtract(Duration(days: p.days)).toIso8601String(),
    ]);
    return FlowModels.intOf(r?['n']);
  }

  static Map<String, String> _names(Object? name, Object? i18n) {
    final Object? m = FlowModels.json(i18n);
    return <String, String>{
      if (m is Map)
        for (final MapEntry<dynamic, dynamic> e in m.entries)
          if (e.value is String && (e.value as String).trim().isNotEmpty)
            '${e.key}': e.value as String,
      if (FlowModels.text(name) != null) '': name! as String,
    };
  }

  static NextStepRow row(DbRow r) => NextStepRow(
    itemId: r['item_id']! as String,
    isDiagnosis: r['kind'] == 'diagnosis',
    recorded: FlowModels.intOf(r['recorded']),
    patients: FlowModels.intOf(r['patients']),
    noNextStep: FlowModels.intOf(r['no_next']),
    hasRule: FlowModels.intOf(r['has_rule']) == 1,
    names: _names(r['name'], r['name_i18n']),
    departmentNames: _names(r['dept'], r['dept_i18n']),
  );
}
