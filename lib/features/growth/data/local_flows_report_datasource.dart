import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/ad_cash/domain/rules/figures.dart';
import 'package:synapse/features/growth/data/earned_sql.dart';
import 'package:synapse/features/growth/data/flows_report_sql.dart';
import 'package:synapse/features/growth/data/local_growth_datasource.dart';
import 'package:synapse/features/growth/domain/entities/flow_report_row.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/rules/flows_report_rules.dart';

/// The flows and messages page on this PC (specs/019 T029), read from the synced tables with `FlowsReportSql` and
/// counted by `FlowsReportRules`. Works offline. Throws; the repository maps errors.
class LocalFlowsReportDatasource {
  const LocalFlowsReportDatasource({required this.db, required this.growth});

  final AppDatabase db;
  final LocalGrowthDatasource growth;

  static int _int(Object? v) =>
      v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0);

  static String? _text(Object? v) {
    final String s = (v as String?)?.trim() ?? '';
    return s.isEmpty ? null : s;
  }

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Again whenever a table the page reads changes.
  Stream<void> watchChanges() => db.watch(FlowsReportSql.changes).map((_) {});

  List<Object?> _args(DateTime from, DateTime to, String zone, int window, String? branch) =>
      <Object?>[
        LocalGrowthDatasource.midnight(from, zone),
        LocalGrowthDatasource.midnight(DateTime(to.year, to.month, to.day + 1), zone),
        _iso(from),
        _iso(to),
        window,
        ?branch,
      ];

  /// People brought back between [from] and [to] (test numbers left out).
  Future<int> broughtBack(
    DateTime from,
    DateTime to,
    GrowthClinic c,
    int window, {
    String? branchId,
  }) async {
    int n = 0;
    for (final DbRow r in await db.getAll(
      FlowsReportSql.broughtBack(branch: branchId != null),
      _args(from, to, c.zone, window, branchId),
    )) {
      final String d = (_text(r['phone']) ?? '').replaceAll(RegExp('[^0-9]'), '');
      if (d.isEmpty || !c.testDigits.contains(d)) {
        n++;
      }
    }
    return n;
  }

  /// The page for [p]; the brought-back amount is the repository's (the card's part).
  Future<FlowsReport> report(GrowthPeriod p, {required bool money, String? branchId}) async {
    final GrowthClinic c = await growth.clinic();
    final GrowthSettings s = await growth.settings();
    final int window = s.threshold('flow_window_days').toInt();
    final List<Object?> args = _args(p.from, p.to, c.zone, window, null);
    final DateTime today = growth.today(c.zone);
    final DateTime? start = s.startDate;
    final bool startHere =
        start != null && !start.isBefore(DateTime(today.year, today.month, today.day - 200));
    final List<List<DbRow>> q = await Future.wait(<Future<List<DbRow>>>[
      db.getAll(FlowsReportSql.flows),
      db.getAll(FlowsReportSql.steps),
      db.getAll(FlowsReportSql.stats, args.sublist(0, 4)),
      db.getAll(FlowsReportSql.runs, args.sublist(0, 5)),
      if (money) db.getAll(EarnedSql.rates) else Future<List<DbRow>>.value(const <DbRow>[]),
    ]);
    return FlowsReportRules.compute(
      flows: <FlowInfoFact>[
        for (final DbRow r in q[0])
          FlowInfoFact(
            id: r['id']! as String,
            key: _text(r['key']) ?? '',
            nameEn: _text(r['name_en']) ?? _text(r['name_ar']) ?? '',
            nameAr: _text(r['name_ar']) ?? '',
            group: ReportGroup.fromCode(r['report_group']),
            paused: r['state'] == 'paused',
          ),
      ],
      steps: <StepInfoFact>[
        for (final DbRow r in q[1])
          StepInfoFact(
            id: r['id']! as String,
            stepKey: _text(r['step_key']),
            templateName: _text(r['template']),
          ),
      ],
      stats: <StepStatFact>[
        for (final DbRow r in q[2])
          StepStatFact(
            flowId: r['flow_id']! as String,
            stepId: r['step_id']! as String,
            month: DateTime.parse('${r['month']}-01'),
            sent: _int(r['sent']),
            delivered: _int(r['delivered']),
            read: _int(r['rd']),
            replied: _int(r['replied']),
            booked: _int(r['booked']),
            stopped: _int(r['stopped']),
            paidMinor: _int(r['paid']),
            costUsdMicro: _int(r['usd']),
          ),
      ],
      runs: <RunReportFact>[
        for (final DbRow r in q[3])
          RunReportFact(
            flowId: r['flow_id']! as String,
            phone: _text(r['phone']),
            isTest: _int(r['is_test']) == 1,
            bookedAfter: _int(r['booked']) == 1,
            arrivedAfter: _int(r['arrived']) == 1,
          ),
      ],
      broughtBack: BroughtBack(
        people: await broughtBack(p.from, p.to, c, window, branchId: branchId),
        sinceStart: start != null && startHere && !start.isAfter(p.to)
            ? await broughtBack(start, p.to, c, window, branchId: branchId)
            : null,
      ),
      money: money,
      thresholds: MessageThresholds(
        minSent: s.threshold('msg_min_sent').toInt(),
        stopPct: s.threshold('msg_stop_pct').toInt(),
        readPct: s.threshold('msg_read_pct').toInt(),
        replyPct: s.threshold('msg_reply_pct').toInt(),
      ),
      testDigits: c.testDigits,
      currency: c.currency,
      rates: <AdRateFact>[
        for (final DbRow r in q[4])
          AdRateFact(
            month: DateTime.parse(r['month']! as String),
            fromCurrency: r['from_ccy']! as String,
            toCurrency: r['to_ccy']! as String,
            ratePpm: _int(r['rate']),
          ),
      ],
    );
  }
}
