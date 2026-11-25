import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/ad_cash/data/local_ad_cash_datasource.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_person_row.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/rules/figures.dart';

import '../../helpers/test_database.dart';

/// T027 (specs/018 US3, SC-002, SC-010, research R22–R23): the PC's report equals the hand-worked expected sheet
/// `specs/018-ad-to-cash/fixtures/expected_report.json` exactly, offline, on a real local database holding the
/// recorded sample account (its Insights files, as the pull saves them) and the people of
/// `supabase/seed/ad_sample/sample_people.sql` (read from the seed file itself, as 016 and the clinic write them).
/// Then trial T5: 20,000 people, 200 ads and 12 months worked out in under 2 seconds.
void main() {
  const String sample = 'supabase/functions/_shared/fixtures/meta_ads_sample';
  final Map<String, Object?> expected =
      jsonDecode(File('specs/018-ad-to-cash/fixtures/expected_report.json').readAsStringSync())
          as Map<String, Object?>;
  final AdReportFilter october = AdReportFilter(
    from: DateTime(2026, 10),
    to: DateTime(2026, 10, 31),
  );

  group('the sample month equals the expected sheet', () {
    late TestDatabase t;
    late LocalAdCashDatasource ds;

    setUpAll(() async {
      t = await TestDatabase.open();
      t.clock.current = DateTime.utc(2026, 11, 25, 9);
      ds = LocalAdCashDatasource(db: t.db, clock: t.clock);
      await _loadSample(t.db, sample);
    });
    tearDownAll(() => t.dispose());

    for (final (String mode, bool returning) in <(String, bool)>[
      ('new_only', false),
      ('with_returning', true),
    ]) {
      test('$mode: every figure, dash, mark and person', () async {
        // No connection is ever opened: the test database is local only, so this is also the offline check.
        final AdReport r = await ds.report(october.copyWith(withReturning: returning));
        expect(_sheet(r), _normalised(expected[mode]! as Map<String, Object?>));
      });
    }

    test('the same figures arrive through the live query', () async {
      final AdReport once = await ds.report(october);
      expect(await ds.watchReport(october).first, once);
    });

    test('the connection: sample, EGP, the clinic zone', () async {
      final c = await ds.connection();
      expect(
        <Object?>[c.isConnected, c.isSample, c.otherZone, c.clinicCurrency],
        <Object?>[true, true, null, 'EGP'],
      );
    });
  });

  group('rules', () {
    test('half away from zero, without floating point', () {
      expect(AdFiguresRules.roundDiv(5, 2), 3);
      expect(AdFiguresRules.roundDiv(-5, 2), -3);
      expect(AdFiguresRules.roundDiv(1348550, 32), 42142);
      expect(AdFiguresRules.convert(310000, 50100000), 15531000);
      expect(AdFiguresRules.convert(1, 500000), 1);
    });

    test('another currency: last month\'s rate, or a dash with "no rate"', () {
      AdReport build(List<AdRateFact> rates) => AdFiguresRules.build(
        AdReportInput(
          filter: october,
          today: DateTime(2026, 11, 25),
          clinicCurrency: 'EGP',
          accountCurrencies: const <String>['USD'],
          objects: const <AdObjectFact>[
            AdObjectFact(level: AdLevel.campaign, metaId: '1', name: 'C'),
            AdObjectFact(level: AdLevel.adset, metaId: '2', parentMetaId: '1', name: 'S'),
            AdObjectFact(level: AdLevel.ad, metaId: '3', parentMetaId: '2', name: 'A'),
          ],
          spend: <AdSpendFact>[
            AdSpendFact(adId: '3', month: DateTime(2026, 10), currency: 'USD', spendMinor: 10000),
          ],
          people: <AdPersonFact>[
            AdPersonFact(
              contactId: 'p',
              name: 'P',
              bucket: 'ad',
              adId: '3',
              firstTouch: DateTime(2026, 10, 2),
              booked: true,
              paid90Minor: 1000000,
              paidTotalMinor: 1000000,
            ),
          ],
          rates: rates,
        ),
      );
      final AdReport none = build(const <AdRateFact>[]);
      expect(none.account.roasX1000, isNull);
      expect(none.account.dashes['roas_x1000'], AdDash.noRate);
      expect(none.accountCurrency, 'USD');
      final AdReport sept = build(<AdRateFact>[
        AdRateFact(
          month: DateTime(2026, 9),
          fromCurrency: 'USD',
          toCurrency: 'EGP',
          ratePpm: 50000000,
        ),
      ]);
      expect(sept.campaigns.single.lastMonthRate, isTrue);
      expect(sept.account.spendClinicMinor, 500000);
      expect(sept.account.costPerLeadMinor, 500000);
      expect(sept.account.roasX1000, 2000);
      expect(sept.rates.single.isLastMonth, isTrue);
    });
  });

  group('trial T5: a busy clinic', () {
    late TestDatabase t;
    late LocalAdCashDatasource ds;

    setUpAll(() async {
      t = await TestDatabase.open();
      t.clock.current = DateTime.utc(2026, 11, 25, 9);
      ds = LocalAdCashDatasource(db: t.db, clock: t.clock);
      await _loadBusy(t.db);
    });
    tearDownAll(() => t.dispose());

    test('20,000 people, 200 ads, 12 months of spend, 60,000 payments in under 2 s', () async {
      final AdReportFilter year = AdReportFilter(
        from: DateTime(2025, 11),
        to: DateTime(2026, 10, 31),
      );
      await ds.report(year); // warm the page cache, as a PC that has the report open
      final Stopwatch w = Stopwatch()..start();
      final AdReport r = await ds.report(year);
      w.stop();
      // ignore: avoid_print
      print('T5: ${w.elapsedMilliseconds} ms for ${r.newPeople} people');
      expect(r.campaigns, hasLength(10));
      expect(r.account.leads, 20000);
      expect(r.account.spendMinor, 365 * 200 * 1000);
      expect(w.elapsed, lessThan(const Duration(seconds: 2)));
    });
  });
}

String _ts(String pg) {
  // '2026-10-02 10:00+00' → '2026-10-02 10:00:00Z' (as PowerSync stores a timestamptz).
  final RegExpMatch m = RegExp(r'^(\d{4}-\d{2}-\d{2}) (\d{2}:\d{2})').firstMatch(pg)!;
  return '${m[1]} ${m[2]}:00Z';
}

List<Object?> _values(String line) => <Object?>[
  for (final RegExpMatch m in RegExp(
    r"'([^']*)'|(null)|(-?\d+)",
  ).allMatches(line.substring(line.indexOf('values'))))
    m[1] ?? (m[2] != null ? null : int.parse(m[3]!)),
];

Future<void> _loadSample(AppDatabase db, String dir) async {
  final List<Map<String, Object?>> rows = <Map<String, Object?>>[
    for (final String v in <String>['p1', 'p2', 'p3'])
      for (final Object? r
          in (jsonDecode(File('$dir/insights_base_$v.json').readAsStringSync())
                  as Map<String, Object?>)['data']!
              as List<Object?>)
        r! as Map<String, Object?>,
  ];
  final Set<String> removedAtMeta = <String>{
    for (final Object? r
        in (jsonDecode(File('$dir/ads_removed.json').readAsStringSync())
                as Map<String, Object?>)['data']!
            as List<Object?>)
      (r! as Map<String, Object?>)['id']! as String,
  };
  final List<String> seed = File('supabase/seed/ad_sample/sample_people.sql').readAsLinesSync();
  await db.writeTransaction((DbTransaction tx) async {
    Future<void> run(String sql, [List<Object?> args = const <Object?>[]]) =>
        tx.executeLocal(sql, args);
    await run(
      "INSERT INTO organizations (id, name, currency, timezone) VALUES ('org', 'Sample', 'EGP', 'Africa/Cairo')",
    );
    await run(
      "INSERT INTO ad_settings (id, mode, state, spend_updated_at) VALUES ('s', 'sample', 'connected', "
      "'2026-11-25 01:20:00Z')",
    );
    await run(
      "INSERT INTO ad_accounts (id, meta_account_id, name, currency, timezone_name, state, is_sample) VALUES "
      "('acc', '000000000000001', 'Sample clinic ads', 'EGP', 'Africa/Cairo', 'connected', 1)",
    );
    // As ads_pull_save stores the pages: names of the latest day, removed when Meta lists the ad as deleted and it
    // stopped before the range's end, spend in piastres, Meta's conversations or null.
    final Map<String, (String, String?, String, String)> objects =
        <String, (String, String?, String, String)>{};
    for (final Map<String, Object?> r in rows) {
      final String day = r['date_start']! as String;
      void keep(String level, String id, String? parent, String name) {
        final (String, String?, String, String)? old = objects['$level:$id'];
        if (old == null || day.compareTo(old.$4) >= 0) {
          objects['$level:$id'] = (level, parent, name, day);
        }
      }

      keep('campaign', r['campaign_id']! as String, null, r['campaign_name']! as String);
      keep(
        'adset',
        r['adset_id']! as String,
        r['campaign_id']! as String,
        r['adset_name']! as String,
      );
      keep('ad', r['ad_id']! as String, r['adset_id']! as String, r['ad_name']! as String);
      int? conv;
      for (final Object? a in (r['actions'] as List<Object?>?) ?? const <Object?>[]) {
        final Map<String, Object?> m = a! as Map<String, Object?>;
        if (m['action_type'] == 'onsite_conversion.messaging_conversation_started_7d') {
          conv = int.parse(m['value']! as String);
        }
      }
      final List<String> spend = (r['spend']! as String).split('.');
      await run(
        'INSERT INTO ad_spend_days (id, account_id, ad_meta_id, adset_meta_id, campaign_meta_id, day, spend_minor, '
        "meta_conversations) VALUES (?, 'acc', ?, ?, ?, ?, ?, ?)",
        <Object?>[
          '${r['ad_id']}|$day',
          r['ad_id'],
          r['adset_id'],
          r['campaign_id'],
          day,
          int.parse(spend[0]) * 100 + int.parse(spend.length > 1 ? spend[1].padRight(2, '0') : '0'),
          conv,
        ],
      );
    }
    for (final MapEntry<String, (String, String?, String, String)> e in objects.entries) {
      final String id = e.key.split(':')[1];
      await run(
        "INSERT INTO ad_objects (id, account_id, level, meta_id, parent_meta_id, name, removed_at_meta) VALUES (?, 'acc', ?, ?, ?, ?, ?)",
        <Object?>[
          e.key,
          e.value.$1,
          id,
          e.value.$2,
          e.value.$3,
          e.value.$1 == 'ad' && removedAtMeta.contains(id) && e.value.$4.compareTo('2026-10-31') < 0
              ? '2026-11-01 00:00:00Z'
              : null,
        ],
      );
    }

    // The people, exactly as the seed writes them on the server.
    final Map<String, List<Object?>> people = <String, List<Object?>>{
      for (final String l in seed.where(
        (String l) => l.trimLeft().startsWith('insert into ad_sample_people values'),
      ))
        _values(l).first! as String: _values(l),
    };
    for (final List<Object?> p in people.values) {
      final String key = p[0]! as String;
      final String kind = p[2]! as String;
      final String? adId = p[3] as String?;
      final String touched = _ts(p[6]! as String);
      final String created = p[9] == null ? touched : _ts(p[9]! as String);
      await run(
        "INSERT INTO contacts (id, code, full_name, lifecycle, created_at, first_touch_id) VALUES (?, ?, ?, 'lead', ?, ?)",
        <Object?>[key, 'ADS-$key', 'Sample person $key', created, adId == null ? null : 't|$key'],
      );
      if (kind != 'unknown') {
        await run(
          'INSERT INTO ad_touches (id, contact_id, ad_id, source_type, touched_at) VALUES (?, ?, ?, ?, ?)',
          <Object?>['t|$key', key, adId, p[4], touched],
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
          'INSERT INTO queue_tickets (id, contact_id, status, created_at) VALUES (?, ?, \'done\', ?)',
          <Object?>['q|$key', key, '${p[12]} 09:00:00Z'],
        );
      }
    }
    for (final String l in seed.where(
      (String l) => l.trimLeft().startsWith('insert into ad_sample_money values'),
    )) {
      final List<Object?> m = _values(l);
      await run(
        'INSERT INTO payments (id, contact_id, kind, amount_minor, currency, paid_at) VALUES (?, ?, ?, ?, \'EGP\', ?)',
        <Object?>['m|${m[0]}|${m[1]}', m[0], m[2], m[4], _ts(m[3]! as String)],
      );
    }
  });
}

/// 20,000 people over 12 months on 200 ads (10 campaigns of 2 ad sets of 10 ads), a booking and an arrival for
/// half, 60,000 payments, 73,000 spend days (research R23).
Future<void> _loadBusy(AppDatabase db) async {
  String series(int count, String insert) =>
      'WITH RECURSIVE n(i) AS (SELECT 0 UNION ALL SELECT i + 1 FROM n WHERE i < ${count - 1}) $insert';
  await db.writeTransaction((DbTransaction tx) async {
    Future<void> run(String sql) => tx.executeLocal(sql);
    await run(
      "INSERT INTO organizations (id, name, currency, timezone) VALUES ('org', 'Busy', 'EGP', 'Africa/Cairo')",
    );
    await run(
      "INSERT INTO ad_settings (id, mode, state, spend_updated_at) VALUES ('s', 'live', 'connected', '2026-11-25 01:00:00Z')",
    );
    await run(
      "INSERT INTO ad_accounts (id, meta_account_id, name, currency, timezone_name, state) VALUES "
      "('acc', '1', 'Busy ads', 'EGP', 'Africa/Cairo', 'connected')",
    );
    await run(
      series(
        10,
        "INSERT INTO ad_objects (id, level, meta_id, name) SELECT 'c' || i, 'campaign', 'c' || i, 'Campaign ' || i FROM n",
      ),
    );
    await run(
      series(
        20,
        "INSERT INTO ad_objects (id, level, meta_id, parent_meta_id, name) SELECT 's' || i, 'adset', 's' || i, "
        "'c' || (i / 2), 'Ad set ' || i FROM n",
      ),
    );
    await run(
      series(
        200,
        "INSERT INTO ad_objects (id, level, meta_id, parent_meta_id, name) SELECT 'a' || i, 'ad', 'a' || i, "
        "'s' || (i / 10), 'Ad ' || i FROM n",
      ),
    );
    await run(
      series(
        365 * 200,
        "INSERT INTO ad_spend_days (id, account_id, ad_meta_id, adset_meta_id, campaign_meta_id, day, spend_minor, "
        "meta_conversations) SELECT 'd' || i, 'acc', 'a' || (i % 200), 's' || ((i % 200) / 10), "
        "'c' || ((i % 200) / 20), date('2025-11-01', '+' || (i / 200) || ' days'), 1000, 1 FROM n",
      ),
    );
    await run(
      series(
        20000,
        "INSERT INTO ad_touches (id, contact_id, ad_id, source_type, touched_at) SELECT 't' || i, 'p' || i, "
        "'a' || (i % 200), 'ad', datetime('2025-11-01 10:00:00', '+' || (i % 360) || ' days') || 'Z' FROM n",
      ),
    );
    await run(
      series(
        20000,
        "INSERT INTO contacts (id, code, full_name, lifecycle, created_at, first_touch_id) SELECT 'p' || i, "
        "'C' || i, 'Person ' || i, 'lead', datetime('2025-11-01 10:00:00', '+' || (i % 360) || ' days') || 'Z', "
        "'t' || i FROM n",
      ),
    );
    await run(
      series(
        10000,
        "INSERT INTO appointments (id, contact_id, status, created_at) SELECT 'ap' || i, 'p' || (i * 2), 'done', "
        "datetime('2025-11-02 10:00:00', '+' || ((i * 2) % 360) || ' days') || 'Z' FROM n",
      ),
    );
    await run(
      series(
        10000,
        "INSERT INTO queue_tickets (id, contact_id, status, created_at) SELECT 'qt' || i, 'p' || (i * 2), 'done', "
        "datetime('2025-11-03 10:00:00', '+' || ((i * 2) % 360) || ' days') || 'Z' FROM n",
      ),
    );
    await run(
      series(
        60000,
        "INSERT INTO payments (id, contact_id, kind, amount_minor, currency, paid_at) SELECT 'pm' || i, "
        "'p' || (i % 20000), 'payment', 10000, 'EGP', "
        "datetime('2025-11-05 10:00:00', '+' || ((i % 20000) % 360 + i / 20000 * 20) || ' days') || 'Z' FROM n",
      ),
    );
  });
}

/// The report in the sheet's shape (people by key, without the order of first touches).
Map<String, Object?> _sheet(AdReport r) {
  Map<String, Object?> fig(AdFigures f, {bool spend = true}) => <String, Object?>{
    if (spend) ...<String, Object?>{
      'spend_minor': f.spendMinor,
      'meta_conversations': f.metaConversations,
      'cost_per_lead_minor': f.costPerLeadMinor,
      'cost_per_booking_minor': f.costPerBookingMinor,
      'cost_per_paying_minor': f.costPerPayingMinor,
      'roas_x1000': f.roasX1000,
      if (f.dashes.isNotEmpty)
        'dashes': <String, Object?>{
          for (final MapEntry<String, AdDash> e in f.dashes.entries) e.key: _dash(e.value),
        },
    },
    'conversations': f.conversations,
    'leads': f.leads,
    'booked': f.booked,
    'came': f.came,
    'paying': f.paying,
    'paid_90_minor': f.paid90Minor,
    'paid_total_minor': f.paidTotalMinor,
    'still_counting': r.stillCounting,
  };
  Map<String, Object?> row(AdReportRow x) => <String, Object?>{
    ...fig(x.figures),
    'level': x.level.name,
    'meta_id': x.metaId,
    'name': x.name,
    if (x.level == AdLevel.ad) ...<String, Object?>{
      'also_touched': x.alsoTouched,
      'removed_at_meta': x.removedAtMeta,
      'people': <Object?>[
        for (final AdPersonRow p in x.people)
          <String, Object?>{
            'key': p.code!.substring(4),
            'first_touch':
                '${p.firstTouch.year}-${p.firstTouch.month.toString().padLeft(2, '0')}-${p.firstTouch.day.toString().padLeft(2, '0')}',
            'stage': p.stage.name,
            'paid_90_minor': p.paid90Minor,
            'paid_total_minor': p.paidTotalMinor,
            'returning': p.returning,
          },
      ]..sort(_byKey),
    },
    if (x.level == AdLevel.campaign)
      'adsets': <Object?>[for (final AdReportRow c in x.children) row(c)],
    if (x.level == AdLevel.adset) 'ads': <Object?>[for (final AdReportRow c in x.children) row(c)],
  };
  Map<String, Object?> bucket(AdBucket b, {bool conversations = true}) {
    final Map<String, Object?> m = fig(r.buckets[b]!, spend: false);
    if (!conversations) {
      m.remove('conversations');
    }
    return m;
  }

  return <String, Object?>{
    'campaigns': <Object?>[for (final AdReportRow c in r.campaigns) row(c)],
    'account': fig(r.account),
    'buckets': <String, Object?>{
      'not_connected': bucket(AdBucket.notConnected),
      'post': bucket(AdBucket.post),
      'direct': bucket(AdBucket.direct),
      'unknown': bucket(AdBucket.unknown, conversations: false),
    },
    'tracking': <String, Object?>{
      'known_ad': r.knownAd,
      'direct': r.direct,
      'unknown': r.unknown,
      'new_people': r.newPeople,
    },
    'returning_people': r.returningPeople,
  };
}

String _dash(AdDash d) => switch (d) {
  AdDash.noSpend => 'no_spend',
  AdDash.noRate => 'no_rate',
  AdDash.noLeads => 'no_leads',
  AdDash.noBookings => 'no_bookings',
  AdDash.noPaying => 'no_paying',
};

int _byKey(Object? a, Object? b) => ((a! as Map<String, Object?>)['key']! as String).compareTo(
  (b! as Map<String, Object?>)['key']! as String,
);

/// The sheet with each ad's people by key (the sheet lists a returning person last; the screen orders by first touch).
Object? _normalised(Object? o) {
  if (o is Map<String, Object?>) {
    return <String, Object?>{
      for (final MapEntry<String, Object?> e in o.entries)
        e.key: e.key == 'people'
            ? (List<Object?>.of(e.value! as List<Object?>)..sort(_byKey))
            : _normalised(e.value),
    };
  }
  if (o is List<Object?>) {
    return <Object?>[for (final Object? x in o) _normalised(x)];
  }
  return o;
}
