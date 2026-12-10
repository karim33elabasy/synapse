import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/growth/data/dashboard_sql.dart';
import 'package:synapse/features/growth/data/funnel_sql.dart';
import 'package:synapse/features/growth/data/local_growth_datasource.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/rules/dashboard_rules.dart';
import 'package:synapse/features/growth/domain/rules/funnel_rules.dart';

/// The facts of the Growth dashboard and funnel on this PC (specs/019 T021, T026), read from the synced tables with
/// `DashboardSql` / `FunnelSql`; the counting is in `DashboardRules` / `FunnelRules`. Works offline. Throws; the
/// repository maps errors.
class LocalDashboardDatasource {
  const LocalDashboardDatasource({required this.db});

  final AppDatabase db;

  static int _int(Object? v) =>
      v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0);

  static bool _bool(Object? v) => _int(v) == 1;

  static String? _text(Object? v) {
    final String s = (v as String?)?.trim() ?? '';
    return s.isEmpty ? null : s;
  }

  static DateTime? _at(Object? v) => DateTime.tryParse(_text(v) ?? '')?.toUtc();

  /// A SQLite julian day number as a UTC instant (to the millisecond).
  static DateTime? _jd(Object? v) {
    if (v is! num) {
      return null;
    }
    final int ms = ((v.toDouble() - 2440587.5) * 86400000).round();
    return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  /// Again whenever a table the dashboard or the funnel reads changes.
  Stream<void> watchChanges() => db.watch(DashboardSql.changes).map((_) {});

  /// `?1`, `?2` the period's instants, `?3` now (only when a branch follows as `?4`: SQLite wants exactly as
  /// many values as the highest number used).
  List<Object?> _args(GrowthPeriod p, String zone, DateTime now, String? branch) => <Object?>[
    LocalGrowthDatasource.midnight(p.from, zone),
    LocalGrowthDatasource.midnight(DateTime(p.to.year, p.to.month, p.to.day + 1), zone),
    if (branch != null) now.toUtc().toIso8601String(),
    ?branch,
  ];

  static LeadFact _lead(DbRow r) {
    final bool unknown = r['kind'] == 'unknown';
    final String? adId = _text(r['ad_id']);
    return LeadFact(
      contactId: r['cid']! as String,
      at: _at(r['at']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      source: unknown
          ? LeadSource.unknown
          : LeadFact.sourceOf(adId: adId, sourceType: _text(r['source_type'])),
      adId: adId,
      campaignId: _text(r['campaign']),
      phone: _text(r['phone']),
    );
  }

  Future<List<LeadFact>> leads(
    GrowthPeriod p,
    String zone,
    DateTime now, {
    String? branchId,
  }) async => <LeadFact>[
    for (final DbRow r in await db.getAll(
      DashboardSql.leads(branch: branchId != null),
      _args(p, zone, now, branchId),
    ))
      _lead(r),
  ];

  Future<List<BookingFact>> bookings(
    GrowthPeriod p,
    String zone,
    DateTime now, {
    String? branchId,
  }) async => <BookingFact>[
    for (final DbRow r in await db.getAll(
      DashboardSql.bookings(branch: branchId != null),
      _args(p, zone, now, branchId),
    ))
      BookingFact(
        contactId: _text(r['cid']) ?? '',
        status: _text(r['status']) ?? '',
        existing: _bool(r['existing']),
        phone: _text(r['phone']),
      ),
  ];

  Future<List<ArrivalFact>> arrivals(
    GrowthPeriod p,
    String zone,
    DateTime now, {
    String? branchId,
  }) async => <ArrivalFact>[
    for (final DbRow r in await db.getAll(
      DashboardSql.arrivals(branch: branchId != null),
      _args(p, zone, now, branchId),
    ))
      ArrivalFact(
        contactId: r['cid']! as String,
        existing: _bool(r['existing']),
        phone: _text(r['phone']),
      ),
  ];

  /// The recall runs of [p] (which may span several periods side by side: the rules cut each one), leaving out
  /// those whose person booked after the entry and before [pruneBefore] (default: [now]), which no period counts.
  Future<List<RecallRunFact>> recallRuns(
    GrowthPeriod p,
    String zone,
    DateTime now, {
    String? branchId,
    DateTime? pruneBefore,
  }) async => <RecallRunFact>[
    for (final DbRow r in await db.getAll(
      DashboardSql.recallRuns(branch: branchId != null),
      // `?3` and `?4` are not in the text when there is no branch; SQLite wants a value for each number up to `?5`.
      <Object?>[
        LocalGrowthDatasource.midnight(p.from, zone),
        LocalGrowthDatasource.midnight(DateTime(p.to.year, p.to.month, p.to.day + 1), zone),
        now.toUtc().toIso8601String(),
        branchId,
        (pruneBefore ?? now).toUtc().toIso8601String(),
      ],
    ))
      if (_at(r['entered_at']) != null)
        RecallRunFact(
          contactId: r['cid']! as String,
          enteredAt: _at(r['entered_at'])!,
          endedAt: _at(r['ended_at']),
          status: _text(r['status']) ?? '',
          reportGroup: _text(r['report_group']) ?? 'care',
          reached: _bool(r['reached']),
          isTest: _bool(r['is_test']),
          firstBookingAt: _at(r['booked_at']),
          phone: _text(r['phone']),
        ),
  ];

  Future<List<ReplyFact>> replies(
    GrowthPeriod p,
    String zone,
    DateTime now, {
    String? branchId,
  }) async => <ReplyFact>[
    for (final DbRow r in await db.getAll(
      DashboardSql.replies(branch: branchId != null),
      _args(p, zone, now, branchId),
    ))
      if (_jd(r['asked']) != null)
        ReplyFact(
          askedAt: _jd(r['asked'])!,
          repliedAt: _jd(r['replied']),
          limitMinutes: _int(r['lim']),
        ),
  ];

  /// Conversations waiting now and those past their reply limit.
  Future<(int, int)> waiting(DateTime now, {String? branchId}) async {
    final List<Object?> args = <Object?>[null, null, now.toUtc().toIso8601String(), ?branchId];
    final DbRow? r = await db.getOptional(DashboardSql.waiting(branch: branchId != null), args);
    return (_int(r?['waiting']), _int(r?['late']));
  }

  /// Planned services' list price, and the plans without a service.
  Future<(int, int)> planned({String? branchId}) async {
    final DbRow? r = await db.getOptional(DashboardSql.planned, <Object?>[branchId]);
    return (_int(r?['planned']), _int(r?['without_item']));
  }

  Future<WhatsAppHealth?> whatsApp() async {
    final DbRow? r = await db.getOptional(DashboardSql.whatsApp);
    if (r == null) {
      return null;
    }
    return WhatsAppHealth(
      quality: _text(r['quality']),
      messagingLimit: _text(r['messaging_limit']),
      checkedAt: _at(r['checked_at']),
      connected: r['status'] == 'connected',
    );
  }

  /// The funnel's cohort with what each person reached.
  Future<List<FunnelFact>> funnel(
    GrowthPeriod p,
    String zone,
    DateTime now, {
    String? branchId,
  }) async {
    final List<FunnelFact> out = <FunnelFact>[];
    for (final DbRow r in await db.getAll(
      FunnelSql.cohort(branch: branchId != null),
      _args(p, zone, now, branchId),
    )) {
      final List<String>? lost = _text(r['lost'])?.split('|');
      final DateTime? lostAt = lost == null || lost.length < 2 ? null : _at(lost[1]);
      final DateTime? lastBooked = _jd(r['last_booked_j']);
      out.add(
        FunnelFact(
          lead: _lead(r),
          talked: _bool(r['talked']),
          ready: _bool(r['ready']),
          bookedAt: _at(r['booked_at']),
          arrived: _bool(r['arrived']),
          paidNetMinor: _int(r['paid']),
          lostCode: lost?.first,
          lostAt: lostAt,
          bookedAfterLost: lostAt != null && lastBooked != null && !lastBooked.isBefore(lostAt),
          stopped: _bool(r['stopped']),
          cantReach: _bool(r['cant_reach']),
          lastActivity: _jd(r['last_j']),
          aiConcern: _bool(r['ai']),
        ),
      );
    }
    return out;
  }
}
