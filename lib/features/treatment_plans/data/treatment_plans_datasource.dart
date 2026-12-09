import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/catalog_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/doctors_cols.dart';
import 'package:synapse/core/db/cols/treatment_plan_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/treatment_plans/domain/treatment_plan.dart';

/// Treatment plans on this PC (uploaded through merge_row, visits.record).
class TreatmentPlansDatasource {
  const TreatmentPlansDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  String get _now => clock.now().toUtc().toIso8601String();

  static const String _p = 'p';
  static const String _i = 'i';

  /// The plans of one person, newest first, each with its steps (one row per step; a plan without steps has
  /// one row with no step).
  Stream<List<TreatmentPlan>> watchPlans(String contactId) {
    return db
        .watch(
          'SELECT $_p.${CommonCols.id} AS plan_id, $_p.${TreatmentPlansCols.title} AS title, '
          '$_p.${TreatmentPlansCols.status} AS plan_status, $_p.${TreatmentPlansCols.proposedAt} AS proposed_at, '
          '$_p.${TreatmentPlansCols.doctorId} AS doctor_id, d.${DoctorsCols.name} AS doctor_name, '
          '$_p.${TreatmentPlansCols.declineReason} AS decline_reason, '
          '$_i.${CommonCols.id} AS step_id, $_i.${TreatmentPlanItemsCols.itemId} AS item_id, '
          '$_i.${TreatmentPlanItemsCols.label} AS label, ci.${CatalogItemsCols.name} AS item_name, '
          '$_i.${TreatmentPlanItemsCols.site} AS site, $_i.${TreatmentPlanItemsCols.stage} AS stage, '
          '$_i.${TreatmentPlanItemsCols.qty} AS qty, $_i.${TreatmentPlanItemsCols.priceMinor} AS price_minor, '
          '$_i.${TreatmentPlanItemsCols.status} AS step_status, $_i.${TreatmentPlanItemsCols.labName} AS lab_name, '
          '$_i.${TreatmentPlanItemsCols.labDueOn} AS lab_due_on, '
          '$_i.${TreatmentPlanItemsCols.labSentOn} AS lab_sent_on, '
          '$_i.${TreatmentPlanItemsCols.labReceivedOn} AS lab_received_on, '
          '$_i.${TreatmentPlanItemsCols.labTryInOn} AS lab_try_in_on '
          'FROM ${Tables.treatmentPlans} $_p '
          'LEFT JOIN ${Tables.treatmentPlanItems} $_i ON $_i.${TreatmentPlanItemsCols.planId} = $_p.${CommonCols.id} '
          'AND $_i.${CommonCols.deletedAt} IS NULL '
          'LEFT JOIN ${Tables.catalogItems} ci ON ci.${CommonCols.id} = $_i.${TreatmentPlanItemsCols.itemId} '
          'LEFT JOIN ${Tables.doctors} d ON d.${CommonCols.id} = $_p.${TreatmentPlansCols.doctorId} '
          'WHERE $_p.${TreatmentPlansCols.contactId} = ? AND $_p.${CommonCols.deletedAt} IS NULL '
          'ORDER BY $_p.${TreatmentPlansCols.proposedAt} DESC, $_i.${TreatmentPlanItemsCols.stage}, '
          '$_i.${TreatmentPlanItemsCols.sort}, $_i.${CommonCols.createdAt}',
          parameters: <Object?>[contactId],
        )
        .map(plansOf);
  }

  static int _int(Object? v) => v is int ? v : (v is num ? v.toInt() : 0);

  /// Groups the joined rows into plans (keeps their order).
  static List<TreatmentPlan> plansOf(List<DbRow> rows) {
    final Map<String, DbRow> head = <String, DbRow>{};
    final Map<String, List<PlanStep>> steps = <String, List<PlanStep>>{};
    for (final DbRow r in rows) {
      final String id = r['plan_id']! as String;
      head.putIfAbsent(id, () => r);
      final List<PlanStep> list = steps.putIfAbsent(id, () => <PlanStep>[]);
      final String? step = r['step_id'] as String?;
      if (step != null) {
        list.add(
          PlanStep(
            id: step,
            planId: id,
            name: (r['item_name'] as String?) ?? (r['label'] as String?) ?? '',
            itemId: r['item_id'] as String?,
            site: r['site'] as String?,
            stage: _int(r['stage']) < 1 ? 1 : _int(r['stage']),
            qty: _int(r['qty']) < 1 ? 1 : _int(r['qty']),
            priceMinor: _int(r['price_minor']),
            status: StepStatus.fromValue(r['step_status']),
            labName: r['lab_name'] as String?,
            labDueOn: DateTime.tryParse(r['lab_due_on'] as String? ?? ''),
            labSentOn: DateTime.tryParse(r['lab_sent_on'] as String? ?? ''),
            labReceivedOn: DateTime.tryParse(r['lab_received_on'] as String? ?? ''),
            labTryInOn: DateTime.tryParse(r['lab_try_in_on'] as String? ?? ''),
          ),
        );
      }
    }
    return <TreatmentPlan>[
      for (final MapEntry<String, DbRow> e in head.entries)
        TreatmentPlan(
          id: e.key,
          contactId: '',
          title: e.value['title'] as String? ?? '',
          status: PlanStatus.fromValue(e.value['plan_status']),
          proposedAt:
              DateTime.tryParse(e.value['proposed_at'] as String? ?? '')?.toUtc() ??
              DateTime.utc(1970),
          doctorId: e.value['doctor_id'] as String?,
          doctorName: e.value['doctor_name'] as String?,
          declineReason: e.value['decline_reason'] as String?,
          steps: steps[e.key]!,
        ),
    ];
  }

  /// Active services of the catalogue, by name.
  Future<List<PlanService>> services() async {
    final List<DbRow> rows = await db.getAll(
      'SELECT ${CommonCols.id}, ${CatalogItemsCols.name}, ${CatalogItemsCols.defaultPriceMinor} '
      'FROM ${Tables.catalogItems} WHERE COALESCE(${CatalogItemsCols.isActive}, 1) = 1 '
      'AND ${CommonCols.deletedAt} IS NULL ORDER BY ${CatalogItemsCols.name}',
    );
    return <PlanService>[
      for (final DbRow r in rows)
        PlanService(
          id: r[CommonCols.id]! as String,
          name: r[CatalogItemsCols.name] as String? ?? '',
          priceMinor: _int(r[CatalogItemsCols.defaultPriceMinor]),
        ),
    ];
  }

  Future<List<PlanDoctor>> doctors() async {
    final List<DbRow> rows = await db.getAll(
      'SELECT ${CommonCols.id}, ${DoctorsCols.name} FROM ${Tables.doctors} '
      'WHERE COALESCE(${DoctorsCols.isActive}, 1) = 1 AND ${CommonCols.deletedAt} IS NULL '
      'ORDER BY ${DoctorsCols.name}',
    );
    return <PlanDoctor>[
      for (final DbRow r in rows)
        PlanDoctor(id: r[CommonCols.id]! as String, name: r[DoctorsCols.name] as String? ?? ''),
    ];
  }

  Future<String> currency() async {
    final DbRow? org = await db.getOptional('SELECT currency FROM ${Tables.organizations} LIMIT 1');
    return (org?['currency'] as String?) ?? 'EGP';
  }

  Future<String> createPlan({required String contactId, required String title, String? doctorId}) {
    return db.writeTransaction(
      (DbTransaction tx) => tx.insert(Tables.treatmentPlans, <String, Object?>{
        TreatmentPlansCols.branchId: identity.branchId,
        TreatmentPlansCols.contactId: contactId,
        TreatmentPlansCols.doctorId: doctorId,
        TreatmentPlansCols.title: title.trim(),
        TreatmentPlansCols.status: PlanStatus.proposed.value,
        TreatmentPlansCols.proposedAt: _now,
      }),
    );
  }

  Future<void> addStep({
    required String planId,
    required int stage,
    required int priceMinor,
    String? itemId,
    String? label,
    String? site,
    int qty = 1,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      final DbRow? n = await tx.getOptional(
        'SELECT COUNT(*) AS n FROM ${Tables.treatmentPlanItems} WHERE ${TreatmentPlanItemsCols.planId} = ?',
        <Object?>[planId],
      );
      await tx.insert(Tables.treatmentPlanItems, <String, Object?>{
        TreatmentPlanItemsCols.planId: planId,
        TreatmentPlanItemsCols.itemId: itemId,
        TreatmentPlanItemsCols.label: itemId == null ? label?.trim() : null,
        TreatmentPlanItemsCols.site: site == null || site.trim().isEmpty ? null : site.trim(),
        TreatmentPlanItemsCols.stage: stage.clamp(1, 60),
        TreatmentPlanItemsCols.sort: _int(n?['n']).clamp(0, 30000),
        TreatmentPlanItemsCols.qty: qty.clamp(1, 99),
        TreatmentPlanItemsCols.priceMinor: priceMinor < 0 ? 0 : priceMinor,
        TreatmentPlanItemsCols.status: StepStatus.planned.value,
      });
    });
  }

  /// Marks a step; an accepted plan whose counted steps are all done becomes finished.
  Future<void> setStepStatus({
    required String planId,
    required String stepId,
    required StepStatus status,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.treatmentPlanItems, stepId, <String, Object?>{
        TreatmentPlanItemsCols.status: status.value,
        TreatmentPlanItemsCols.doneAt: status == StepStatus.done ? _now : null,
      });
      final DbRow? left = await tx.getOptional(
        'SELECT '
        "SUM(CASE WHEN ${TreatmentPlanItemsCols.status} = 'planned' THEN 1 ELSE 0 END) AS open_steps, "
        "SUM(CASE WHEN ${TreatmentPlanItemsCols.status} = 'done' THEN 1 ELSE 0 END) AS done_steps "
        'FROM ${Tables.treatmentPlanItems} WHERE ${TreatmentPlanItemsCols.planId} = ? '
        'AND ${CommonCols.deletedAt} IS NULL',
        <Object?>[planId],
      );
      final DbRow? plan = await tx.getOptional(
        'SELECT ${TreatmentPlansCols.status} FROM ${Tables.treatmentPlans} WHERE ${CommonCols.id} = ?',
        <Object?>[planId],
      );
      final String? now = plan?[TreatmentPlansCols.status] as String?;
      final bool complete = _int(left?['open_steps']) == 0 && _int(left?['done_steps']) > 0;
      if (now == PlanStatus.accepted.value && complete) {
        await tx.update(Tables.treatmentPlans, planId, <String, Object?>{
          TreatmentPlansCols.status: PlanStatus.done.value,
        });
      } else if (now == PlanStatus.done.value && !complete) {
        await tx.update(Tables.treatmentPlans, planId, <String, Object?>{
          TreatmentPlansCols.status: PlanStatus.accepted.value,
        });
      }
    });
  }

  static String? _day(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
            '${d.day.toString().padLeft(2, '0')}';

  /// specs/031 F-08: the lab case of a step (name and its four dates; null clears a date).
  Future<void> setLab({
    required String stepId,
    String? labName,
    DateTime? sent,
    DateTime? due,
    DateTime? received,
    DateTime? tryIn,
  }) {
    final String name = (labName ?? '').trim();
    return db.writeTransaction(
      (DbTransaction tx) => tx.update(Tables.treatmentPlanItems, stepId, <String, Object?>{
        TreatmentPlanItemsCols.labName: name.isEmpty ? null : name,
        TreatmentPlanItemsCols.labSentOn: _day(sent),
        TreatmentPlanItemsCols.labDueOn: _day(due),
        TreatmentPlanItemsCols.labReceivedOn: _day(received),
        TreatmentPlanItemsCols.labTryInOn: _day(tryIn),
      }),
    );
  }

  /// The clinic's labs (vendors of kind lab), on PCs that hold the vendors (expenses roles); id and name.
  Future<List<({String id, String name})>> labs() async {
    final List<DbRow> rows = await db.getAll(
      "SELECT id, name FROM ${Tables.vendors} WHERE kind = 'lab' AND deleted_at IS NULL "
      'AND COALESCE(is_active, 1) = 1 ORDER BY name',
    );
    return <({String id, String name})>[
      for (final DbRow r in rows) (id: r['id']! as String, name: r['name'] as String? ?? ''),
    ];
  }

  /// The patient's answer: accepted, or declined with a reason (a journey lost reason code).
  Future<void> decide({
    required String planId,
    required bool accepted,
    String? reason,
    String? note,
  }) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.treatmentPlans, planId, <String, Object?>{
        TreatmentPlansCols.status: accepted ? PlanStatus.accepted.value : PlanStatus.declined.value,
        TreatmentPlansCols.decidedAt: _now,
        TreatmentPlansCols.decidedBy: identity.memberId,
        TreatmentPlansCols.declineReason: accepted ? null : reason,
        TreatmentPlansCols.declineNote: accepted || note == null || note.trim().isEmpty
            ? null
            : note.trim(),
      });
    });
  }

  Future<void> cancel(String planId) {
    return db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.treatmentPlans, planId, <String, Object?>{
        TreatmentPlansCols.status: PlanStatus.cancelled.value,
      });
    });
  }
}
