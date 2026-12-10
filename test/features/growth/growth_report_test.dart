import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/features/ad_cash/data/ad_cash_repo_impl.dart';
import 'package:synapse/features/ad_cash/data/local_ad_cash_datasource.dart';
import 'package:synapse/features/doctor_pay/data/doctor_pay_repo_impl.dart';
import 'package:synapse/features/doctor_pay/data/local_doctor_pay_datasource.dart';
import 'package:synapse/features/growth/data/dashboard_assembler.dart';
import 'package:synapse/features/growth/data/growth_remote.dart';
import 'package:synapse/features/growth/data/growth_repo_impl.dart';
import 'package:synapse/features/growth/data/local_dashboard_datasource.dart';
import 'package:synapse/features/growth/data/local_growth_datasource.dart';
import 'package:synapse/features/growth/data/local_suggestions_datasource.dart';
import 'package:synapse/features/growth/data/local_weekly_datasource.dart';
import 'package:synapse/features/growth/data/suggestions_repo_impl.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/entities/earned_row.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/domain/entities/flow_report_row.dart';
import 'package:synapse/features/growth/domain/entities/funnel_result.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/suggestion.dart';
import 'package:synapse/features/growth/domain/rules/attribution.dart';
import 'package:synapse/features/reports/data/local_reports_datasource.dart';
import 'package:synapse/features/reports/data/reports_repo_impl.dart';

import '../../helpers/test_database.dart';

/// T017 (specs/019 US1, SC-002, SC-004): the PC's "Synapse earned you" equals the hand-worked sheet
/// `specs/019-reports/fixtures/expected_growth.json` exactly, offline (the test database never connects), on a local
/// database holding 018's recorded sample account (its Insights files, as the pull saves them), the people of
/// `supabase/seed/ad_sample/sample_people.sql` and the flows, runs, bookings and money of
/// `supabase/seed/growth_sample/sample_flows.sql`, read from the seed files themselves. Since the start is the
/// server's prepared months (made here from the PC's own months) plus this PC's month.
void main() {
  final Map<String, Object?> sheet =
      jsonDecode(File('specs/019-reports/fixtures/expected_growth.json').readAsStringSync())
          as Map<String, Object?>;
  final Map<String, Object?> earned = sheet['earned']! as Map<String, Object?>;

  late TestDatabase t;
  late GrowthRepoImpl repo;

  setUpAll(() async {
    t = await TestDatabase.open();
    // 2026-11-25 12:00 in Cairo, the sheet's clock.
    t.clock.current = DateTime.utc(2026, 11, 25, 10);
    await _loadSample(t.db);
    final LocalGrowthDatasource growth = LocalGrowthDatasource(db: t.db, clock: t.clock);
    final AdCashRepoImpl adCash = AdCashRepoImpl(
      local: LocalAdCashDatasource(db: t.db, clock: t.clock),
    );
    repo = GrowthRepoImpl(
      local: growth,
      remote: const _Offline(),
      identity: const TemporaryIdentity(),
      adCash: adCash,
      dashboard: DashboardAssembler(
        local: LocalDashboardDatasource(db: t.db),
        growth: growth,
        adCash: adCash,
        reports: ReportsRepoImpl(
          local: LocalReportsDatasource(
            db: t.db,
            pay: DoctorPayRepoImpl(
              local: LocalDoctorPayDatasource(
                db: t.db,
                identity: const TemporaryIdentity(),
                clock: t.clock,
              ),
            ),
            settings: LocalDeviceSettingsDatasource(db: t.db),
          ),
        ),
        online: (GrowthPeriod p, String? b) => throw const SocketException('offline'),
      ),
    );
  });
  tearDownAll(() => t.dispose());

  Future<EarnedCard> card(DateTime from, DateTime to) async =>
      (await repo.watchEarned(GrowthPeriod(from: from, to: to)).first).fold(
        (Failure f) => throw StateError('$f'),
        (EarnedCard c) => c,
      );

  for (final (String key, DateTime from, DateTime to) in <(String, DateTime, DateTime)>[
    ('october', DateTime(2026, 10), DateTime(2026, 10, 31)),
    ('november_to_25', DateTime(2026, 11), DateTime(2026, 11, 25)),
    ('week_2026_11_07', DateTime(2026, 11, 7), DateTime(2026, 11, 13)),
    ('week_2026_10_31', DateTime(2026, 10, 31), DateTime(2026, 11, 6)),
  ]) {
    test(
      '$key equals the sheet: parts, people, still counting, spend, message cost, after spend',
      () async {
        final EarnedCard c = await card(from, to);
        expect(_sheet(c.period), _expected(earned[key]! as Map<String, Object?>));
      },
    );
  }

  test(
    'since the start, all on this PC before the server prepared any month, equals the sheet',
    () async {
      final EarnedCard c = await card(DateTime(2026, 11), DateTime(2026, 11, 25));
      expect(c.sinceStartFromPc, DateTime(2026, 9));
      expect(_sheet(c.sinceStart!), _expected(earned['since_start']! as Map<String, Object?>));
    },
  );

  test('since the start = the server\'s months (September, October) + this PC\'s November', () async {
    final EarnedCard oct = await card(DateTime(2026, 10), DateTime(2026, 10, 31));
    // September is beyond this PC's 80 days (R6): offline it needs the internet; the server prepared it at zero.
    expect(
      (await repo
              .watchEarned(GrowthPeriod(from: DateTime(2026, 9), to: DateTime(2026, 9, 30)))
              .first)
          .fold((Failure f) => f, (_) => null),
      const NeedsInternetFailure(),
    );
    await _prepareMonth(t.db, DateTime(2026, 9), EarnedSummary.empty);
    await _prepareMonth(t.db, DateTime(2026, 10), oct.period);
    final EarnedCard c = await card(DateTime(2026, 11), DateTime(2026, 11, 25));
    expect(c.sinceStartFromPc, DateTime(2026, 11));
    expect(_sheet(c.sinceStart!), _expected(earned['since_start']! as Map<String, Object?>));
    final List<EarnedMonth> months = (await repo.watchEarnedMonths().first).getOrElse(
      () => <EarnedMonth>[],
    );
    expect(
      <Object?>[
        for (final EarnedMonth m in months)
          '${m.month.month}:${m.fromServer}:${m.summary.totalMinor}',
      ],
      <Object?>['9:true:0', '10:true:3000000', '11:false:200000'],
    );
  });

  test('the people of October with their sources and "also" (Q4, Q5)', () async {
    final List<EarnedPerson> people = (await repo.earnedPeople(
      GrowthPeriod(from: DateTime(2026, 10), to: DateTime(2026, 10, 31)),
    )).getOrElse(() => <EarnedPerson>[]);
    EarnedPerson of(String id) => people.singleWhere((EarnedPerson p) => p.contactId == id);
    String row(EarnedRow r) =>
        '${r.kind}:${r.amountMinor}:${r.part!.key}:${r.source!.nameEn}${r.also.isEmpty ? '' : ':${r.also.map((EarnedSource s) => s.nameEn).join('+')}'}';
    expect(
      of('P02').rows.map(row).join(' '),
      'deposit:50000:ads:First visit offer:Sample 72-hour race payment:150000:ads:First visit offer:Sample 72-hour race',
    );
    expect(
      of('E02').rows.map(row).join(' '),
      'payment:120000:brought_back:Sample crown after root canal:Sample 6-month recall',
    );
    expect(of('E02').name, 'Sample person E02');
    expect(people.map((EarnedPerson p) => p.contactId), isNot(contains('E08')));
    expect(people.map((EarnedPerson p) => p.contactId), isNot(contains('R01')));
  });

  // T023 (US2): October's tiles on this PC, offline, equal the sheet and the server's growth_report (pgTAP 2.1–2.6).
  Future<DashboardTiles> tiles(DateTime from, DateTime to) async =>
      (await repo.watchDashboard(GrowthPeriod(from: from, to: to), money: true).first).fold(
        (Failure f) => throw StateError('$f'),
        (DashboardTiles d) => d,
      );
  String tb(TileValue v) => '${v.current ?? 'n'}/${v.previous ?? 'n'}';
  String sheetTb(Object? m) {
    final Map<String, Object?> v = m! as Map<String, Object?>;
    return '${v['this']}/${v['before']}';
  }

  test(
    'October\'s tiles equal the sheet (leads by source, bookings, arrivals, revenue, spend, ROAS, recall)',
    () async {
      final Map<String, Object?> d = sheet['dashboard']! as Map<String, Object?>;
      final Map<String, Object?> leads = d['leads']! as Map<String, Object?>;
      final Map<String, Object?> book = d['bookings']! as Map<String, Object?>;
      final Map<String, Object?> arr = d['arrivals']! as Map<String, Object?>;
      final DashboardTiles x = await tiles(DateTime(2026, 10), DateTime(2026, 10, 31));
      expect(
        <Object?>[
          tb(x.leads),
          x.leadsBySource[LeadSource.ad],
          x.leadsBySource[LeadSource.post],
          x.leadsBySource[LeadSource.direct],
          x.leadsBySource[LeadSource.unknown],
          tb(x.bookings),
          x.bookingsNew,
          x.bookingsExisting,
          x.bookingsCancelled,
          tb(x.arrivals),
          x.arrivalsNew,
          x.arrivalsExisting,
          tb(x.revenueMinor),
          x.spendMinor!.current,
          x.roasX1000!.current,
          tb(x.recallNotBooked),
          x.plannedMinor,
          x.plannedWithoutItem,
        ],
        <Object?>[
          sheetTb(leads['total']),
          leads['from_ad'],
          leads['boosted_post'],
          leads['direct'],
          leads['unknown'],
          sheetTb(book['total']),
          book['new'],
          book['existing'],
          book['cancelled'],
          sheetTb(arr['total']),
          arr['new'],
          arr['existing'],
          sheetTb(d['revenue_minor']),
          (d['spend_minor']! as Map<String, Object?>)['this'],
          d['roas_x1000'],
          sheetTb((d['recall_not_booked']! as Map<String, Object?>)['total']),
          (d['pending_money']! as Map<String, Object?>)['planned_minor'],
          (d['pending_money']! as Map<String, Object?>)['planned_without_item'],
        ],
      );
      // Offline, October's reply times are beyond this PC's 30 days of messages: a dash, never a zero (FR-021).
      expect(x.lateShare.dash, TileDash.needsInternet);
      expect(x.waitingNow, 0);
    },
  );

  test('the week of 2026-11-07 against the week before (the weekly report\'s figures)', () async {
    final Map<String, Object?> w = sheet['weekly_2026_11_07']! as Map<String, Object?>;
    final DashboardTiles x = await tiles(DateTime(2026, 11, 7), DateTime(2026, 11, 13));
    expect(
      <String>[
        tb(x.leads),
        tb(x.bookings),
        tb(x.arrivals),
        tb(x.revenueMinor),
        tb(x.recallNotBooked),
      ],
      <String>[
        sheetTb(w['leads']),
        sheetTb(w['bookings']),
        sheetTb(w['arrivals']),
        sheetTb(w['revenue_minor']),
        '5/5',
      ],
    );
  });

  test('a member without reports.money_ads gets no spend or ROAS (never computed)', () async {
    final DashboardTiles x =
        (await repo
                .watchDashboard(
                  GrowthPeriod(from: DateTime(2026, 10), to: DateTime(2026, 10, 31)),
                  money: false,
                )
                .first)
            .getOrElse(() => throw StateError('no tiles'));
    expect(x.spendMinor, isNull);
    expect(x.roasX1000, isNull);
  });

  // T026 (US3): October's funnel on this PC equals the sheet for every source (pgTAP 2.9–2.11).
  final Map<String, Object?> funnel = sheet['funnel_october']! as Map<String, Object?>;
  for (final (String key, LeadSource? source) in <(String, LeadSource?)>[
    ('all', null),
    ('ad', LeadSource.ad),
    ('direct', LeadSource.direct),
    ('post', LeadSource.post),
  ]) {
    test(
      'October\'s funnel ($key) equals the sheet: steps, skipped, shares, median, loss and its people',
      () async {
        final FunnelResult f =
            (await repo
                    .watchFunnel(
                      GrowthPeriod(from: DateTime(2026, 10), to: DateTime(2026, 10, 31)),
                      FunnelFilter(source: source),
                    )
                    .first)
                .getOrElse(() => throw StateError('no funnel'));
        final Map<String, Object?> e = funnel[key]! as Map<String, Object?>;
        expect(
          <String, Object?>{
            'counts': <String, int>{
              for (final FunnelStep s in FunnelStep.values) s.name: f.count(s),
            },
            'skipped': <String, int>{
              for (final FunnelStep s in FunnelStep.values) s.name: f.skipped[s] ?? 0,
            },
            'overall_permille': <String, int?>{
              for (final FunnelStep s in FunnelStep.values) s.name: f.overallPermille(s),
            },
            'median_minutes_to_booking': f.medianMinutesToBooking,
            'loss': <String, int>{
              for (final MapEntry<LossReason, int> l in f.loss.entries) l.key.key: l.value,
            },
            'loss_people': <String, List<String>>{
              for (final MapEntry<LossReason, List<String>> l in f.lossPeople.entries)
                l.key.key: l.value,
            },
          },
          <String, Object?>{
            'counts': e['counts'],
            'skipped': e['skipped'],
            'overall_permille': e['overall_permille'],
            'median_minutes_to_booking': e['median_minutes_to_booking'],
            'loss': e['loss'],
            'loss_people': e['loss_people'],
          },
        );
      },
    );
  }

  test('a campaign keeps the people whose first ad is in it (New patients: 17 leads)', () async {
    final FunnelResult f =
        (await repo
                .watchFunnel(
                  GrowthPeriod(from: DateTime(2026, 10), to: DateTime(2026, 10, 31)),
                  const FunnelFilter(campaignId: '120000000000001'),
                )
                .first)
            .getOrElse(() => throw StateError('no funnel'));
    expect(f.count(FunnelStep.lead), 17);
  });

  // T029: October's flows page on this PC equals the sheet (per flow, per group, brought back, the warnings).
  test("October's flows and messages equal the sheet, offline", () async {
    final Map<String, Object?> fx = sheet['flows_october']! as Map<String, Object?>;
    final FlowsReport r =
        (await repo
                .watchFlowsReport(
                  GrowthPeriod(from: DateTime(2026, 10), to: DateTime(2026, 10, 31)),
                  money: true,
                )
                .first)
            .fold((f) => throw StateError('no flows page: $f'), (x) => x);
    String line(FlowReportRow f) => <Object?>[
      f.group.code,
      f.entered,
      f.sent,
      f.delivered,
      f.read,
      f.replied,
      f.stopped,
      f.bookedAfter,
      f.arrivedAfter,
      f.paidAfterMinor,
      f.costUsdMicro,
    ].join(',');
    String want(Map<String, Object?> e) => <Object?>[
      e['group'],
      e['runs_entered'],
      e['sent'],
      e['delivered'],
      e['read'],
      e['replied'],
      e['stopped'],
      e['booked_after'],
      e['arrived_after'],
      e['paid_after_minor'],
      e['cost_usd_micro'],
    ].join(',');
    final Map<String, Object?> perFlow = fx['per_flow']! as Map<String, Object?>;
    expect(
      <String, String>{for (final FlowReportRow f in r.flows) f.key: line(f)},
      <String, String>{
        for (final MapEntry<String, Object?> e in perFlow.entries)
          e.key: want(e.value! as Map<String, Object?>),
      },
    );
    final Map<String, Object?> perGroup = fx['per_group']! as Map<String, Object?>;
    for (final MapEntry<String, Object?> g in perGroup.entries) {
      final Map<String, Object?> e = g.value! as Map<String, Object?>;
      final FlowReportRow t = r.groups[ReportGroup.fromCode(g.key)]!;
      expect(
        <Object?>[
          t.entered,
          t.sent,
          t.read,
          t.replied,
          t.stopped,
          t.bookedAfter,
          t.paidAfterMinor,
          t.costUsdMicro,
        ],
        <Object?>[
          e['runs_entered'],
          e['sent'],
          e['read'],
          e['replied'],
          e['stopped'],
          e['booked_after'],
          e['paid_after_minor'],
          e['cost_usd_micro'],
        ],
        reason: g.key,
      );
    }
    final Map<String, Object?> b = fx['brought_back_line']! as Map<String, Object?>;
    expect(
      <Object?>[r.broughtBack.people, r.broughtBack.sinceStart, r.broughtBack.amountMinor],
      <Object?>[b['people_month'], b['people_since_start'], b['amount_minor_money_ads_only']],
    );
    final Map<String, Object?> warn = fx['message_warnings']! as Map<String, Object?>;
    expect(
      <String, List<String>>{
        for (final MessageReportRow m in r.messages)
          m.flowKey: <String>[for (final MessageWarning w in m.warnings) w.code],
      },
      <String, List<String>>{
        for (final MapEntry<String, Object?> e in warn.entries)
          e.key: <String>[for (final Object? w in e.value! as List<Object?>) w! as String],
      },
    );
  });

  test(
    'without reports.money_ads the flows page has no message cost and no brought-back amount',
    () async {
      final FlowsReport r =
          (await repo
                  .watchFlowsReport(
                    GrowthPeriod(from: DateTime(2026, 10), to: DateTime(2026, 10, 31)),
                    money: false,
                  )
                  .first)
              .fold((f) => throw StateError('no flows page: $f'), (x) => x);
      expect(
        r.flows.every((FlowReportRow f) => f.costUsdMicro == null && f.costMinor == null),
        isTrue,
      );
      expect(r.broughtBack.amountMinor, isNull);
      expect(r.broughtBack.people, 3);
    },
  );

  // T037: the sample's suggestions on this PC as of the sheet's clock equal the server's growth_suggestions for the
  // same day (pgTAP 3.42 with no mark: recall not booked, E03-E07, 5 x 121,000), then the call tasks (Q21).
  test(
    "the sample's suggestions on this PC equal the server's; call tasks once per person",
    () async {
      final LocalGrowthDatasource growth = LocalGrowthDatasource(db: t.db, clock: t.clock);
      final SuggestionsRepoImpl s = SuggestionsRepoImpl(
        local: LocalSuggestionsDatasource(db: t.db, growth: growth),
        weekly: LocalWeeklyDatasource(db: t.db),
        identity: const TemporaryIdentity(),
      );
      String line(List<Suggestion> l) => l
          .map(
            (Suggestion x) =>
                '${x.rule.key}:${x.count}:${x.moneyAtStakeMinor}:${x.estimate}:${x.button.code}',
          )
          .join(',');
      final List<Suggestion> now = (await s.suggestionsNow(
        money: true,
      )).getOrElse(() => <Suggestion>[]);
      expect(line(now), 'recall_not_booked:5:605000:true:make_call_tasks');
      expect((sheet['suggestions_2026_11_25']! as List<Object?>).cast<String>(), <String>[
        line(now),
      ]);
      expect(
        (await s.makeCallTasks(SuggestionRule.recallNotBooked, money: true)).getOrElse(() => -1),
        5,
      );
      // The people with an open task are not suggested again, and a second press makes nothing.
      expect(
        line((await s.watchSuggestions(money: true).first).getOrElse(() => <Suggestion>[])),
        '',
      );
      expect(
        (await s.makeCallTasks(SuggestionRule.recallNotBooked, money: true)).getOrElse(() => -1),
        0,
      );
      final List<DbRow> tasks = await t.db.getAll(
        "SELECT DISTINCT contact_id FROM flow_tasks WHERE suggestion_key = 'recall_not_booked' AND status = 'open'",
      );
      expect(tasks, hasLength(5));
    },
  );

  group('rules', () {
    final DateTime at = DateTime.utc(2026, 10, 10, 12);
    EarnedRunFact run(
      String id,
      DateTime entered, {
      String group = 'bring_back',
      bool back = true,
    }) => EarnedRunFact(
      runId: id,
      flowId: 'f$id',
      nameEn: 'Flow $id',
      nameAr: 'Flow $id',
      reportGroup: group,
      enteredAt: entered,
      reached: true,
      broughtBack: back,
    );

    test(
      'the latest entry wins; equal entries go to the smaller run id; the others are "also"',
      () {
        final (EarnedPart?, EarnedSource?, List<EarnedSource>) a = GrowthAttribution.attribute(
          EarnedBaseFact(
            paymentId: 'p',
            contactId: 'c',
            paidAt: at,
            anchor: at,
            runs: <EarnedRunFact>[
              run('b', DateTime.utc(2026, 10, 2)),
              run('a', DateTime.utc(2026, 10, 2)),
              run('c', DateTime.utc(2026, 9, 1), back: false),
            ],
          ),
          adWindowDays: 90,
          flowWindowDays: 120,
        );
        expect(a.$1, EarnedPart.broughtBack);
        expect(a.$2!.ref, 'fa');
        expect(a.$3.map((EarnedSource s) => s.ref), <String>['fb', 'fc']);
      },
    );

    test('a test number, a care flow and a booking made before entry never count', () {
      EarnedPart? part(EarnedBaseFact b) =>
          GrowthAttribution.attribute(b, adWindowDays: 90, flowWindowDays: 120).$1;
      expect(
        part(
          EarnedBaseFact(
            paymentId: 'p',
            contactId: 'c',
            paidAt: at,
            anchor: at,
            testPerson: true,
            runs: <EarnedRunFact>[run('a', DateTime.utc(2026, 10))],
          ),
        ),
        isNull,
      );
      expect(
        part(
          EarnedBaseFact(
            paymentId: 'p',
            contactId: 'c',
            paidAt: at,
            anchor: at,
            runs: <EarnedRunFact>[run('a', DateTime.utc(2026, 10), group: 'care')],
          ),
        ),
        isNull,
      );
      expect(
        part(
          EarnedBaseFact(
            paymentId: 'p',
            contactId: 'c',
            paidAt: at,
            anchor: DateTime.utc(2026, 9, 30),
            runs: <EarnedRunFact>[run('a', DateTime.utc(2026, 10))],
          ),
        ),
        isNull,
      );
    });

    test('message cost: half away from zero, last month\'s rate, or missing', () {
      expect(GrowthAttribution.usdMicroToMinor(6000000, 50000000), 30000);
      expect(GrowthAttribution.usdMicroToMinor(1, 50000000), 0);
      expect(GrowthAttribution.usdMicroToMinor(100, 50000000), 1);
      expect(GrowthAttribution.usdMicroToMinor(-100, 50000000), -1);
    });
  });
}

class _Offline implements GrowthRemote {
  const _Offline();

  @override
  Future<Map<String, dynamic>> earned({
    required String memberId,
    required String orgId,
    required DateTime from,
    required DateTime to,
    String? branchId,
    bool withPeople = false,
  }) => throw const SocketException('offline');

  @override
  Future<Map<String, dynamic>> report({
    required String memberId,
    required String orgId,
    required DateTime from,
    required DateTime to,
    required List<String> sections,
    String? branchId,
  }) => throw const SocketException('offline');
}

/// The summary in the sheet's shape.
Map<String, Object?> _sheet(EarnedSummary s) => <String, Object?>{
  for (final EarnedPart p in EarnedPart.values)
    p.key: <String, Object?>{
      'amount_minor': s.part(p).amountMinor,
      'people': s.part(p).people,
      'still_counting': s.part(p).stillCounting,
      'people_keys':
          (s.nets[p] ?? const <String, int>{}).entries
              .where((MapEntry<String, int> e) => e.value > 0)
              .map((MapEntry<String, int> e) => e.key)
              .toList()
            ..sort(),
    },
  'total': <String, Object?>{'amount_minor': s.totalMinor, 'people': s.totalPeople},
  'spend_ads_minor': s.spendAdsMinor,
  'message_usd_micro': s.messageUsdMicro,
  'message_cost_minor': s.messageCostMinor,
  'after_spend_minor': s.afterSpendMinor,
};

Map<String, Object?> _expected(Map<String, Object?> e) => <String, Object?>{
  for (final EarnedPart p in EarnedPart.values)
    p.key: <String, Object?>{
      ...(e[p.key]! as Map<String, Object?>),
      'people_keys': List<Object?>.of(
        (e[p.key]! as Map<String, Object?>)['people_keys']! as List<Object?>,
      )..sort((Object? a, Object? b) => '$a'.compareTo('$b')),
    },
  'total': e['total'],
  'spend_ads_minor': e['spend_ads_minor'],
  'message_usd_micro': e['message_usd_micro'],
  'message_cost_minor': e['message_cost_minor'],
  'after_spend_minor': e['after_spend_minor'],
};

/// The server's prepared month rows, as `growth_prepare_months` writes them.
Future<void> _prepareMonth(AppDatabase db, DateTime month, EarnedSummary s) async {
  final String m = '${month.year}-${month.month.toString().padLeft(2, '0')}-01';
  await db.writeTransaction((DbTransaction tx) async {
    Future<void> put(
      String part,
      int? amount,
      int? people,
      Map<String, Object?> details,
    ) => tx.executeLocal(
      "INSERT INTO growth_months (id, month, kind, part, amount_minor, people, details) VALUES (?, ?, 'earned', ?, ?, ?, ?)",
      <Object?>['$m|$part', m, part, amount, people, jsonEncode(details)],
    );
    for (final EarnedPart p in EarnedPart.values) {
      await put(p.key, s.part(p).amountMinor, s.part(p).people, <String, Object?>{
        'from': m,
        'by_person': s.nets[p],
      });
    }
    await put('spend_ads', s.spendAdsMinor, null, <String, Object?>{'from': m});
    await put('spend_messages', s.messageCostMinor, null, <String, Object?>{
      'from': m,
      'usd_micro': s.messageUsdMicro,
      'rate': switch (s.messageRate) {
        MessageRate.ofTheMonth => 'month',
        MessageRate.lastMonth => 'last_month',
        MessageRate.missing => 'missing',
        MessageRate.none => 'none',
      },
    });
  });
}

String _ts(String pg) {
  // '2026-10-02 10:00+00' → '2026-10-02 10:00:00Z' (as PowerSync stores a timestamptz).
  final RegExpMatch m = RegExp(r'^(\d{4}-\d{2}-\d{2}) (\d{2}:\d{2})').firstMatch(pg)!;
  return '${m[1]} ${m[2]}:00Z';
}

/// The tuples of `insert into <table> values (...), (...);` blocks of a seed file, quotes respected.
List<List<Object?>> _tuples(String seed, String table) {
  final String text = seed
      .split('\n')
      .where((String l) => !l.trimLeft().startsWith('--'))
      .join('\n');
  final List<List<Object?>> out = <List<Object?>>[];
  for (final RegExpMatch b in RegExp(
    'insert into $table values(.*?);',
    dotAll: true,
  ).allMatches(text)) {
    final String s = b[1]!;
    int depth = 0;
    bool quoted = false;
    final StringBuffer cell = StringBuffer();
    List<Object?> row = <Object?>[];
    Object? value(String raw) {
      final String v = raw.trim();
      if (v.startsWith("'")) {
        return v.substring(1, v.length - 1).replaceAll("''", "'");
      }
      if (v == 'null') {
        return null;
      }
      if (v == 'true' || v == 'false') {
        return v == 'true';
      }
      return int.parse(v);
    }

    for (int i = 0; i < s.length; i++) {
      final String ch = s[i];
      if (quoted) {
        cell.write(ch);
        if (ch == "'") {
          if (i + 1 < s.length && s[i + 1] == "'") {
            cell.write("'");
            i++;
          } else {
            quoted = false;
          }
        }
      } else if (ch == "'") {
        quoted = true;
        cell.write(ch);
      } else if (ch == '(') {
        depth++;
        if (depth == 1) {
          row = <Object?>[];
          cell.clear();
        }
      } else if (ch == ')') {
        depth--;
        if (depth == 0) {
          row.add(value(cell.toString()));
          out.add(row);
          cell.clear();
        }
      } else if (ch == ',' && depth == 1) {
        row.add(value(cell.toString()));
        cell.clear();
      } else if (depth >= 1) {
        cell.write(ch);
      }
    }
  }
  return out;
}

Future<void> _loadSample(AppDatabase db) async {
  const String dir = 'supabase/functions/_shared/fixtures/meta_ads_sample';
  final List<Map<String, Object?>> insights = <Map<String, Object?>>[
    for (final String v in <String>['p1', 'p2', 'p3'])
      for (final Object? r
          in (jsonDecode(File('$dir/insights_base_$v.json').readAsStringSync())
                  as Map<String, Object?>)['data']!
              as List<Object?>)
        r! as Map<String, Object?>,
  ];
  final String ads = File('supabase/seed/ad_sample/sample_people.sql').readAsStringSync();
  final String flows = File('supabase/seed/growth_sample/sample_flows.sql').readAsStringSync();
  await db.writeTransaction((DbTransaction tx) async {
    Future<void> run(String sql, [List<Object?> args = const <Object?>[]]) =>
        tx.executeLocal(sql, args);
    await run(
      "INSERT INTO organizations (id, name, currency, timezone) VALUES ('org', 'Sample', 'EGP', 'Africa/Cairo')",
    );
    await run(
      "INSERT INTO ad_settings (id, mode, state, spend_updated_at) VALUES ('s', 'sample', 'connected', '2026-11-25 01:20:00Z')",
    );
    await run(
      "INSERT INTO ad_accounts (id, meta_account_id, name, currency, timezone_name, state, is_sample) VALUES "
      "('acc', '000000000000001', 'Sample clinic ads', 'EGP', 'Africa/Cairo', 'connected', 1)",
    );
    final Set<String> objects = <String>{};
    for (final Map<String, Object?> r in insights) {
      for (final (String level, String id, String? parent, String name)
          in <(String, String, String?, String)>[
            ('campaign', r['campaign_id']! as String, null, r['campaign_name']! as String),
            (
              'adset',
              r['adset_id']! as String,
              r['campaign_id']! as String,
              r['adset_name']! as String,
            ),
            ('ad', r['ad_id']! as String, r['adset_id']! as String, r['ad_name']! as String),
          ]) {
        if (objects.add('$level:$id')) {
          await run(
            "INSERT INTO ad_objects (id, account_id, level, meta_id, parent_meta_id, name) VALUES (?, 'acc', ?, ?, ?, ?)",
            <Object?>['$level:$id', level, id, parent, name],
          );
        }
      }
      final List<String> spend = (r['spend']! as String).split('.');
      await run(
        "INSERT INTO ad_spend_days (id, account_id, ad_meta_id, adset_meta_id, campaign_meta_id, day, spend_minor) "
        "VALUES (?, 'acc', ?, ?, ?, ?, ?)",
        <Object?>[
          '${r['ad_id']}|${r['date_start']}',
          r['ad_id'],
          r['adset_id'],
          r['campaign_id'],
          r['date_start'],
          int.parse(spend[0]) * 100 + int.parse(spend.length > 1 ? spend[1].padRight(2, '0') : '0'),
        ],
      );
    }

    // 018's people, as sample_people.sql writes them (a payment has its invoice on the booking).
    for (final List<Object?> p in _tuples(ads, 'ad_sample_people')) {
      final String key = p[0]! as String;
      final String kind = p[2]! as String;
      final String touched = _ts(p[6]! as String);
      final String created = p[9] == null ? touched : _ts(p[9]! as String);
      await run(
        'INSERT INTO contacts (id, code, full_name, phone_e164, source, lifecycle, created_at, first_touch_id) '
        "VALUES (?, ?, ?, ?, ?, 'lead', ?, ?)",
        <Object?>[
          key,
          'ADS-$key',
          'Sample person $key',
          '+2010000180${(p[1]! as int).toString().padLeft(2, '0')}',
          kind == 'unknown' ? 'walk_in' : 'whatsapp',
          created,
          p[3] == null ? null : 't|$key',
        ],
      );
      if (kind != 'unknown') {
        await run(
          'INSERT INTO ad_touches (id, contact_id, ad_id, source_type, headline, touched_at) VALUES (?, ?, ?, ?, ?, ?)',
          <Object?>['t|$key', key, p[3], p[4], p[5], touched],
        );
      }
      if (p[7] != null) {
        await run(
          "INSERT INTO ad_touches (id, contact_id, ad_id, source_type, touched_at) VALUES (?, ?, ?, 'ad', ?)",
          <Object?>['t2|$key', key, p[7], _ts(p[8]! as String)],
        );
      }
      if (p[10] != null) {
        await run(
          'INSERT INTO appointments (id, contact_id, status, created_at) VALUES (?, ?, ?, ?)',
          <Object?>['a|$key', key, p[12] != null ? 'done' : p[11], '${p[10]} 11:00:00Z'],
        );
      }
      if (p[12] != null) {
        await run(
          "INSERT INTO queue_tickets (id, contact_id, status, arrived_at, created_at) VALUES (?, ?, 'done', ?, ?)",
          <Object?>['q|$key', key, '${p[12]} 09:00:00Z', '${p[12]} 09:00:00Z'],
        );
      }
    }
    for (final List<Object?> m in _tuples(ads, 'ad_sample_money')) {
      final String key = m[0]! as String;
      final String id = 'm|$key|${m[1]}';
      if (m[2] == 'payment') {
        await run(
          'INSERT INTO invoices (id, contact_id, appointment_id) VALUES (?, ?, ?)',
          <Object?>['i|$key|${m[1]}', key, 'a|$key'],
        );
      }
      await run(
        "INSERT INTO payments (id, contact_id, kind, amount_minor, currency, paid_at, invoice_id, reverses_payment_id) "
        "VALUES (?, ?, ?, ?, 'EGP', ?, ?, ?)",
        <Object?>[
          id,
          key,
          m[2],
          m[4],
          _ts(m[3]! as String),
          m[2] == 'payment' ? 'i|$key|${m[1]}' : null,
          m[5] == null ? null : 'm|$key|${m[5]}',
        ],
      );
    }

    // 019's growth sample: settings, the USD rate, the test number, flows, people, visits, runs, bookings, money.
    await run(
      "INSERT INTO growth_settings (id, start_date, week_start) VALUES ('gs', '2026-09-01', 6)",
    );
    await run(
      "INSERT INTO ad_fx_rates (id, month, from_currency, to_currency, rate_ppm) VALUES ('usd10', '2026-10-01', 'USD', 'EGP', 50000000)",
    );
    await run("INSERT INTO messaging_settings (id, test_numbers) VALUES ('ms', '+2010000190014')");
    for (final List<Object?> f in _tuples(flows, 'growth_sample_flows')) {
      await run(
        'INSERT INTO flows (id, key, name_en, name_ar, kind, report_group) VALUES (?, ?, ?, ?, ?, ?)',
        <Object?>[f[0], f[0], f[5], f[6], f[2], f[3]],
      );
    }
    for (final List<Object?> p in _tuples(flows, 'growth_sample_people')) {
      final String key = p[0]! as String;
      final String phone = '+20100001900${(p[1]! as int).toString().padLeft(2, '0')}';
      final String created = _ts((p[4] ?? p[3])! as String);
      await run(
        'INSERT INTO contacts (id, code, full_name, phone_e164, source, lifecycle, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
        <Object?>[
          key,
          'GRW-$key',
          'Sample person $key',
          phone,
          p[2] == 'existing' ? 'walk_in' : 'whatsapp',
          p[2] == 'existing' ? 'active' : 'lead',
          created,
        ],
      );
      if (p[3] != null) {
        await run('INSERT INTO ad_touches (id, contact_id, touched_at) VALUES (?, ?, ?)', <Object?>[
          't|$key',
          key,
          _ts(p[3]! as String),
        ]);
      }
      if (p[4] != null) {
        await run('INSERT INTO visits (id, contact_id, visited_at) VALUES (?, ?, ?)', <Object?>[
          'v|$key',
          key,
          _ts(p[4]! as String),
        ]);
      }
    }
    for (final List<Object?> r in _tuples(flows, 'growth_sample_runs')) {
      final String who = (r[0]! as String).split('|')[1];
      final String entered = _ts(r[2]! as String);
      await run(
        'INSERT INTO flow_runs (id, flow_id, contact_id, status, is_test, entered_at, ended_at, reached_at, report_group, '
        'in_reports) VALUES (?, ?, ?, ?, ?, ?, ?, ?, (SELECT report_group FROM flows WHERE id = ?), 1)',
        <Object?>[
          'r|$who|${r[1]}',
          r[1],
          who,
          r[3],
          r[6] == true ? 1 : 0,
          entered,
          r[4] == null ? null : _ts(r[4]! as String),
          r[5] == true ? entered : null,
          r[1],
        ],
      );
    }
    for (final List<Object?> b in _tuples(flows, 'growth_sample_books')) {
      final String id = 'a|${b[0]}|${b[1]}';
      await run(
        'INSERT INTO appointments (id, contact_id, status, created_at) VALUES (?, ?, ?, ?)',
        <Object?>[id, b[0], b[4] == true ? 'done' : 'booked', _ts(b[2]! as String)],
      );
      if (b[4] == true) {
        await run(
          "INSERT INTO queue_tickets (id, appointment_id, contact_id, status, arrived_at, created_at) VALUES (?, ?, ?, 'done', ?, ?)",
          <Object?>['q|${b[0]}|${b[1]}', id, b[0], '${b[3]} 09:00:00Z', '${b[3]} 09:00:00Z'],
        );
      }
    }
    for (final List<Object?> m in _tuples(flows, 'growth_sample_money')) {
      final String key = m[0]! as String;
      final String id = 'g|$key|${m[1]}';
      if (m[2] == 'payment') {
        await run(
          'INSERT INTO invoices (id, contact_id, visit_id, appointment_id) VALUES (?, ?, ?, ?)',
          <Object?>[
            'gi|$key|${m[1]}',
            key,
            m[5] == null ? 'v|$key' : null,
            m[5] == null ? null : 'a|$key|${m[5]}',
          ],
        );
      }
      await run(
        "INSERT INTO payments (id, contact_id, kind, amount_minor, currency, paid_at, invoice_id, reverses_payment_id) "
        "VALUES (?, ?, ?, ?, 'EGP', ?, ?, ?)",
        <Object?>[
          id,
          key,
          m[2],
          m[4],
          _ts(m[3]! as String),
          m[2] == 'payment' ? 'gi|$key|${m[1]}' : null,
          m[6] == null ? null : 'g|$key|${m[6]}',
        ],
      );
    }
    // The milestones and losses of the seed's step 7: talked P01–P20 (30 minutes after writing), Ready P01–P12
    // (45 minutes), L01 both; L03 asked to stop; four lost journeys (price ×2, later, one with only the old text).
    for (int i = 1; i <= 20; i++) {
      final String k = 'P${i.toString().padLeft(2, '0')}';
      await run(
        "UPDATE contacts SET talked_at = (SELECT strftime('%Y-%m-%d %H:%M:%SZ', touched_at, '+30 minutes') "
        "FROM ad_touches WHERE id = 't|' || contacts.id), ready_at = CASE WHEN ? <= 12 THEN "
        "(SELECT strftime('%Y-%m-%d %H:%M:%SZ', touched_at, '+45 minutes') FROM ad_touches WHERE id = 't|' || contacts.id) "
        'END WHERE id = ?',
        <Object?>[i, k],
      );
    }
    await run(
      "UPDATE contacts SET talked_at = '2026-11-08 10:20:00Z', ready_at = '2026-11-08 10:40:00Z' WHERE id = 'L01'",
    );
    await run(
      "INSERT INTO channel_identities (id, contact_id, channel, permission, permission_source) "
      "VALUES ('ci|L03', 'L03', 'whatsapp', 'withdrawn', 'stop')",
    );
    for (final (String k, String? code, String? note, String at)
        in <(String, String?, String?, String)>[
          ('P05', 'price', null, '2026-10-11 10:00:00Z'),
          ('P07', 'price', null, '2026-10-22 10:00:00Z'),
          ('P08', 'later', null, '2026-10-27 10:00:00Z'),
          ('P11', null, 'Said it is too expensive for now', '2026-10-16 10:00:00Z'),
        ]) {
      await run(
        "INSERT INTO opportunities (id, contact_id, subject_kind, stage, lost_reason, lost_reason_code, stage_at) "
        "VALUES (?, ?, 'free', 'lost', ?, ?, ?)",
        <Object?>['j|$k', k, note, code, at],
      );
    }
    for (final List<Object?> s in _tuples(flows, 'growth_sample_stats')) {
      await run(
        'INSERT INTO flow_step_stats (id, flow_id, step_id, day, entered, sent, delivered, read, replied, booked, '
        'stopped, cost_usd_micro) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        <Object?>[
          'st|${s[0]}|${s[1]}',
          s[0],
          'step|${s[0]}',
          s[1],
          s[2],
          s[2],
          s[3],
          s[4],
          s[5],
          s[6],
          s[7],
          s[8],
        ],
      );
    }
    // 017's "after the flow" money on the entry day's row of the first step, as the seed sets it.
    for (final DbRow r in await tx.getAll(
      "SELECT r.flow_id AS f, substr(datetime(r.entered_at, '+2 hours'), 1, 10) AS day, SUM(p.amount_minor) AS paid "
      'FROM flow_runs r JOIN payments p ON p.contact_id = r.contact_id '
      "AND p.kind IN ('payment', 'deposit', 'refund') AND julianday(p.paid_at) >= julianday(r.entered_at) "
      'AND julianday(p.paid_at) < julianday(r.entered_at) + 120 WHERE COALESCE(r.is_test, 0) = 0 GROUP BY 1, 2',
    )) {
      final String id = 'st|${r['f']}|${r['day']}';
      if (await tx.getOptional('SELECT id FROM flow_step_stats WHERE id = ?', <Object?>[id]) !=
          null) {
        await run('UPDATE flow_step_stats SET paid_minor = ? WHERE id = ?', <Object?>[
          r['paid'],
          id,
        ]);
      } else {
        await run(
          'INSERT INTO flow_step_stats (id, flow_id, step_id, day, paid_minor) VALUES (?, ?, ?, ?, ?)',
          <Object?>[id, r['f'], 'step|${r['f']}', r['day'], r['paid']],
        );
      }
    }
  });
}
