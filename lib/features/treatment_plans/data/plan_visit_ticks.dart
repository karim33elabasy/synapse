import 'package:equatable/equatable.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/widgets/app_tooth_chart.dart';

/// One step still to do on a person's accepted plan, offered on the visit sheet ("from the plan").
class OpenPlanStep extends Equatable {
  const OpenPlanStep({
    required this.id,
    required this.planId,
    required this.planTitle,
    required this.name,
    required this.stage,
    this.itemId,
    this.site,
  });

  final String id;
  final String planId;
  final String planTitle;

  /// The service name, or the words typed on the step.
  final String name;
  final int stage;
  final String? itemId;

  /// FDI teeth (`16,26`) or null.
  final String? site;

  @override
  List<Object?> get props => <Object?>[id, planId, planTitle, name, stage, itemId, site];
}

/// What a recorded visit does to the person's treatment plans (specs/031 F-07): a service recorded on the same
/// teeth as a planned step of an ACCEPTED plan ticks that step done (with the visit), and a plan whose steps are
/// all done or not needed finishes. Matching: same service; a step with teeth is done when the visit's line names
/// all its teeth; a step without teeth is done by a line of that service (the earliest visit first). Runs inside
/// the visit's own transaction, so it is offline and atomic with the visit.
abstract class PlanVisitTicks {
  static const String openStepsSql =
      "SELECT i.id, i.plan_id, p.title, COALESCE(ci.name, i.label, '') AS name, i.stage, i.item_id, i.site "
      'FROM ${Tables.treatmentPlanItems} i JOIN ${Tables.treatmentPlans} p ON p.id = i.plan_id '
      'LEFT JOIN ${Tables.catalogItems} ci ON ci.id = i.item_id '
      "WHERE p.contact_id = ? AND p.deleted_at IS NULL AND p.status = 'accepted' "
      "AND i.deleted_at IS NULL AND i.status = 'planned' "
      'ORDER BY p.proposed_at, i.stage, i.sort, i.created_at';

  static OpenPlanStep stepOf(DbRow r) => OpenPlanStep(
    id: r['id']! as String,
    planId: r['plan_id']! as String,
    planTitle: r['title'] as String? ?? '',
    name: r['name'] as String? ?? '',
    stage: r['stage'] is int ? r['stage']! as int : 1,
    itemId: r['item_id'] as String?,
    site: (r['site'] as String?)?.trim().isEmpty ?? true ? null : (r['site'] as String).trim(),
  );

  static Future<List<OpenPlanStep>> openSteps(AppDatabase db, String contactId) async =>
      (await db.getAll(openStepsSql, <Object?>[contactId])).map(stepOf).toList(growable: false);

  /// The steps [lines] (service id, teeth text) complete, in order; each step at most once.
  static List<OpenPlanStep> matches(
    List<OpenPlanStep> open,
    List<({String itemId, String? site})> lines,
  ) {
    final List<OpenPlanStep> out = <OpenPlanStep>[];
    for (final ({String itemId, String? site}) l in lines) {
      final Set<int> teeth = ToothNumbers.parse(l.site);
      bool usedPlain = false;
      for (final OpenPlanStep s in open) {
        if (s.itemId != l.itemId || out.contains(s)) {
          continue;
        }
        final Set<int> need = ToothNumbers.parse(s.site);
        if (need.isEmpty) {
          // A step without teeth: one per line.
          if (!usedPlain) {
            out.add(s);
            usedPlain = true;
          }
          continue;
        }
        if (teeth.containsAll(need)) {
          out.add(s);
        }
      }
    }
    return out;
  }

  /// Ticks the matching steps done with [visitId]; answers the ids ticked.
  static Future<List<String>> tick(
    DbTransaction tx, {
    required String contactId,
    required String visitId,
    required List<({String itemId, String? site})> lines,
    required String now,
  }) async {
    if (lines.isEmpty) {
      return const <String>[];
    }
    final List<OpenPlanStep> open = (await tx.getAll(openStepsSql, <Object?>[
      contactId,
    ])).map(stepOf).toList(growable: false);
    final List<OpenPlanStep> done = matches(open, lines);
    final Set<String> plans = <String>{};
    for (final OpenPlanStep s in done) {
      await tx.update(Tables.treatmentPlanItems, s.id, <String, Object?>{
        'status': 'done',
        'done_at': now,
        'visit_id': visitId,
      });
      plans.add(s.planId);
    }
    for (final String planId in plans) {
      final DbRow? left = await tx.getOptional(
        "SELECT SUM(CASE WHEN status = 'planned' THEN 1 ELSE 0 END) AS open_steps "
        'FROM ${Tables.treatmentPlanItems} WHERE plan_id = ? AND deleted_at IS NULL',
        <Object?>[planId],
      );
      final Object? n = left?['open_steps'];
      if ((n is num ? n.toInt() : 0) == 0) {
        await tx.update(Tables.treatmentPlans, planId, <String, Object?>{'status': 'done'});
      }
    }
    return done.map((OpenPlanStep s) => s.id).toList(growable: false);
  }
}
