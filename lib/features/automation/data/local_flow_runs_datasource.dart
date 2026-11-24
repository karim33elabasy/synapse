import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/automation/data/flow_models.dart';
import 'package:synapse/features/automation/data/flows_sql.dart';
import 'package:synapse/features/automation/domain/entities/flow_editor_data.dart';
import 'package:synapse/features/automation/domain/entities/flow_numbers.dart';
import 'package:synapse/features/automation/domain/entities/flow_run.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/params/flow_params.dart';

/// Runs and their numbers on this PC (downloaded for `automation.view`; written by the server only): the flow
/// screen, the profile's flows, the test run sheet.
class LocalFlowRunsDatasource {
  const LocalFlowRunsDatasource({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  static const String _trigger =
      'SELECT (SELECT 1 FROM ${Tables.flowRuns} LIMIT 1), (SELECT 1 FROM ${Tables.flowStepStats} LIMIT 1), '
      '(SELECT 1 FROM ${Tables.flows} LIMIT 1), (SELECT 1 FROM ${Tables.flowSteps} LIMIT 1), '
      '(SELECT 1 FROM ${Tables.contacts} LIMIT 1)';

  static const String _runTrigger =
      'SELECT (SELECT 1 FROM ${Tables.flowRuns} LIMIT 1), (SELECT 1 FROM ${Tables.messages} LIMIT 1)';

  /// The number of each step of a version (reading order), by step id.
  Future<Map<String, int>> _numbers(String? versionId, Map<String, Map<String, int>> cache) async {
    if (versionId == null) {
      return const <String, int>{};
    }
    final Map<String, int>? known = cache[versionId];
    if (known != null) {
      return known;
    }
    final DbRow? v = await db.getOptional(FlowsSql.version, <Object?>[versionId]);
    final Map<String, int> n = FlowModels.graph(
      FlowModels.text(v?[FlowVersionsCols.firstStepId]),
      await db.getAll(FlowsSql.steps, <Object?>[versionId]),
    ).numbers();
    cache[versionId] = n;
    return n;
  }

  Future<List<FlowRunEntity>> _runs(String sql, List<Object?> args) async {
    final Map<String, Map<String, int>> cache = <String, Map<String, int>>{};
    return <FlowRunEntity>[
      for (final DbRow r in await db.getAll(sql, args))
        FlowModels.run(
          r,
          numbers: await _numbers(FlowModels.text(r[FlowRunsCols.versionId]), cache),
        ),
    ];
  }

  Stream<FlowNumbers> watchNumbers(FlowNumbersParams p) =>
      db.watch(_trigger).asyncMap((_) => _flowNumbers(p));

  Future<FlowNumbers> _flowNumbers(FlowNumbersParams p) async {
    final DateTime now = clock.now().toUtc();
    final String since = now.subtract(Duration(days: p.days)).toIso8601String();
    final String day = since.substring(0, 10);
    final DbRow? fig = await db.getOptional(FlowsSql.figures, <Object?>[p.flowId, since, day]);
    final DbRow? flow = await db.getOptional(FlowsSql.flowById, <Object?>[p.flowId]);
    final String? live =
        FlowModels.text(flow?[FlowsCols.currentVersionId]) ??
        FlowModels.text(flow?[FlowsCols.draftVersionId]);
    final Map<String, int> byId = await _numbers(live, <String, Map<String, int>>{});
    final Map<String, int> byKey = <String, int>{};
    if (live != null) {
      for (final DbRow s in await db.getAll(FlowsSql.steps, <Object?>[live])) {
        final int? n = byId[s[CommonCols.id]];
        if (n != null) {
          byKey[(s[FlowStepsCols.stepKey] as String?) ?? ''] = n;
        }
      }
    }
    final List<StepNumbers> steps = <StepNumbers>[
      for (final DbRow r in await db.getAll(FlowsSql.stepStats, <Object?>[p.flowId, day]))
        StepNumbers(
          stepKey: (r['step_key'] as String?) ?? '',
          kind: (r['kind'] as String?) ?? '',
          number: byKey[r['step_key']] ?? 0,
          entered: FlowModels.intOf(r['entered']),
          sent: FlowModels.intOf(r['sent']),
          delivered: FlowModels.intOf(r['delivered']),
          read: FlowModels.intOf(r['read']),
          replied: FlowModels.intOf(r['replied']),
          failed: FlowModels.intOf(r['failed']),
          expired: FlowModels.intOf(r['expired']),
          skipped: _reasons(r['skipped']),
        ),
    ]..sort((StepNumbers a, StepNumbers b) => _order(a.number).compareTo(_order(b.number)));
    final DbRow? org = await db.getOptional(FlowsSql.organization);
    final Object? settings = FlowModels.json(org?['settings']);
    final String country = settings is Map && settings['country'] is String
        ? (settings['country'] as String).toUpperCase()
        : 'EG';
    final DbRow? price = await db.getOptional(FlowsSql.utilityPrice, <Object?>[
      country,
      now.toIso8601String(),
    ]);
    final int free = FlowModels.intOf(fig?['free']);
    return FlowNumbers(
      flowNameEn: FlowModels.text(flow?[FlowsCols.nameEn]) ?? flow?[FlowsCols.key] as String?,
      flowNameAr: FlowModels.text(flow?[FlowsCols.nameAr]),
      entered: FlowModels.intOf(fig?['entered']),
      goal: FlowModels.intOf(fig?['goal']),
      booked: FlowModels.intOf(fig?['booked']),
      paidMinor: FlowModels.intOf(fig?['paid']),
      currency: (org?['currency'] as String?) ?? 'EGP',
      costUsdMicro: FlowModels.intOf(fig?['cost']),
      freeCount: free,
      savedUsdMicro: free * FlowModels.intOf(price?['usd_micro']),
      steps: steps,
      sides: <SplitSide>[
        for (final DbRow s in await db.getAll(FlowsSql.sides, <Object?>[p.flowId, day]))
          SplitSide(
            side: (s['side'] as String?) ?? 'a',
            entered: FlowModels.intOf(s['entered']),
            replied: FlowModels.intOf(s['replied']),
            booked: FlowModels.intOf(s['booked']),
          ),
      ],
      inside: await _runs(FlowsSql.inside, <Object?>[
        p.flowId,
        FlowNumbersParams.pageSize,
        p.page * FlowNumbersParams.pageSize,
      ]),
      insideTotal: FlowModels.intOf(
        (await db.getOptional(FlowsSql.insideNow, <Object?>[p.flowId]))?['n'],
      ),
    );
  }

  /// Steps no longer in the live version go last.
  static int _order(int n) => n == 0 ? 1 << 20 : n;

  /// The `skipped` objects of several days joined (`{"quiet_hours": 2}|{"care_first": 1}`).
  static Map<String, int> _reasons(Object? raw) {
    final Map<String, int> out = <String, int>{};
    for (final String part in ((raw as String?) ?? '').split('|')) {
      if (part.trim().isEmpty) {
        continue;
      }
      try {
        final Object? m = jsonDecode(part);
        if (m is Map) {
          for (final MapEntry<dynamic, dynamic> e in m.entries) {
            out['${e.key}'] = (out['${e.key}'] ?? 0) + FlowModels.intOf(e.value);
          }
        }
      } on FormatException {
        // A broken day is left out.
      }
    }
    return out;
  }

  Stream<PersonFlows> watchPersonFlows(String contactId) => db.watch(_trigger).asyncMap((_) async {
    final List<FlowRunEntity> all = await _runs(FlowsSql.personRuns, <Object?>[contactId]);
    return PersonFlows(
      live: <FlowRunEntity>[
        for (final FlowRunEntity r in all)
          if (r.isLive) r,
      ],
      ended: <FlowRunEntity>[
        for (final FlowRunEntity r in all)
          if (!r.isLive) r,
      ],
      liveCount: FlowModels.intOf(
        (await db.getOptional(FlowsSql.liveFlowsCount, <Object?>[contactId]))?['n'],
      ),
    );
  });

  Stream<FlowRunEntity?> watchRun(String runId) => db.watch(_runTrigger).asyncMap((_) async {
    final DbRow? r = await db.getOptional(FlowsSql.run, <Object?>[runId]);
    if (r == null) {
      return null;
    }
    final Map<String, Map<String, int>> cache = <String, Map<String, int>>{};
    return FlowModels.run(
      r,
      numbers: await _numbers(FlowModels.text(r[FlowRunsCols.versionId]), cache),
      messages: <RunMessage>[
        for (final DbRow m in await db.getAll(FlowsSql.runMessages, <Object?>[runId]))
          RunMessage(
            at: FlowModels.date(m['at']) ?? DateTime.now().toUtc(),
            body: (m['body'] as String?) ?? '',
            state: (m['state'] as String?) ?? 'sent',
          ),
      ],
    );
  });

  Future<List<EditorOption>> searchPeople(String query) async {
    final String q = query.trim();
    if (q.length < 2) {
      return const <EditorOption>[];
    }
    return <EditorOption>[
      for (final DbRow r in await db.getAll(FlowsSql.people, <Object?>[q]))
        EditorOption(
          id: r['id']! as String,
          nameEn: (r['name'] as String?) ?? '',
          detail: r['phone'] as String?,
        ),
    ];
  }

  /// The bell notes for [memberId] or their role since [since] (synced `events`, any member).
  Stream<List<EngineNote>> watchNotes(String memberId, DateTime since) => db
      .watch(FlowsSql.notes, parameters: <Object?>[memberId, since.toUtc().toIso8601String()])
      .map(
        (List<DbRow> rows) => <EngineNote>[
          for (final DbRow r in rows)
            if (FlowModels.date(r['at']) != null) _note(r),
        ],
      );

  static EngineNote _note(DbRow r) {
    final Object? d = FlowModels.json(r['data']);
    final Map<Object?, Object?> m = d is Map ? d : const <Object?, Object?>{};
    return EngineNote(
      id: r['id']! as String,
      at: FlowModels.date(r['at'])!,
      contactId: FlowModels.text(r['contact_id']),
      textEn: FlowModels.text(m['text_en']),
      textAr: FlowModels.text(m['text_ar']),
      fromEn: FlowModels.text(m['from_en']),
      fromAr: FlowModels.text(m['from_ar']),
    );
  }
}
