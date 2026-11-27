import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/catalog_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/catalog/domain/entities/visit_charge_rule.dart';

/// `visit_charge_rules` on this PC (phase 2). One row per (specialty or doctor, service): its id is the same
/// on every PC, so two PCs ticking the same box write one row.
class LocalChargeRulesDatasource {
  const LocalChargeRulesDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  static const String rulesSql =
      'SELECT id, department_id, doctor_id, item_id, applies_on, is_active '
      'FROM ${Tables.visitChargeRules} WHERE deleted_at IS NULL ORDER BY sort, created_at';

  static VisitChargeRule? fromRow(DbRow r) {
    final AutoCharge? on = AutoCharge.fromWire(r[VisitChargeRulesCols.appliesOn]);
    final String? item = r[VisitChargeRulesCols.itemId] as String?;
    if (on == null || item == null) {
      return null;
    }
    return VisitChargeRule(
      id: r['id']! as String,
      departmentId: r[VisitChargeRulesCols.departmentId] as String?,
      doctorId: r[VisitChargeRulesCols.doctorId] as String?,
      itemId: item,
      appliesOn: on,
      isActive: ((r[VisitChargeRulesCols.isActive] as int?) ?? 1) == 1,
    );
  }

  Stream<List<VisitChargeRule>> watchRules() => db
      .watch(rulesSql)
      .map((List<DbRow> rows) => <VisitChargeRule>[for (final DbRow r in rows) ?fromRow(r)]);

  static String idOf(String orgId, String scopeId, String itemId) =>
      DeterministicId.of(orgId, 'charge|$scopeId|$itemId');

  Future<void> setRule({
    String? departmentId,
    String? doctorId,
    required String itemId,
    AutoCharge? appliesOn,
    bool off = false,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final String id = idOf(identity.orgId, departmentId ?? doctorId!, itemId);
      final DbRow? had = await tx.getOptional(
        'SELECT ${VisitChargeRulesCols.appliesOn} FROM ${Tables.visitChargeRules} WHERE id = ?',
        <Object?>[id],
      );
      final bool remove = appliesOn == null && !off;
      if (remove) {
        if (had != null) {
          await tx.update(Tables.visitChargeRules, id, <String, Object?>{
            CommonCols.deletedAt: clock.now().toUtc().toIso8601String(),
          });
        }
        return;
      }
      final Map<String, Object?> values = <String, Object?>{
        VisitChargeRulesCols.departmentId: departmentId,
        VisitChargeRulesCols.doctorId: doctorId,
        VisitChargeRulesCols.itemId: itemId,
        // An "off" doctor row keeps a valid value; is_active says it is off.
        VisitChargeRulesCols.appliesOn: (appliesOn ?? AutoCharge.everyVisit).wire,
        VisitChargeRulesCols.isActive: off ? 0 : 1,
        CommonCols.deletedAt: null,
      };
      if (had == null) {
        await tx.insert(Tables.visitChargeRules, <String, Object?>{
          'id': id,
          ...values,
          VisitChargeRulesCols.sort: 0,
        });
      } else {
        await tx.update(Tables.visitChargeRules, id, values);
      }
    });
  }
}
