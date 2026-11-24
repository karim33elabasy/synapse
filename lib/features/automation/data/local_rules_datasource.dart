import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/automation/data/flow_models.dart';
import 'package:synapse/features/automation/data/flows_sql.dart';
import 'package:synapse/features/automation/data/rules_sql.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/rule_params.dart';
import 'package:synapse/features/automation/domain/rules/rule_rules.dart';
import 'package:synapse/features/automation/domain/rules/template_rules.dart';

/// The clinic's rules on this PC. Writes upload through `merge_row` (`automation.manage`); a rule set active is
/// checked by the server when it arrives (`activate_rule`), a refusal comes back as `activation_problem`.
class LocalRulesDatasource {
  const LocalRulesDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  Stream<List<RuleEntity>> watchRules() => db
      .watch(RulesSql.rules)
      .map((List<DbRow> rows) => <RuleEntity>[for (final DbRow r in rows) rule(r)]);

  Stream<RuleOptions> watchOptions() => db.watch(RulesSql.trigger).asyncMap((_) => _options());

  Future<RuleOptions> _options() async {
    EditorOption named(DbRow r) => EditorOption(
      id: r['id']! as String,
      nameEn: FlowModels.text(r['name_en']) ?? FlowModels.text(r['name_ar']) ?? '',
      nameAr: FlowModels.text(r['name_ar']),
    );
    final Map<String, String> buttons = <String, String>{};
    for (final DbRow t in await db.getAll(RulesSql.buttons)) {
      final Object? list = FlowModels.json(t['buttons']);
      final String name = FlowModels.text(t['name_en']) ?? FlowModels.text(t['key']) ?? '';
      if (list is List) {
        for (final Object? b in list) {
          if (b is Map && b['key'] is String && (b['key'] as String).isNotEmpty) {
            buttons[b['key'] as String] = '${b['text'] ?? b['key']} ($name)';
          }
        }
      }
    }
    return RuleOptions(
      tags: <EditorOption>[for (final DbRow t in await db.getAll(FlowsSql.tags)) named(t)],
      roles: <EditorOption>[
        for (final DbRow r in await db.getAll(FlowsSql.roles))
          EditorOption(id: r['id']! as String, nameEn: (r['name'] as String?) ?? ''),
      ],
      members: <EditorOption>[
        for (final DbRow m in await db.getAll(RulesSql.members))
          EditorOption(id: m['id']! as String, nameEn: (m['name'] as String?) ?? ''),
      ],
      flows: <EditorOption>[
        for (final DbRow f in await db.getAll(RulesSql.flows))
          EditorOption(
            id: f['id']! as String,
            nameEn: FlowModels.text(f['name_en']) ?? (f['key'] as String? ?? ''),
            nameAr: FlowModels.text(f['name_ar']),
            detail: f['state'] as String?,
          ),
      ],
      items: <EditorOption>[
        for (final DbRow i in await db.getAll(RulesSql.items))
          EditorOption(
            id: i['id']! as String,
            nameEn: (i['name'] as String?) ?? '',
            detail: i['kind'] as String?,
          ),
      ],
      buttons: buttons,
    );
  }

  static RuleEntity rule(DbRow r) {
    final Object? c = FlowModels.json(r[RulesCols.conditions]);
    final Object? a = FlowModels.json(r[RulesCols.actions]);
    return RuleEntity(
      id: r[CommonCols.id]! as String,
      key: (r[RulesCols.key] as String?) ?? '',
      nameEn: FlowModels.text(r[RulesCols.nameEn]),
      nameAr: FlowModels.text(r[RulesCols.nameAr]),
      descriptionEn: FlowModels.text(r[RulesCols.descriptionEn]),
      descriptionAr: FlowModels.text(r[RulesCols.descriptionAr]),
      owner: FlowModels.text(r[RulesCols.owner]) ?? 'clinic',
      priority: FlowModels.intOf(r[RulesCols.priority], RuleRules.defaultPriority),
      state: RuleState.fromCode(r[RulesCols.state] as String?),
      eventKey: (r[RulesCols.eventKey] as String?) ?? '',
      eventItemId: FlowModels.text(r[RulesCols.eventItemId]),
      conditions: c is Map
          ? <String, Object?>{
              for (final MapEntry<dynamic, dynamic> e in c.entries) '${e.key}': e.value,
            }
          : const <String, Object?>{'all': <Object?>[]},
      actions: <RuleAction>[
        if (a is List)
          for (final Object? x in a)
            if (x is Map)
              RuleAction.fromJson(<String, Object?>{
                for (final MapEntry<dynamic, dynamic> e in x.entries) '${e.key}': e.value,
              }),
      ],
      activationProblem: FlowModels.text(r[RulesCols.activationProblem]),
      fired30d: FlowModels.intOf(r[RulesCols.fired30d]),
      lastFiredAt: FlowModels.date(r[RulesCols.lastFiredAt]),
    );
  }

  static String? _clean(String v) => v.trim().isEmpty ? null : v.trim();

  /// Writes the rule; a new one gets its key from its name. [SaveRuleParams.activate] sets it active in the same
  /// write (the server checks it when it arrives); otherwise the state is left as it is.
  Future<String> save(SaveRuleParams p) => db.writeTransaction((DbTransaction tx) async {
    final DbRow row = <String, Object?>{
      RulesCols.nameEn: _clean(p.nameEn),
      RulesCols.nameAr: _clean(p.nameAr),
      RulesCols.descriptionEn: _clean(p.descriptionEn),
      RulesCols.descriptionAr: _clean(p.descriptionAr),
      RulesCols.eventKey: p.eventKey,
      RulesCols.eventItemId: RuleRules.isTreatment(p.eventKey) ? p.eventItemId : null,
      RulesCols.conditions: jsonEncode(p.conditions),
      RulesCols.actions: jsonEncode(<Map<String, Object?>>[
        for (final RuleAction a in p.actions) a.toJson(),
      ]),
      RulesCols.priority: p.priority,
      if (p.activate) RulesCols.state: RuleState.active.code,
      if (p.activate && RuleRules.isTreatment(p.eventKey)) RulesCols.backfillDays: p.backfillDays,
    };
    final String? id = p.id;
    if (id == null) {
      final String newId = RowStamper(identity: identity, clock: clock).newId();
      final String name = p.nameEn.trim().isEmpty ? 'rule' : p.nameEn;
      await tx.insert(Tables.rules, <String, Object?>{
        CommonCols.id: newId,
        RulesCols.key: TemplateRules.keyFor(name, newId),
        RulesCols.owner: 'clinic',
        RulesCols.state: p.activate ? RuleState.active.code : RuleState.draft.code,
        ...row,
      });
      return newId;
    }
    if (await tx.getOptional(RulesSql.ruleById, <Object?>[id]) == null) {
      throw const NotFoundFailure();
    }
    await tx.update(Tables.rules, id, row);
    return id;
  });

  Future<void> setState(RuleStateParams p) => db.writeTransaction((DbTransaction tx) async {
    if (await tx.getOptional(RulesSql.ruleById, <Object?>[p.ruleId]) == null) {
      throw const NotFoundFailure();
    }
    await tx.update(Tables.rules, p.ruleId, <String, Object?>{RulesCols.state: p.state.code});
  });

  Future<void> delete(String id) => db.writeTransaction((DbTransaction tx) async {
    if (await tx.getOptional(RulesSql.ruleById, <Object?>[id]) == null) {
      return;
    }
    await tx.update(Tables.rules, id, <String, Object?>{
      CommonCols.deletedAt: clock.now().toUtc().toIso8601String(),
    });
  });
}
