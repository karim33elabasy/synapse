import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/repo/ad_cash_repo.dart';
import 'package:synapse/features/growth/data/dashboard_assembler.dart';
import 'package:synapse/features/growth/data/earned_online.dart';
import 'package:synapse/features/growth/data/flows_report_online.dart';
import 'package:synapse/features/growth/data/growth_remote.dart';
import 'package:synapse/features/growth/data/local_alerts_datasource.dart';
import 'package:synapse/features/growth/data/local_flows_report_datasource.dart';
import 'package:synapse/features/growth/data/local_growth_datasource.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/entities/earned_row.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/domain/entities/flow_report_row.dart';
import 'package:synapse/features/growth/domain/entities/funnel_result.dart';
import 'package:synapse/features/growth/domain/entities/growth_alert.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/repo/growth_repo.dart';
import 'package:synapse/features/growth/domain/rules/attribution.dart';
import 'package:synapse/features/growth/domain/rules/horizons.dart';
import 'package:synapse/features/growth/domain/rules/periods.dart';

/// The Growth section's data (specs/019). "Synapse earned you" is worked out on this PC for recent periods (T016),
/// taken from the server's prepared months for older closed months and asked online for any other range (R6). Ad
/// spend comes through 018's [AdCashRepo] (its figures and rates), never its data layer.
class GrowthRepoImpl with RepoExecutor implements GrowthRepo {
  const GrowthRepoImpl({
    required this.local,
    required this.remote,
    required this.identity,
    required this.adCash,
    required this.dashboard,
  });

  final LocalGrowthDatasource local;
  final GrowthRemote remote;
  final CurrentIdentity identity;
  final AdCashRepo adCash;
  final DashboardAssembler dashboard;

  @override
  Stream<Either<Failure, GrowthSettings>> watchSettings() => executeStream(local.watchSettings);

  @override
  Stream<Either<Failure, EarnedCard>> watchEarned(GrowthPeriod period, {String? branchId}) =>
      executeStream(() => local.watchEarnedChanges().asyncMap((_) => _card(period, branchId)));

  @override
  Future<Either<Failure, List<EarnedPerson>>> earnedPeople(
    GrowthPeriod period, {
    String? branchId,
  }) => execute(() async {
    final GrowthClinic c = await local.clinic();
    final GrowthSettings s = await local.settings();
    if (_source(period, local.today(c.zone)) == FigureSource.pc) {
      return _people(await local.earnedRows(period, c, s), branchId);
    }
    return EarnedOnline.people(await _online(period, branchId, withPeople: true));
  });

  @override
  Stream<Either<Failure, List<EarnedMonth>>> watchEarnedMonths() => executeStream(
    () => local.watchEarnedChanges().asyncMap((_) async {
      final GrowthClinic c = await local.clinic();
      final GrowthSettings s = await local.settings();
      final DateTime today = local.today(c.zone);
      final (List<EarnedMonth> months, DateTime? pcFrom) = await _sinceStartPieces(s, today);
      if (pcFrom == null) {
        return months;
      }
      // The months the server has not prepared yet (the current one, or after a missed night), on this PC.
      final List<EarnedMonth> mine = <EarnedMonth>[
        for (final DateTime m in GrowthPeriods.monthsBetween(pcFrom, today))
          EarnedMonth(
            month: m,
            fromServer: false,
            summary: await _pc(_clip(m, pcFrom, today), c, s, today),
          ),
      ];
      return <EarnedMonth>[...months, ...mine];
    }),
  );

  @override
  Stream<Either<Failure, DashboardTiles>> watchDashboard(
    GrowthPeriod period, {
    String? branchId,
    required bool money,
  }) => executeStream(
    () => dashboard.local.watchChanges().asyncMap(
      (_) => dashboard.dashboard(period, branchId: branchId, money: money),
    ),
  );

  @override
  Stream<Either<Failure, FunnelResult>> watchFunnel(
    GrowthPeriod period,
    FunnelFilter filter, {
    String? branchId,
  }) => executeStream(
    () => dashboard.local.watchChanges().asyncMap(
      (_) => dashboard.funnel(period, filter, branchId: branchId),
    ),
  );

  @override
  Stream<Either<Failure, FlowsReport>> watchFlowsReport(
    GrowthPeriod period, {
    String? branchId,
    required bool money,
  }) {
    final LocalFlowsReportDatasource flows = LocalFlowsReportDatasource(
      db: local.db,
      growth: local,
    );
    return executeStream(
      () => flows.watchChanges().asyncMap((_) async {
        final GrowthClinic c = await local.clinic();
        final DateTime today = local.today(c.zone);
        if (period.from.isBefore(DateTime(today.year, today.month, today.day - 200))) {
          return FlowsReportOnline.parse(
            await remote.report(
              memberId: identity.memberId,
              orgId: identity.orgId,
              from: period.from,
              to: period.to,
              sections: const <String>['flows', 'messages'],
              branchId: branchId,
            ),
            money: money,
          );
        }
        final FlowsReport r = await flows.report(period, money: money, branchId: branchId);
        if (!money) {
          return r;
        }
        // The amount is the card's "brought back" part, so the two never differ (FR-026).
        final EarnedCard card = await _card(period, branchId);
        return r.withBroughtBackAmount(card.period.parts[EarnedPart.broughtBack]?.amountMinor ?? 0);
      }),
    );
  }

  LocalAlertsDatasource get _alerts =>
      LocalAlertsDatasource(db: local.db, growth: local, dashboard: dashboard.local);

  @override
  Stream<Either<Failure, List<GrowthAlert>>> watchAlerts({
    required bool money,
    required bool growth,
  }) {
    final LocalAlertsDatasource a = _alerts;
    return executeStream(
      () => a.watchChanges().asyncMap((_) => a.alerts(money: money, reportsGrowth: growth)),
    );
  }

  @override
  Future<Either<Failure, Unit>> hideAlert(String id, {required bool hide}) =>
      execute(() => _alerts.hide(id, hide: hide).then((_) => unit));

  @override
  Future<Either<Failure, List<({String id, String name})>>> campaigns(GrowthPeriod period) =>
      execute(
        () async =>
            (await adCash.watchReport(AdReportFilter(from: period.from, to: period.to)).first).fold(
              (_) => const <({String id, String name})>[],
              (AdReport r) => <({String id, String name})>[
                for (final AdReportRow c in r.campaigns)
                  if (c.metaId.isNotEmpty) (id: c.metaId, name: c.name),
              ],
            ),
      );

  @override
  Future<Either<Failure, List<({String id, String? code, String name})>>> people(
    List<String> ids,
  ) => execute(() async {
    final Map<String, (String?, String)> n = await local.names(ids);
    return <({String id, String? code, String name})>[
      for (final String id in ids)
        if (n[id] != null) (id: id, code: n[id]!.$1, name: n[id]!.$2),
    ];
  });

  @override
  Future<Either<Failure, Map<String, dynamic>>> earnedOnline(
    GrowthPeriod period, {
    String? branchId,
    bool withPeople = false,
  }) => execute(() => _online(period, branchId, withPeople: withPeople));

  @override
  Future<Either<Failure, Map<String, dynamic>>> reportOnline(
    GrowthPeriod period, {
    required List<String> sections,
    String? branchId,
  }) => execute(
    () => remote.report(
      memberId: identity.memberId,
      orgId: identity.orgId,
      from: period.from,
      to: period.to,
      sections: sections,
      branchId: branchId,
    ),
  );

  Future<Map<String, dynamic>> _online(
    GrowthPeriod period,
    String? branchId, {
    bool withPeople = false,
  }) => remote.earned(
    memberId: identity.memberId,
    orgId: identity.orgId,
    from: period.from,
    to: period.to,
    branchId: branchId,
    withPeople: withPeople,
  );

  static FigureSource _source(GrowthPeriod p, DateTime today) =>
      GrowthHorizons.sourceFor(GrowthFigure.earned, p, today, online: true);

  static GrowthPeriod _clip(DateTime month, DateTime from, DateTime today) {
    final DateTime end = GrowthPeriods.monthEnd(month);
    return GrowthPeriod(
      from: month.isBefore(from) ? from : month,
      to: end.isAfter(today) ? today : end,
    );
  }

  /// The card: the chosen period, and since the start (the server's months, then this PC's days).
  Future<EarnedCard> _card(GrowthPeriod period, String? branchId) async {
    final GrowthClinic c = await local.clinic();
    final GrowthSettings s = await local.settings();
    final DateTime today = local.today(c.zone);
    final DateTime? start = s.startDate;
    if (start == null) {
      return EarnedCard(
        period: await _period(period, branchId, c, s, today),
        preparedAt: s.monthsPreparedAt,
      );
    }
    final (List<EarnedMonth> months, DateTime? pcFrom) = await _sinceStartPieces(s, today);
    // The period and since the start are worked out side by side (PowerSync reads on its pool); Future.wait passes
    // the first error on as it is (offline stays "needs the internet").
    final List<EarnedSummary?> both = await Future.wait<EarnedSummary?>(<Future<EarnedSummary?>>[
      _period(period, branchId, c, s, today),
      if (pcFrom != null) _pc(GrowthPeriod(from: pcFrom, to: today), c, s, today),
    ]);
    final EarnedSummary current = both[0]!;
    final EarnedSummary? mine = pcFrom == null ? null : both[1];
    final List<EarnedSummary> pieces = <EarnedSummary>[
      for (final EarnedMonth m in months) m.summary,
      ?mine,
    ];
    return EarnedCard(
      period: current,
      sinceStart: GrowthAttribution.join(
        pieces,
        from: start,
        today: today,
        adWindowDays: s.threshold('ad_window_days').toInt(),
        flowWindowDays: s.threshold('flow_window_days').toInt(),
      ),
      startDate: start,
      preparedAt: s.monthsPreparedAt,
      sinceStartFromPc: pcFrom,
    );
  }

  /// The server's prepared months from the start month on, as long as they follow each other, and the first day
  /// this PC works out itself (null when the start is after today).
  Future<(List<EarnedMonth>, DateTime?)> _sinceStartPieces(GrowthSettings s, DateTime today) async {
    final DateTime? start = s.startDate;
    if (start == null || start.isAfter(today)) {
      return (const <EarnedMonth>[], null);
    }
    final DateTime thisMonth = DateTime(today.year, today.month);
    final Map<DateTime, EarnedMonth> prepared = <DateTime, EarnedMonth>{
      for (final EarnedMonth m in await local.preparedMonths(s, today)) m.month: m,
    };
    final List<EarnedMonth> used = <EarnedMonth>[];
    DateTime m = DateTime(start.year, start.month);
    while (m.isBefore(thisMonth) && prepared.containsKey(m)) {
      used.add(prepared[m]!);
      m = DateTime(m.year, m.month + 1);
    }
    return (used, used.isEmpty ? start : m);
  }

  /// A period's figure from the right source (R6).
  Future<EarnedSummary> _period(
    GrowthPeriod p,
    String? branchId,
    GrowthClinic c,
    GrowthSettings s,
    DateTime today,
  ) async {
    switch (_source(p, today)) {
      case FigureSource.pc:
        return _pc(p, c, s, today, branchId: branchId);
      case FigureSource.months:
        if (branchId == null) {
          final Map<DateTime, EarnedMonth> prepared = <DateTime, EarnedMonth>{
            for (final EarnedMonth m in await local.preparedMonths(s, today)) m.month: m,
          };
          final List<DateTime> wanted = GrowthPeriods.monthsBetween(p.from, p.to);
          if (wanted.every(prepared.containsKey)) {
            return GrowthAttribution.join(
              <EarnedSummary>[for (final DateTime m in wanted) prepared[m]!.summary],
              from: p.from,
              today: today,
              adWindowDays: s.threshold('ad_window_days').toInt(),
              flowWindowDays: s.threshold('flow_window_days').toInt(),
            );
          }
        }
        return EarnedOnline.summary(await _online(p, branchId));
      case FigureSource.online:
      case FigureSource.needsInternet:
        return EarnedOnline.summary(await _online(p, branchId));
    }
  }

  /// A period worked out on this PC, with 018's ad spend and the message cost.
  Future<EarnedSummary> _pc(
    GrowthPeriod p,
    GrowthClinic c,
    GrowthSettings s,
    DateTime today, {
    String? branchId,
  }) async {
    final List<EarnedRow> rows = await local.earnedRows(p, c, s);
    final (int usd, (int?, MessageRate) cost) = await local.messageCost(p, c);
    final (int? spend, bool connected) = await _spend(p);
    return GrowthAttribution.summarise(
      rows,
      from: p.from,
      today: today,
      adWindowDays: s.threshold('ad_window_days').toInt(),
      flowWindowDays: s.threshold('flow_window_days').toInt(),
      branchId: branchId,
      spendAdsMinor: spend,
      adsConnected: connected,
      messageCost: cost,
      messageUsdMicro: usd,
    );
  }

  /// 018's ad spend of the period in the clinic's currency (whole clinic, FR-020); null when a month has no rate.
  Future<(int?, bool)> _spend(GrowthPeriod p) async {
    final Either<Failure, AdConnection> c = await adCash.watchConnection().first;
    if (!c.fold((_) => false, (AdConnection x) => x.isConnected)) {
      return (0, false);
    }
    final Either<Failure, AdReport> r = await adCash
        .watchReport(AdReportFilter(from: p.from, to: p.to))
        .first;
    return (r.fold((_) => null, (AdReport x) => x.account.spendClinicMinor), true);
  }

  Future<List<EarnedPerson>> _people(List<EarnedRow> rows, String? branchId) async {
    final Map<String, List<EarnedRow>> by = <String, List<EarnedRow>>{};
    for (final EarnedRow r in rows) {
      if (r.counted && (branchId == null || r.branchId == branchId)) {
        by.putIfAbsent(r.contactId, () => <EarnedRow>[]).add(r);
      }
    }
    final Map<String, (String?, String)> names = await local.names(by.keys);
    final List<EarnedPerson> out = <EarnedPerson>[
      for (final MapEntry<String, List<EarnedRow>> e in by.entries)
        EarnedPerson(
          contactId: e.key,
          code: names[e.key]?.$1,
          name: names[e.key]?.$2 ?? '',
          rows: e.value,
          parts: <EarnedPart, int>{for (final EarnedRow r in e.value) r.part!: 0}
            ..updateAll(
              (EarnedPart p, _) => e.value
                  .where((EarnedRow r) => r.part == p)
                  .fold(0, (int t, EarnedRow r) => t + r.amountMinor),
            ),
        ),
    ];
    out.sort((EarnedPerson a, EarnedPerson b) {
      final int c = b.totalMinor.compareTo(a.totalMinor);
      return c != 0 ? c : (a.code ?? a.contactId).compareTo(b.code ?? b.contactId);
    });
    return out;
  }
}
