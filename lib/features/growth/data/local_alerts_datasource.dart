import 'dart:convert';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/appointment_states.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/growth_report_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/features/growth/data/local_dashboard_datasource.dart';
import 'package:synapse/features/growth/data/local_growth_datasource.dart';
import 'package:synapse/features/growth/domain/entities/growth_alert.dart';
import 'package:synapse/features/growth/domain/entities/growth_period.dart';
import 'package:synapse/features/growth/domain/entities/growth_settings.dart';
import 'package:synapse/features/growth/domain/rules/alert_rules.dart';

/// The Growth alerts on this PC (specs/019 T034): the server's synced rows (`growth_alerts`, only the member's
/// audiences arrive) and the two conditions the PC checks itself (`GrowthAlertRules`), and hiding one for the
/// clinic's `hide_alert_days` (written offline; `merge_row` keeps who and caps the date). Throws; the repository
/// maps errors.
class LocalAlertsDatasource {
  const LocalAlertsDatasource({required this.db, required this.growth, required this.dashboard});

  final AppDatabase db;
  final LocalGrowthDatasource growth;
  final LocalDashboardDatasource dashboard;

  static const String _rows =
      'SELECT * FROM ${Tables.growthAlerts} WHERE ${GrowthAlertsCols.closedAt} IS NULL '
      'OR julianday(${GrowthAlertsCols.closedAt}) > julianday(?1) ORDER BY ${GrowthAlertsCols.openedAt} DESC';

  static const String _due =
      'SELECT date AS d, status = \'no_show\' AS ns FROM ${Tables.appointments} '
      "WHERE ${CommonCols.deletedAt} IS NULL AND status NOT IN ('cancelled', '${ApptStates.requested}') "
      'AND date >= ?1 AND date <= ?2';

  static const String _first =
      'SELECT MIN(date) AS d FROM ${Tables.appointments} '
      "WHERE ${CommonCols.deletedAt} IS NULL AND status NOT IN ('cancelled', '${ApptStates.requested}')";

  static const String _changes =
      'SELECT (SELECT COUNT(*) FROM ${Tables.growthAlerts}) + (SELECT MAX(julianday(${CommonCols.updatedAt})) '
      'FROM ${Tables.growthAlerts}) + (SELECT COUNT(*) FROM ${Tables.appointments}) '
      '+ (SELECT COUNT(*) FROM ${Tables.messages}) AS n';

  static DateTime? _at(Object? v) => DateTime.tryParse((v as String?) ?? '')?.toUtc();

  static DateTime? _day(Object? v) {
    final DateTime? d = DateTime.tryParse((v as String?) ?? '');
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }

  static String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Stream<void> watchChanges() => db.watch(_changes).map((_) {});

  static GrowthAlert? fromRow(DbRow r) {
    final GrowthAlertKind? kind = GrowthAlertRules.kindOf(r[GrowthAlertsCols.kind]);
    if (kind == null) {
      return null;
    }
    Map<String, Object?> numbers = const <String, Object?>{};
    try {
      final Object? n = r[GrowthAlertsCols.numbers];
      final Object? decoded = n is String && n.isNotEmpty ? jsonDecode(n) : null;
      if (decoded is Map<String, Object?>) {
        numbers = decoded;
      }
    } on FormatException {
      numbers = const <String, Object?>{};
    }
    return GrowthAlert(
      id: r[CommonCols.id]! as String,
      kind: kind,
      moneyAds: r[GrowthAlertsCols.audience] == 'money_ads',
      subjectKey: (r[GrowthAlertsCols.subjectKey] as String?) ?? '',
      subjectLabel: r[GrowthAlertsCols.subjectLabel] as String?,
      reason: r[GrowthAlertsCols.reason] as String?,
      numbers: numbers,
      openedDay: _day(r[GrowthAlertsCols.openedDay]) ?? DateTime(2000),
      closedAt: _at(r[GrowthAlertsCols.closedAt]),
      hiddenUntil: _at(r[GrowthAlertsCols.hiddenUntil]),
    );
  }

  /// The alerts to show now for a member with [money] (reports.money_ads) and [reportsGrowth] (reports.growth).
  Future<List<GrowthAlert>> alerts({required bool money, required bool reportsGrowth}) async {
    final GrowthClinic c = await growth.clinic();
    final GrowthSettings s = await growth.settings();
    final DateTime now = growth.clock.now().toUtc();
    final DateTime today = growth.today(c.zone);
    final DateTime yesterday = DateTime(today.year, today.month, today.day - 1);
    final Map<String, num> t = <String, num>{...GrowthSettings.defaults, ...s.thresholds};
    final List<GrowthAlert> server = <GrowthAlert>[
      for (final DbRow r in await db.getAll(_rows, <Object?>[
        now.subtract(const Duration(days: 2)).toIso8601String(),
      ]))
        ?fromRow(r),
    ];
    final List<GrowthAlert> here = <GrowthAlert>[];
    if (reportsGrowth) {
      final GrowthAlert? late = GrowthAlertRules.lateMessages(
        await dashboard.replies(GrowthPeriod(from: yesterday, to: yesterday), c.zone, now),
        yesterday,
        now,
        t,
        minuteOfDay: (DateTime utc) => ClinicTime.at(utc, c.zone).minutes,
      );
      final int window = t['noshow_window_days']!.toInt();
      final DateTime from = DateTime(
        yesterday.year,
        yesterday.month,
        yesterday.day - window - 7 * t['noshow_base_weeks']!.toInt(),
      );
      final DateTime? first = _day((await db.getOptional(_first))?['d']);
      final GrowthAlert? noShow = GrowthAlertRules.noShows(
        <DueAppointmentFact>[
          if (first != null && first.isBefore(from)) DueAppointmentFact(date: first, noShow: false),
          for (final DbRow r in await db.getAll(_due, <Object?>[_iso(from), _iso(yesterday)]))
            if (_day(r['d']) case final DateTime d)
              DueAppointmentFact(date: d, noShow: r['ns'] == 1),
        ],
        yesterday,
        t,
      );
      here.addAll(<GrowthAlert>[?late, ?noShow]);
    }
    return GrowthAlertRules.shown(
      server,
      here,
      now,
      yesterday,
      money: money,
      growth: reportsGrowth,
    );
  }

  /// Hides [id] for the clinic's `hide_alert_days` (or shows it again when [hide] is false).
  Future<void> hide(String id, {required bool hide}) async {
    final GrowthSettings s = await growth.settings();
    final DateTime until = growth.clock.now().toUtc().add(
      Duration(days: s.threshold('hide_alert_days').toInt()),
    );
    await db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.growthAlerts, id, <String, Object?>{
        GrowthAlertsCols.hiddenUntil: hide ? until.toIso8601String() : null,
      });
    });
  }
}
