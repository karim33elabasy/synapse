import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_connection.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_row.dart';
import 'package:synapse/features/ad_cash/domain/repo/ad_cash_repo.dart';
import 'package:synapse/features/growth/data/local_dashboard_datasource.dart';
import 'package:synapse/features/growth/data/local_growth_datasource.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/entities/funnel_result.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/rules/dashboard_rules.dart';
import 'package:synapse/features/growth/domain/rules/funnel_rules.dart';
import 'package:synapse/features/growth/domain/rules/horizons.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/reports_repo.dart';
import 'package:synapse/features/reports/domain/specs/cash_debt_specs.dart';
import 'package:synapse/features/reports/domain/specs/income_specs.dart';

/// Works out the Growth dashboard and the funnel on this PC (specs/019 T021, T026, research R6, R11, R12). Revenue
/// and debts come through the Reports domain (the Income and Debts reports' own figures, FR-018), spend and ROAS
/// through 018's [AdCashRepo]; recall-not-booked and reply times beyond the PC's horizons are asked online
/// ([online], `growth_report`'s dashboard) or shown as a dash "this period needs the internet".
class DashboardAssembler {
  const DashboardAssembler({
    required this.local,
    required this.growth,
    required this.adCash,
    required this.reports,
    required this.online,
  });

  final LocalDashboardDatasource local;
  final LocalGrowthDatasource growth;
  final AdCashRepo adCash;
  final ReportsRepo reports;

  /// `growth_report(period, ['dashboard'])` online; throws offline.
  final Future<Map<String, dynamic>> Function(GrowthPeriod period, String? branchId) online;

  static DateTime _utc(String iso) => DateTime.parse(iso).toUtc();

  /// The recall runs both periods need, read once (the rules cut each period's own): null when neither period's
  /// runs are on this PC. Started by the caller before the rest, so it reads while the other figures do.
  Future<List<RecallRunFact>?> _recallRuns(
    List<GrowthPeriod> periods,
    GrowthClinic c,
    DateTime today,
    DateTime now,
    String? branchId,
  ) async {
    final List<GrowthPeriod> here = <GrowthPeriod>[
      for (final GrowthPeriod p in periods)
        if (GrowthHorizons.sourceFor(GrowthFigure.recall, p, today, online: false) ==
            FigureSource.pc)
          p,
    ];
    if (here.isEmpty) {
      return null;
    }
    DateTime from = here.first.from;
    DateTime to = here.first.to;
    DateTime until = _until(here.first, c, now);
    for (final GrowthPeriod p in here.skip(1)) {
      from = p.from.isBefore(from) ? p.from : from;
      to = p.to.isAfter(to) ? p.to : to;
      final DateTime u = _until(p, c, now);
      until = u.isBefore(until) ? u : until;
    }
    return local.recallRuns(
      GrowthPeriod(from: from, to: to),
      c.zone,
      now,
      branchId: branchId,
      pruneBefore: until,
    );
  }

  /// The instant a period counts bookings up to: its end, or now when it is not over.
  static DateTime _until(GrowthPeriod p, GrowthClinic c, DateTime now) {
    final DateTime to = _utc(
      LocalGrowthDatasource.midnight(DateTime(p.to.year, p.to.month, p.to.day + 1), c.zone),
    );
    return now.isBefore(to) ? now : to;
  }

  Future<PeriodFigures> _figures(
    GrowthPeriod p,
    GrowthClinic c,
    DateTime today,
    DateTime now,
    String? branchId,
    Future<List<RecallRunFact>?> runs,
  ) async {
    final bool runsHere =
        GrowthHorizons.sourceFor(GrowthFigure.recall, p, today, online: false) == FigureSource.pc;
    final bool messagesHere =
        GrowthHorizons.sourceFor(GrowthFigure.messages, p, today, online: false) == FigureSource.pc;
    final DateTime from = _utc(LocalGrowthDatasource.midnight(p.from, c.zone));
    final DateTime to = _utc(
      LocalGrowthDatasource.midnight(DateTime(p.to.year, p.to.month, p.to.day + 1), c.zone),
    );
    return DashboardRules.figures(
      leads: await local.leads(p, c.zone, now, branchId: branchId),
      bookings: await local.bookings(p, c.zone, now, branchId: branchId),
      arrivals: await local.arrivals(p, c.zone, now, branchId: branchId),
      testDigits: c.testDigits,
      recall: runsHere
          ? DashboardRules.recallPeople(
              (await runs)!,
              c.testDigits,
              fromUtc: from,
              toUtc: to,
              now: now,
            )
          : null,
      replies: messagesHere
          ? DashboardRules.replies(await local.replies(p, c.zone, now, branchId: branchId), now)
          : null,
    );
  }

  static int? _int(Object? v) => v is num ? v.toInt() : null;

  /// The Reports domain's total of [spec]'s column [key] for the clinic days [from]–[to]; null when unreadable.
  Future<int?> _reportSum(
    ReportSpec<Object?> spec,
    String key,
    DateTime from,
    DateTime to,
    String? branchId,
  ) async {
    final Either<Failure, ReportTable> t = await reports
        .watchTable(spec, ReportFilter(period: ReportPeriod.custom(from, to), branchId: branchId))
        .first;
    return t.fold((_) => null, (ReportTable x) => x.sum(key));
  }

  /// 018's account spend (clinic currency) and ROAS of a period; null when ads are not connected.
  Future<(TileValue, TileValue)> _ads(GrowthPeriod p, GrowthPeriod prev) async {
    final Either<Failure, AdConnection> c = await adCash.watchConnection().first;
    if (!c.fold((_) => false, (AdConnection x) => x.isConnected)) {
      return (
        const TileValue.dash(TileDash.adsNotConnected),
        const TileValue.dash(TileDash.adsNotConnected),
      );
    }
    Future<AdFigures?> of(GrowthPeriod x) async =>
        (await adCash.watchReport(AdReportFilter(from: x.from, to: x.to)).first).fold(
          (_) => null,
          (AdReport r) => r.account,
        );
    final List<AdFigures?> ab = await Future.wait<AdFigures?>(<Future<AdFigures?>>[
      of(p),
      of(prev),
    ]);
    final AdFigures? a = ab[0];
    final AdFigures? b = ab[1];
    return (
      TileValue(current: a?.spendClinicMinor, previous: b?.spendClinicMinor),
      TileValue(current: a?.roasX1000, previous: b?.roasX1000),
    );
  }

  Future<DashboardTiles> dashboard(
    GrowthPeriod period, {
    String? branchId,
    required bool money,
  }) async {
    final GrowthClinic c = await growth.clinic();
    final DateTime now = growth.clock.now().toUtc();
    final DateTime today = growth.today(c.zone);
    final GrowthPeriod prev = period.previous();
    // The independent pieces are read side by side (PowerSync reads on its pool); Future.wait passes the first
    // error on as it is.
    final Future<List<RecallRunFact>?> runs = _recallRuns(
      <GrowthPeriod>[period, prev],
      c,
      today,
      now,
      branchId,
    );
    // Both periods await it; this listener only keeps an error from being "unhandled" when neither gets there.
    unawaited(runs.then((_) {}, onError: (Object _) {}));
    final List<Object?> got = await Future.wait<Object?>(<Future<Object?>>[
      _figures(period, c, today, now, branchId, runs),
      _figures(prev, c, today, now, branchId, runs),
      if (money)
        _ads(period, prev)
      else
        Future<Object?>.value((const TileValue(), const TileValue())),
      _reportSum(const IncomeSpec(), 'income', period.from, period.to, branchId),
      _reportSum(const IncomeSpec(), 'income', prev.from, prev.to, branchId),
      _reportSum(const DebtsSpec(), 'owed', today, today, branchId),
      local.waiting(now, branchId: branchId),
      local.planned(branchId: branchId),
      local.whatsApp(),
    ]);
    PeriodFigures a = got[0]! as PeriodFigures;
    PeriodFigures b = got[1]! as PeriodFigures;
    final (TileValue spend, TileValue roas) = got[2]! as (TileValue, TileValue);
    final int? revenue = got[3] as int?;
    final int? revenueBefore = got[4] as int?;
    final int? debts = got[5] as int?;
    final (int waiting, int late) = got[6]! as (int, int);
    final (int planned, int withoutItem) = got[7]! as (int, int);
    final WhatsAppHealth? whatsApp = got[8] as WhatsAppHealth?;
    int? lateBefore = b.lateSharePermille;
    // What the PC does not hold (runs beyond 80 days, messages beyond 30) comes from the server (R6).
    if (a.recallNotBooked == null ||
        b.recallNotBooked == null ||
        !a.repliesKnown ||
        !b.repliesKnown) {
      try {
        final Map<String, dynamic> d =
            (await online(period, branchId))['dashboard'] as Map<String, dynamic>? ??
            <String, dynamic>{};
        final Map<String, dynamic> recall =
            d['recall_not_booked'] as Map<String, dynamic>? ?? <String, dynamic>{};
        final Map<String, dynamic> un =
            d['unanswered'] as Map<String, dynamic>? ?? <String, dynamic>{};
        a = PeriodFigures(
          leadsBySource: a.leadsBySource,
          bookings: a.bookings,
          bookingsNew: a.bookingsNew,
          bookingsCancelled: a.bookingsCancelled,
          arrivals: a.arrivals,
          arrivalsNew: a.arrivalsNew,
          recallNotBooked: a.recallNotBooked ?? _int(recall['this']),
          leadIds: a.leadIds,
          recallIds: a.recallIds,
          lateSharePermille: a.repliesKnown ? a.lateSharePermille : _int(un['late_share_permille']),
          medianReplyMinutes: a.repliesKnown
              ? a.medianReplyMinutes
              : _int(un['median_first_reply_minutes']),
        );
        b = PeriodFigures(recallNotBooked: b.recallNotBooked ?? _int(recall['before']));
        lateBefore ??= _int(un['late_share_before_permille']);
      } on Object {
        // Offline or refused: those tiles keep their dash ("this period needs the internet").
      }
    }
    TileValue tile(int? x, int? y) => x == null
        ? const TileValue.dash(TileDash.needsInternet)
        : TileValue(current: x, previous: y);
    return DashboardTiles(
      leads: TileValue(current: a.leads, previous: b.leads),
      leadsBySource: a.leadsBySource,
      bookings: TileValue(current: a.bookings, previous: b.bookings),
      bookingsNew: a.bookingsNew,
      bookingsExisting: a.bookings - a.bookingsNew,
      bookingsCancelled: a.bookingsCancelled,
      arrivals: TileValue(current: a.arrivals, previous: b.arrivals),
      arrivalsNew: a.arrivalsNew,
      arrivalsExisting: a.arrivals - a.arrivalsNew,
      revenueMinor: tile(revenue, revenueBefore),
      spendMinor: money ? spend : null,
      roasX1000: money ? roas : null,
      debtsMinor: debts,
      plannedMinor: planned,
      plannedWithoutItem: withoutItem,
      recallNotBooked: tile(a.recallNotBooked, b.recallNotBooked),
      waitingNow: waiting,
      lateNow: late,
      lateShare: a.lateSharePermille == null && !a.repliesKnown
          ? const TileValue.dash(TileDash.needsInternet)
          : TileValue(current: a.lateSharePermille, previous: lateBefore),
      medianReplyMinutes: a.medianReplyMinutes,
      whatsApp: whatsApp,
      branchChosen: branchId != null,
      leadIds: a.leadIds,
      recallIds: a.recallIds,
    );
  }

  /// The funnel of [period]'s leads on this PC (all the history it needs is synced; AI concerns from the
  /// conversations of the last 30 days).
  Future<FunnelResult> funnel(GrowthPeriod period, FunnelFilter filter, {String? branchId}) async {
    final GrowthClinic c = await growth.clinic();
    final GrowthSettings s = await growth.settings();
    final DateTime now = growth.clock.now().toUtc();
    return FunnelRules.compute(
      await local.funnel(period, c.zone, now, branchId: branchId),
      filter,
      testDigits: c.testDigits,
      today: growth.today(c.zone),
      clinicDate: (DateTime utc) => ClinicTime.at(utc, c.zone).date,
      quietDays: s.threshold('went_quiet_days').toInt(),
    );
  }
}
