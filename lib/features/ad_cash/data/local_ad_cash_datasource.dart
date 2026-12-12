import 'dart:async';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/ad_cash/data/ad_report_sql.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_person_row.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/rules/figures.dart';

/// Reports › From ad to cash on this PC (specs/018 T027): reads the synced tables (only a `reports.money_ads` PC
/// receives spend, objects and rates) and works the report out with the same rules as the server's `ads_report`.
/// Works offline. Throws; the repository maps errors.
class LocalAdCashDatasource {
  const LocalAdCashDatasource({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  static int _int(Object? v) =>
      v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0);

  static int? _intOrNull(Object? v) => v == null ? null : _int(v);

  static String? _text(Object? v) {
    final String s = (v as String?)?.trim() ?? '';
    return s.isEmpty ? null : s;
  }

  static List<String> _list(Object? v) =>
      (_text(v) ?? '').split(',').where((String s) => s.isNotEmpty).toList();

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime _date(String s) {
    final DateTime d = DateTime.parse(s.length >= 10 ? s.substring(0, 10) : s);
    return DateTime(d.year, d.month, d.day);
  }

  /// The instant (UTC, ISO) of the clinic's midnight that starts [day].
  static String _midnight(DateTime day, String zone) {
    final DateTime guess = DateTime.utc(day.year, day.month, day.day);
    // The zone's offset at that moment, read back from the clinic clock (whole minutes, DST included).
    final ClinicNow at = ClinicTime.at(guess, zone);
    final int offsetMin =
        DateTime.utc(at.date.year, at.date.month, at.date.day).difference(guess).inMinutes +
        at.minutes;
    return guess.subtract(Duration(minutes: offsetMin)).toIso8601String();
  }

  Future<AdConnection> connection() async {
    final DbRow? r = await db.getOptional(AdReportSql.connection);
    return AdConnection(
      mode: _text(r?['mode']) ?? 'off',
      state: _text(r?['state']) ?? 'not_connected',
      spendUpdatedAt: DateTime.tryParse(_text(r?['spend_updated_at']) ?? '')?.toUtc(),
      accountCurrencies: _list(r?['currencies']),
      accountZones: _list(r?['zones']),
      clinicCurrency: _text(r?['clinic_currency']) ?? 'EGP',
      clinicZone: _text(r?['clinic_zone']) ?? ClinicTime.fallbackZone,
    );
  }

  /// The connection, again whenever the clinic's ad rows change.
  Stream<AdConnection> watchConnection() =>
      db.watch(AdReportSql.changes).asyncMap((_) => connection());

  /// The report of [filter], again whenever one of its tables changes.
  Stream<AdReport> watchReport(AdReportFilter filter) =>
      db.watch(AdReportSql.changes).asyncMap((_) => report(filter));

  /// The report of [filter] once.
  Future<AdReport> report(AdReportFilter filter) async {
    final AdConnection c = await connection();
    final String zone = c.clinicZone;
    final List<Object?> p = <Object?>[
      _midnight(filter.from, zone),
      _midnight(filter.to.add(const Duration(days: 1)), zone),
      _day(filter.from),
      _day(filter.to),
    ];
    final List<DbRow> people = await db.getAll(AdReportSql.people, p.sublist(0, 2));
    final List<DbRow> touches = await db.getAll(AdReportSql.touches, p.sublist(0, 2));
    final List<DbRow> also = await db.getAll(AdReportSql.alsoTouched, p.sublist(0, 2));
    final List<DbRow> spend = await db.getAll(AdReportSql.spend, p);
    final List<DbRow> objects = await db.getAll(AdReportSql.objects);
    final List<DbRow> rates = await db.getAll(AdReportSql.rates);

    final Map<String, int> adConv = <String, int>{};
    final Map<String, int> bucketConv = <String, int>{};
    for (final DbRow r in touches) {
      final String bucket = r['bucket']! as String;
      final String? ad = _text(r['ad_id']);
      if (bucket == 'ad' && ad != null) {
        adConv[ad] = (adConv[ad] ?? 0) + _int(r['n']);
      } else {
        bucketConv[bucket] = (bucketConv[bucket] ?? 0) + _int(r['n']);
      }
    }
    DateTime? latest;
    for (final DbRow r in spend) {
      final String? d = _text(r['last_day']);
      if (d != null && (latest == null || _date(d).isAfter(latest))) {
        latest = _date(d);
      }
    }
    final AdReport built = AdFiguresRules.build(
      AdReportInput(
        filter: filter,
        today: ClinicTime.at(clock.now(), zone).date,
        clinicCurrency: c.clinicCurrency,
        accountCurrencies: c.accountCurrencies,
        latestSpendDay: latest,
        adConversations: adConv,
        bucketConversations: bucketConv,
        alsoTouched: <String, int>{
          for (final DbRow r in also)
            if (_text(r['ad_id']) != null) r['ad_id']! as String: _int(r['n']),
        },
        people: <AdPersonFact>[
          for (final DbRow r in people)
            AdPersonFact(
              contactId: r['cid']! as String,
              code: _text(r['code']),
              name: _text(r['name']) ?? '',
              bucket: r['bucket']! as String,
              adId: _text(r['ad_id']),
              firstTouch: ClinicTime.at(DateTime.parse(r['anchor']! as String), zone).date,
              returning: _int(r['was_known']) == 1,
              booked: _int(r['booked']) == 1,
              came: _int(r['came']) == 1,
              paid90Minor: _int(r['paid_90']),
              paidTotalMinor: _int(r['paid_total']),
            ),
        ],
        spend: <AdSpendFact>[
          for (final DbRow r in spend)
            AdSpendFact(
              adId: r['ad_id']! as String,
              month: _date('${r['month']}-01'),
              currency: _text(r['currency']) ?? c.clinicCurrency,
              spendMinor: _int(r['spend']),
              metaConversations: _intOrNull(r['meta']),
            ),
        ],
        objects: <AdObjectFact>[
          for (final DbRow r in objects)
            if (AdLevel.values.any((AdLevel l) => l.name == r['level']))
              AdObjectFact(
                level: AdLevel.values.byName(r['level']! as String),
                metaId: r['meta_id']! as String,
                parentMetaId: _text(r['parent']),
                name: _text(r['name']) ?? '',
                removed: _text(r['removed']) != null,
              ),
        ],
        rates: <AdRateFact>[
          for (final DbRow r in rates)
            AdRateFact(
              month: _date(r['month']! as String),
              fromCurrency: r['from_ccy']! as String,
              toCurrency: r['to_ccy']! as String,
              ratePpm: _int(r['rate']),
            ),
        ],
      ),
    );
    return built.withServices(await _services(built));
  }

  /// What the report's ad people paid for, by service (specs/029). A failure here never hides the report.
  Future<List<AdServiceRow>> _services(AdReport report) async {
    final Set<String> ids = <String>{
      for (final AdReportRow c in report.campaigns)
        for (final AdReportRow s in c.children)
          for (final AdReportRow ad in s.children)
            for (final AdPersonRow p in ad.people) p.contactId,
    };
    if (ids.isEmpty) {
      return const <AdServiceRow>[];
    }
    try {
      // SQLite takes at most 999 parameters in one statement.
      final List<String> list = ids.take(900).toList();
      final List<DbRow> rows = await db.getAll(
        AdReportSql.services(List<String>.filled(list.length, '?').join(', ')),
        list,
      );
      return <AdServiceRow>[
        for (final DbRow r in rows)
          AdServiceRow(
            itemId: _text(r['item_id']),
            name: _text(r['name']) ?? '',
            people: _int(r['people']),
            collectedMinor: _int(r['collected']),
          ),
      ];
    } on Object {
      return const <AdServiceRow>[];
    }
  }
}
