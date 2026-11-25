import 'package:powersync/powersync.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/growth_report_cols.dart';
import 'package:synapse/core/db/tables.dart';

const List<Column> _serverStamps = <Column>[
  Column.text(CommonCols.orgId),
  Column.text(CommonCols.createdAt),
  Column.text(CommonCols.updatedAt),
  Column.text(CommonCols.serverReceivedAt),
];

const List<Column> _deviceStamps = <Column>[
  Column.text(CommonCols.orgId),
  Column.text(CommonCols.createdAt),
  Column.text(CommonCols.updatedAt),
  Column.text(CommonCols.createdBy),
  Column.text(CommonCols.updatedBy),
  Column.text(CommonCols.deviceId),
  Column.text(CommonCols.serverReceivedAt),
];

/// Growth reports (specs/019). Booleans are kept as 0/1, JSON as text.
///
/// - `growth_settings` reaches every member (`clinic` stream); downloaded only.
/// - `growth_months` (`earned` for reports.money_ads, `counts` for reports.growth), `growth_alerts` (by audience)
///   and `growth_weekly_reports` (reports.money_ads) are prepared by the server; a PC writes only an alert's
///   `hidden_until` / `hidden_by`.
/// - `growth_suggestion_marks` (reports.growth) are inserted offline and uploaded through merge_row.
/// - The server-only `wa_quality_readings` never reaches a PC.
const List<Table> growthReportTables = <Table>[
  Table(Tables.growthSettings, <Column>[
    Column.text(GrowthSettingsCols.startDate),
    Column.integer(GrowthSettingsCols.weekStart),
    Column.text(GrowthSettingsCols.thresholds),
    Column.text(GrowthSettingsCols.lastDailyAt),
    Column.text(GrowthSettingsCols.lastDailyDay),
    Column.text(GrowthSettingsCols.monthsPreparedAt),
    ..._serverStamps,
  ]),
  Table(
    Tables.growthMonths,
    <Column>[
      Column.text(GrowthMonthsCols.month),
      Column.text(GrowthMonthsCols.kind),
      Column.text(GrowthMonthsCols.part),
      Column.integer(GrowthMonthsCols.amountMinor),
      Column.integer(GrowthMonthsCols.people),
      Column.text(GrowthMonthsCols.details),
      Column.integer(GrowthMonthsCols.stillCounting),
      Column.text(GrowthMonthsCols.preparedAt),
      ..._serverStamps,
    ],
    indexes: <Index>[
      Index('growth_months_kind_month', <IndexedColumn>[
        IndexedColumn(GrowthMonthsCols.kind),
        IndexedColumn(GrowthMonthsCols.month),
      ]),
    ],
  ),
  Table(
    Tables.growthAlerts,
    <Column>[
      Column.text(GrowthAlertsCols.kind),
      Column.text(GrowthAlertsCols.audience),
      Column.text(GrowthAlertsCols.subjectKey),
      Column.text(GrowthAlertsCols.subjectLabel),
      Column.text(GrowthAlertsCols.reason),
      Column.text(GrowthAlertsCols.numbers),
      Column.text(GrowthAlertsCols.openedAt),
      Column.text(GrowthAlertsCols.openedDay),
      Column.text(GrowthAlertsCols.lastSeenDay),
      Column.text(GrowthAlertsCols.closedAt),
      Column.text(GrowthAlertsCols.hiddenUntil),
      Column.text(GrowthAlertsCols.hiddenBy),
      ..._deviceStamps,
    ],
    trackMetadata: true,
    indexes: <Index>[
      Index('growth_alerts_kind_closed', <IndexedColumn>[
        IndexedColumn(GrowthAlertsCols.kind),
        IndexedColumn(GrowthAlertsCols.closedAt),
      ]),
    ],
  ),
  Table(
    Tables.growthSuggestionMarks,
    <Column>[
      Column.text(GrowthSuggestionMarksCols.ruleKey),
      Column.text(GrowthSuggestionMarksCols.subjectKey),
      Column.text(GrowthSuggestionMarksCols.mark),
      Column.text(GrowthSuggestionMarksCols.until),
      ..._deviceStamps,
    ],
    trackMetadata: true,
    indexes: <Index>[
      Index('growth_suggestion_marks_rule', <IndexedColumn>[
        IndexedColumn(GrowthSuggestionMarksCols.ruleKey),
        IndexedColumn(CommonCols.createdAt),
      ]),
    ],
  ),
  Table(Tables.growthWeeklyReports, <Column>[
    Column.text(GrowthWeeklyReportsCols.weekStart),
    Column.text(GrowthWeeklyReportsCols.weekEnd),
    Column.text(GrowthWeeklyReportsCols.state),
    Column.text(GrowthWeeklyReportsCols.figures),
    Column.text(GrowthWeeklyReportsCols.alerts),
    Column.text(GrowthWeeklyReportsCols.suggestions),
    Column.text(GrowthWeeklyReportsCols.preparedAt),
    Column.integer(GrowthWeeklyReportsCols.lateEntries),
    ..._serverStamps,
  ]),
];
