import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/growth_report_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/ad_cash/domain/rules/figures.dart';
import 'package:synapse/features/growth/data/earned_sql.dart';
import 'package:synapse/features/growth/domain/entities/earned_row.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/rules/attribution.dart';

/// The clinic facts every Growth figure needs: its currency and zone, and the digits of its test numbers (R10).
class GrowthClinic {
  const GrowthClinic({
    required this.currency,
    required this.zone,
    this.testDigits = const <String>{},
  });

  final String currency;
  final String zone;
  final Set<String> testDigits;
}

/// The Growth rows on this PC (specs/019): the settings, and the facts of "Synapse earned you" (T016) read from the
/// synced tables, worked out by `GrowthAttribution`. Works offline. Throws; the repository maps errors.
class LocalGrowthDatasource {
  const LocalGrowthDatasource({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  static const String _settings =
      'SELECT * FROM ${Tables.growthSettings} ORDER BY ${CommonCols.updatedAt} DESC LIMIT 1';

  static DateTime? _day(Object? v) {
    final DateTime? d = DateTime.tryParse((v as String?) ?? '');
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }

  static int _int(Object? v) =>
      v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0);

  static String? _text(Object? v) {
    final String s = (v as String?)?.trim() ?? '';
    return s.isEmpty ? null : s;
  }

  static DateTime _at(Object? v) => DateTime.parse(v! as String).toUtc();

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _digits(String s) => s.replaceAll(RegExp(r'[^0-9]'), '');

  static Object? _json(Object? raw) {
    if (raw is! String || raw.isEmpty) {
      return null;
    }
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  static Map<String, num> _thresholds(Object? raw) {
    final Object? m = _json(raw);
    if (m is! Map) {
      return const <String, num>{};
    }
    return <String, num>{
      for (final MapEntry<dynamic, dynamic> e in m.entries)
        if (e.key is String && e.value is num) e.key as String: e.value as num,
    };
  }

  static GrowthSettings settingsFrom(DbRow? r) {
    if (r == null) {
      return const GrowthSettings();
    }
    final Object? week = r[GrowthSettingsCols.weekStart];
    return GrowthSettings(
      startDate: _day(r[GrowthSettingsCols.startDate]),
      weekStart: week is int && week >= 1 && week <= 7 ? week : 6,
      thresholds: _thresholds(r[GrowthSettingsCols.thresholds]),
      monthsPreparedAt: DateTime.tryParse(
        (r[GrowthSettingsCols.monthsPreparedAt] as String?) ?? '',
      )?.toUtc(),
    );
  }

  /// The clinic's settings; the defaults until the row has synced.
  Stream<GrowthSettings> watchSettings() =>
      db.watch(_settings).map((List<DbRow> rows) => settingsFrom(rows.isEmpty ? null : rows.first));

  Future<GrowthSettings> settings() async => settingsFrom(await db.getOptional(_settings));

  /// Again whenever a table "Synapse earned you" reads changes.
  Stream<void> watchEarnedChanges() => db.watch(EarnedSql.changes).map((_) {});

  Future<GrowthClinic> clinic() async {
    final DbRow? r = await db.getOptional(EarnedSql.clinic);
    return GrowthClinic(
      currency: _text(r?['currency']) ?? 'EGP',
      zone: _text(r?['zone']) ?? ClinicTime.fallbackZone,
      testDigits: <String>{
        for (final String n in (_text(r?['tests']) ?? '').split(','))
          if (_digits(n).length >= 8) _digits(n),
      },
    );
  }

  /// The clinic's day now.
  DateTime today(String zone) => ClinicTime.at(clock.now(), zone).date;

  /// The instant (UTC, ISO) of the clinic's midnight that starts [day].
  static String midnight(DateTime day, String zone) {
    final DateTime guess = DateTime.utc(day.year, day.month, day.day);
    final ClinicNow at = ClinicTime.at(guess, zone);
    final int offsetMin =
        DateTime.utc(at.date.year, at.date.month, at.date.day).difference(guess).inMinutes +
        at.minutes;
    return guess.subtract(Duration(minutes: offsetMin)).toIso8601String();
  }

  List<Object?> _args(GrowthPeriod p, String zone) => <Object?>[
    midnight(p.from, zone),
    midnight(DateTime(p.to.year, p.to.month, p.to.day + 1), zone),
    _iso(p.from),
    _iso(p.to),
  ];

  /// Every money row of [period] with the part it counts in (R1–R4, R10).
  Future<List<EarnedRow>> earnedRows(GrowthPeriod period, GrowthClinic c, GrowthSettings s) async {
    final List<Object?> a = _args(period, c.zone).sublist(0, 2);
    // Side by side (PowerSync reads on its pool).
    final List<List<DbRow>> got = await Future.wait<List<DbRow>>(<Future<List<DbRow>>>[
      db.getAll(EarnedSql.money, a),
      db.getAll(EarnedSql.bases, a),
      db.getAll(EarnedSql.runs, a),
    ]);
    final List<DbRow> money = got[0];
    final List<DbRow> bases = got[1];
    final List<DbRow> runs = got[2];
    final Map<String, List<EarnedRunFact>> byPerson = <String, List<EarnedRunFact>>{};
    for (final DbRow r in runs) {
      byPerson
          .putIfAbsent(r['cid']! as String, () => <EarnedRunFact>[])
          .add(
            EarnedRunFact(
              runId: r['id']! as String,
              flowId: _text(r['flow_id']) ?? '',
              nameEn: _text(r['name_en']) ?? '',
              nameAr: _text(r['name_ar']) ?? '',
              reportGroup: _text(r['report_group']) ?? 'care',
              enteredAt: _at(r['entered_at']),
              reached: _int(r['reached']) == 1,
              isTest: _int(r['is_test']) == 1,
              broughtBack: _int(r['back']) == 1,
            ),
          );
    }
    final Map<String, EarnedBaseFact> facts = <String, EarnedBaseFact>{
      for (final DbRow b in bases)
        b['id']! as String: EarnedBaseFact(
          paymentId: b['id']! as String,
          contactId: b['cid']! as String,
          paidAt: _at(b['paid_at']),
          anchor: _at(b['anchor']),
          testPerson: c.testDigits.contains(_digits(_text(b['phone']) ?? '')),
          touch: _text(b['touched_at']) == null
              ? null
              : EarnedTouchFact(
                  adId: _text(b['ad_id']),
                  sourceType: _text(b['source_type']),
                  touchedAt: _at(b['touched_at']),
                  label: _text(b['label']) ?? '',
                  knownBefore: _int(b['known']) == 1,
                ),
          runs: byPerson[b['cid']] ?? const <EarnedRunFact>[],
        ),
    };
    return GrowthAttribution.rows(
      <EarnedMoneyFact>[
        for (final DbRow m in money)
          EarnedMoneyFact(
            paymentId: m['id']! as String,
            contactId: m['cid']! as String,
            paidAt: _at(m['paid_at']),
            kind: m['kind']! as String,
            amountMinor: _int(m['amount']),
            branchId: _text(m['branch']),
            baseId: _text(m['base_id']),
          ),
      ],
      facts,
      adWindowDays: s.threshold('ad_window_days').toInt(),
      flowWindowDays: s.threshold('flow_window_days').toInt(),
    );
  }

  /// Message cost of [period]: µUSD and the clinic's money with the rate used (R9).
  Future<(int, (int?, MessageRate))> messageCost(GrowthPeriod period, GrowthClinic c) async {
    final List<DbRow> rows = await db.getAll(EarnedSql.messageCost, _args(period, c.zone));
    final List<MessageCostFact> months = <MessageCostFact>[
      for (final DbRow r in rows)
        MessageCostFact(month: DateTime.parse('${r['month']}-01'), usdMicro: _int(r['usd'])),
    ];
    final List<AdRateFact> rates = <AdRateFact>[
      for (final DbRow r in await db.getAll(EarnedSql.rates))
        AdRateFact(
          month: _day(r['month'])!,
          fromCurrency: r['from_ccy']! as String,
          toCurrency: r['to_ccy']! as String,
          ratePpm: _int(r['rate']),
        ),
    ];
    return (
      months.fold(0, (int t, MessageCostFact m) => t + m.usdMicro),
      GrowthAttribution.messageCost(months, rates, c.currency),
    );
  }

  /// The server's prepared months (closed months since the start), each with every counted person's net.
  Future<List<EarnedMonth>> preparedMonths(GrowthSettings s, DateTime today) async {
    final Map<DateTime, Map<String, DbRow>> byMonth = <DateTime, Map<String, DbRow>>{};
    for (final DbRow r in await db.getAll(EarnedSql.months)) {
      final DateTime? m = _day(r['month']);
      if (m != null) {
        byMonth.putIfAbsent(m, () => <String, DbRow>{})[r['part']! as String] = r;
      }
    }
    final List<EarnedMonth> out = <EarnedMonth>[];
    for (final MapEntry<DateTime, Map<String, DbRow>> e in byMonth.entries) {
      final Map<EarnedPart, Map<String, int>> nets = <EarnedPart, Map<String, int>>{};
      final Map<EarnedPart, int> amounts = <EarnedPart, int>{};
      for (final EarnedPart p in EarnedPart.values) {
        final DbRow? r = e.value[p.key];
        amounts[p] = _int(r?['amount']);
        final Object? by = (_json(r?['details']) as Map<String, dynamic>?)?['by_person'];
        nets[p] = <String, int>{
          if (by is Map)
            for (final MapEntry<dynamic, dynamic> x in by.entries)
              '${x.key}': x.value is num ? (x.value as num).toInt() : 0,
        };
      }
      final DbRow? spend = e.value['spend_ads'];
      final DbRow? msg = e.value['spend_messages'];
      final Map<String, dynamic> md =
          (_json(msg?['details']) as Map<String, dynamic>?) ?? const <String, dynamic>{};
      final DateTime from =
          _day(
            (_json(e.value[EarnedPart.ads.key]?['details']) as Map<String, dynamic>?)?['from'],
          ) ??
          e.key;
      out.add(
        EarnedMonth(
          month: e.key,
          fromServer: true,
          summary: GrowthAttribution.fromNets(
            nets,
            amounts: amounts,
            from: from,
            today: today,
            adWindowDays: s.threshold('ad_window_days').toInt(),
            flowWindowDays: s.threshold('flow_window_days').toInt(),
            spendAdsMinor: spend == null
                ? 0
                : (spend['amount'] == null ? null : _int(spend['amount'])),
            messageCost: (
              msg == null ? 0 : (msg['amount'] == null ? null : _int(msg['amount'])),
              switch (md['rate']) {
                'month' => MessageRate.ofTheMonth,
                'last_month' => MessageRate.lastMonth,
                'missing' => MessageRate.missing,
                _ => MessageRate.none,
              },
            ),
            messageUsdMicro: _int(md['usd_micro']),
          ),
        ),
      );
    }
    out.sort((EarnedMonth a, EarnedMonth b) => a.month.compareTo(b.month));
    return out;
  }

  /// Codes and names of [ids] (people behind a figure).
  Future<Map<String, (String?, String)>> names(Iterable<String> ids) async {
    final List<String> list = ids.toSet().toList();
    final Map<String, (String?, String)> out = <String, (String?, String)>{};
    for (int i = 0; i < list.length; i += 500) {
      final List<String> chunk = list.sublist(i, i + 500 > list.length ? list.length : i + 500);
      for (final DbRow r in await db.getAll(EarnedSql.people(chunk.length), chunk)) {
        out[r['id']! as String] = (_text(r['code']), _text(r['name']) ?? '');
      }
    }
    return out;
  }
}
