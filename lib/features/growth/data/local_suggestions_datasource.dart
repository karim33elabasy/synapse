import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/growth_report_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/growth/data/dashboard_sql.dart';
import 'package:synapse/features/growth/data/local_growth_datasource.dart';
import 'package:synapse/features/growth/data/rules_sql.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/rules/suggestion_rules.dart';

/// The suggestions on this PC (specs/019 T036): the facts of the ten rules read from the synced rows
/// ([SuggestionsSql]), worked out by [GrowthSuggestionRules]; marking one Done / Not now and making reception's call
/// tasks, both written offline (merge_row's routes keep who and when and drop a second open task for the same person
/// and suggestion). Nothing here sends, pays, edits an ad or applies a preset (FR-038). Throws; the repository maps
/// errors.
class LocalSuggestionsDatasource {
  const LocalSuggestionsDatasource({required this.db, required this.growth});

  final AppDatabase db;
  final LocalGrowthDatasource growth;

  static int _int(Object? v) =>
      v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0);

  static String? _text(Object? v) {
    final String s = (v as String?)?.trim() ?? '';
    return s.isEmpty ? null : s;
  }

  static DateTime? _jd(Object? v) => v is num
      ? DateTime.fromMillisecondsSinceEpoch(
          ((v.toDouble() - 2440587.5) * 86400000).round(),
          isUtc: true,
        )
      : null;

  static DateTime _at(Object? v) =>
      DateTime.tryParse(_text(v) ?? '')?.toUtc() ??
      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Stream<void> watchChanges() => db.watch(SuggestionsSql.changes).map((_) {});

  /// The rules whose `enter_flow` action names each flow.
  static Map<String, Set<String>> _entering(List<DbRow> rules) {
    final Map<String, Set<String>> out = <String, Set<String>>{};
    for (final DbRow r in rules) {
      final String? event = _text(r['event_key']);
      Object? actions;
      try {
        actions = r['actions'] is String ? jsonDecode(r['actions']! as String) : r['actions'];
      } on FormatException {
        actions = null;
      }
      if (event == null || actions is! List) {
        continue;
      }
      for (final Object? a in actions) {
        if (a is Map && a['type'] == 'enter_flow' && a['flow_id'] is String) {
          out.putIfAbsent(a['flow_id'] as String, () => <String>{}).add(event);
        }
      }
    }
    return out;
  }

  static String _digits(String s) => s.replaceAll(RegExp('[^0-9]'), '');

  static bool _test(Object? phone, Set<String> tests) {
    final String d = _digits(_text(phone) ?? '');
    return d.isNotEmpty && tests.contains(d);
  }

  /// Rule 7's facts from [SuggestionsSql.services]' rows (one per service and live patient): test numbers left out;
  /// a patient has no next step without a booking on a later clinic day than their latest visit with it (the visit's
  /// day in [zone]), none made after that visit and no live run.
  static List<ServiceFact> servicesFrom(List<DbRow> rows, String zone, Set<String> tests) {
    final Map<String, (String?, int, int)> by = <String, (String?, int, int)>{};
    for (final DbRow r in rows) {
      if (_test(r['phone'], tests)) {
        continue;
      }
      final DateTime? last = _jd(r['last_jd']);
      final String? booked = _text(r['last_booked_day']);
      final bool later =
          booked != null &&
          last != null &&
          booked.compareTo(_iso(ClinicTime.at(last, zone).date)) > 0;
      final bool noNext = !later && _int(r['booked_after']) == 0 && _int(r['live_run']) == 0;
      final String id = r['item_id']! as String;
      final (String?, int, int) cur = by[id] ?? (_text(r['name']), 0, 0);
      by[id] = (cur.$1, cur.$2 + _int(r['n']), cur.$3 + (noNext ? 1 : 0));
    }
    return <ServiceFact>[
      for (final MapEntry<String, (String?, int, int)> e in by.entries)
        ServiceFact(itemId: e.key, name: e.value.$1, recorded: e.value.$2, noNext: e.value.$3),
    ];
  }

  static List<SuggestionPersonFact> _people(List<DbRow> rows) => <SuggestionPersonFact>[
    for (final DbRow r in rows)
      SuggestionPersonFact(
        contactId: r['cid']! as String,
        phone: _text(r['phone']),
        priceMinor: r['price'] is num ? _int(r['price']) : null,
      ),
  ];

  /// The facts of every rule as of now on this PC.
  Future<SuggestionFacts> facts(GrowthClinic c, GrowthSettings s) async {
    final Map<String, num> t = <String, num>{...GrowthSettings.defaults, ...s.thresholds};
    int n(String k) => (t[k] ?? 0).toInt();
    final DateTime now = growth.clock.now().toUtc();
    final String nowIso = now.toIso8601String();
    final DateTime today = growth.today(c.zone);
    DateTime day(int back) => DateTime(today.year, today.month, today.day - back);
    final DbRow? due = await db.getOptional(SuggestionsSql.due, <Object?>[
      _iso(day(n('sugg_reminder_days'))),
      _iso(day(1)),
    ]);
    final DbRow? arrivals = await db.getOptional(SuggestionsSql.arrivals, <Object?>[nowIso]);
    final Map<String, Set<String>> entering = _entering(await db.getAll(SuggestionsSql.rules));
    final int adDays = n('sugg_weak_ad_days') < 1 ? 1 : n('sugg_weak_ad_days');
    final Map<String, int> balances = await _balances(nowIso, n('sugg_debt_days'), c.testDigits);
    return SuggestionFacts(
      replies: <ReplyWaitFact>[
        for (final DbRow r in await db.getAll(SuggestionsSql.replies, <Object?>[
          now.subtract(const Duration(days: 7)).toIso8601String(),
          nowIso,
        ]))
          if (_jd(r['asked']) case final DateTime asked)
            ReplyWaitFact(
              askedAt: asked,
              repliedAt: _jd(r['replied']),
              limitMinutes: _int(r['lim']),
              phone: _text(r['phone']),
            ),
      ],
      adLeadPhones: <String?>[
        for (final DbRow r in await db.getAll(DashboardSql.leads(branch: false), <Object?>[
          now.subtract(Duration(days: n('sugg_race_days'))).toIso8601String(),
          nowIso,
        ]))
          if (r['kind'] == 'touch' && _text(r['ad_id']) != null && r['source_type'] != 'post')
            _text(r['phone']),
      ],
      flows: <SuggestionFlowFact>[
        for (final DbRow r in await db.getAll(SuggestionsSql.flows))
          SuggestionFlowFact(
            id: r[CommonCols.id]! as String,
            name: _text(r['name']) ?? '',
            state: _text(r['state']) ?? 'draft',
            group: _text(r['report_group']) ?? 'care',
            updatedAt: _at(r[CommonCols.updatedAt]),
            enteredBy: entering[r[CommonCols.id]] ?? const <String>{},
          ),
      ],
      due: _int(due?['due']),
      noShows: _int(due?['ns']),
      ready: _people(
        await db.getAll(SuggestionsSql.ready, <Object?>[nowIso, n('sugg_ready_hours')]),
      ),
      recall: _people(
        await db.getAll(SuggestionsSql.recall, <Object?>[
          nowIso,
          n('sugg_recall_days'),
          n('flow_window_days'),
        ]),
      ),
      plans: _people(await db.getAll(SuggestionsSql.plans, <Object?>[nowIso, n('sugg_plan_days')])),
      services: servicesFrom(
        await db.getAll(SuggestionsSql.services, <Object?>[nowIso, n('sugg_service_days')]),
        c.zone,
        c.testDigits,
      ),
      adSpend: <String, int>{
        for (final DbRow r in await db.getAll(SuggestionsSql.adSpend, <Object?>[
          _iso(day(adDays - 1)),
          _iso(today),
          c.currency,
        ]))
          r['ad']! as String: _int(r['spend']),
      },
      adBookings: <String, int>{
        for (final DbRow r in await db.getAll(SuggestionsSql.adBookings, <Object?>[
          nowIso,
          LocalGrowthDatasource.midnight(day(adDays - 1), c.zone),
        ]))
          r['ad']! as String: _int(r['n']),
      },
      adNames: <String, String>{
        for (final DbRow r in await db.getAll(SuggestionsSql.adNames))
          r['ad']! as String: r['name']! as String,
      },
      steps: <StepFact>[
        for (final DbRow r in await db.getAll(SuggestionsSql.steps, <Object?>[
          _iso(day(29)),
          _iso(today),
        ]))
          StepFact(
            stepId: r['step_id']! as String,
            flowId: _text(r['flow_id']),
            label: _text(r['label']),
            stepKey: _text(r['step_key']),
            sent: _int(r['sent']),
            read: _int(r['read']),
            replied: _int(r['replied']),
            stopped: _int(r['stopped']),
          ),
      ],
      balances: balances,
      arrivedPeople: _int(arrivals?['n']),
      arrivedPaidMinor: _int(arrivals?['paid']),
      marks: <SuggestionMark>[
        for (final DbRow r in await db.getAll(SuggestionsSql.marks))
          SuggestionMark(
            rule: _text(r[GrowthSuggestionMarksCols.ruleKey]) ?? '',
            subjectKey: _text(r[GrowthSuggestionMarksCols.subjectKey]) ?? '',
            until: _at(r[GrowthSuggestionMarksCols.until]),
            createdAt: _at(r[CommonCols.createdAt]),
          ),
      ],
    );
  }

  /// Per person (not a test number), the unpaid balance of the invoices issued at least [days] days ago.
  Future<Map<String, int>> _balances(String nowIso, int days, Set<String> tests) async {
    final Map<String, int> out = <String, int>{};
    for (final DbRow r in await db.getAll(SuggestionsSql.balances, <Object?>[nowIso, days])) {
      final int owed = _int(r['owed']);
      if (owed > 0 && !_test(r['phone'], tests)) {
        final String cid = r['cid']! as String;
        out[cid] = (out[cid] ?? 0) + owed;
      }
    }
    return out;
  }

  /// Marks [rule] (and its [subjectKey]) Done or Not now for the clinic's `hide_suggestion_days`; written offline.
  Future<void> mark(SuggestionRule rule, String subjectKey, {required bool done}) async {
    final GrowthSettings s = await growth.settings();
    final DateTime until = growth.clock.now().toUtc().add(
      Duration(days: s.threshold('hide_suggestion_days').toInt()),
    );
    await db.writeTransaction((DbTransaction tx) async {
      await tx.insert(Tables.growthSuggestionMarks, <String, Object?>{
        GrowthSuggestionMarksCols.ruleKey: rule.key,
        GrowthSuggestionMarksCols.subjectKey: subjectKey,
        GrowthSuggestionMarksCols.mark: done ? 'done' : 'not_now',
        GrowthSuggestionMarksCols.until: until.toIso8601String(),
      });
    });
  }

  /// Makes one open call task of [rule] for each of [contactIds] that has none, with the same id on every PC the
  /// same clinic day (person, rule, day), offline; the number made.
  Future<int> makeCalls(
    SuggestionRule rule,
    List<String> contactIds, {
    required String orgId,
  }) async {
    final GrowthClinic c = await growth.clinic();
    final DateTime today = growth.today(c.zone);
    final String now = growth.clock.now().toUtc().toIso8601String();
    return db.writeTransaction((DbTransaction tx) async {
      int made = 0;
      for (final String cid in contactIds) {
        final String id = DeterministicId.of(orgId, 'growth_task|$cid|${rule.key}|${_iso(today)}');
        if (await tx.getOptional(SuggestionsSql.taskExists, <Object?>[cid, rule.key, id]) != null) {
          continue;
        }
        await tx.insert(Tables.flowTasks, <String, Object?>{
          CommonCols.id: id,
          FlowTasksCols.contactId: cid,
          FlowTasksCols.kind: 'call',
          FlowTasksCols.status: 'open',
          FlowTasksCols.suggestionKey: rule.key,
          FlowTasksCols.dueAt: now,
        });
        made++;
      }
      return made;
    });
  }
}
