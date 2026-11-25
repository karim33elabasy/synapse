import 'package:powersync/powersync.dart';
import 'package:synapse/core/db/cols/ad_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/tables.dart';

const List<Column> _serverStamps = <Column>[
  Column.text(CommonCols.orgId),
  Column.text(CommonCols.createdAt),
  Column.text(CommonCols.updatedAt),
  Column.text(CommonCols.serverReceivedAt),
];

/// Ad spend and the ad-to-cash report (specs/018). Booleans are kept as 0/1.
///
/// - `ad_settings` and `ad_accounts` reach every member (Settings › Ads: state and names, no money, no token);
///   only `ad_settings.send_outcomes` is written here and uploaded through merge_row (reports.money_ads).
/// - `ad_objects`, `ad_spend_days` (the last 13 months) and `ad_fx_rates` reach only members whose role holds
///   reports.money_ads (the owner and the Synapse team); downloaded only.
const List<Table> adTables = <Table>[
  Table(Tables.adSettings, <Column>[
    Column.text(AdSettingsCols.mode),
    Column.text(AdSettingsCols.state),
    Column.text(AdSettingsCols.brokenReason),
    Column.text(AdSettingsCols.datasetId),
    Column.text(AdSettingsCols.datasetName),
    Column.text(AdSettingsCols.pageId),
    Column.integer(AdSettingsCols.sendOutcomes),
    Column.text(AdSettingsCols.sendOutcomesAt),
    Column.text(AdSettingsCols.sendOutcomesBy),
    Column.integer(AdSettingsCols.testMode),
    Column.text(AdSettingsCols.blockedEvents),
    Column.text(AdSettingsCols.sampleVariant),
    Column.text(AdSettingsCols.tokenExpiresAt),
    Column.text(AdSettingsCols.spendUpdatedAt),
    Column.text(AdSettingsCols.lastPullAt),
    Column.text(AdSettingsCols.lastPullState),
    Column.text(CommonCols.orgId),
    Column.text(CommonCols.createdAt),
    Column.text(CommonCols.updatedAt),
    Column.text(CommonCols.createdBy),
    Column.text(CommonCols.updatedBy),
    Column.text(CommonCols.deviceId),
    Column.text(CommonCols.deletedAt),
    Column.text(CommonCols.serverReceivedAt),
  ], trackMetadata: true),
  Table(Tables.adAccounts, <Column>[
    Column.text(AdAccountsCols.metaAccountId),
    Column.text(AdAccountsCols.name),
    Column.text(AdAccountsCols.currency),
    Column.text(AdAccountsCols.timezoneName),
    Column.integer(AdAccountsCols.metaStatus),
    Column.text(AdAccountsCols.state),
    Column.text(AdAccountsCols.connectedAt),
    Column.text(AdAccountsCols.disconnectedAt),
    Column.text(AdAccountsCols.firstPullFrom),
    Column.text(AdAccountsCols.pulledThrough),
    Column.integer(AdAccountsCols.isSample),
    ..._serverStamps,
  ]),
  Table(
    Tables.adObjects,
    <Column>[
      Column.text(AdObjectsCols.accountId),
      Column.text(AdObjectsCols.level),
      Column.text(AdObjectsCols.metaId),
      Column.text(AdObjectsCols.parentMetaId),
      Column.text(AdObjectsCols.name),
      Column.text(AdObjectsCols.firstDay),
      Column.text(AdObjectsCols.lastDay),
      Column.text(AdObjectsCols.removedAtMeta),
      ..._serverStamps,
    ],
    indexes: <Index>[
      Index('ad_objects_level_meta', <IndexedColumn>[
        IndexedColumn(AdObjectsCols.level),
        IndexedColumn(AdObjectsCols.metaId),
      ]),
    ],
  ),
  Table(
    Tables.adSpendDays,
    <Column>[
      Column.text(AdSpendDaysCols.accountId),
      Column.text(AdSpendDaysCols.adMetaId),
      Column.text(AdSpendDaysCols.adsetMetaId),
      Column.text(AdSpendDaysCols.campaignMetaId),
      Column.text(AdSpendDaysCols.day),
      Column.integer(AdSpendDaysCols.spendMinor),
      Column.integer(AdSpendDaysCols.impressions),
      Column.integer(AdSpendDaysCols.clicks),
      Column.integer(AdSpendDaysCols.metaConversations),
      ..._serverStamps,
    ],
    indexes: <Index>[
      Index('ad_spend_days_ad_day', <IndexedColumn>[
        IndexedColumn(AdSpendDaysCols.adMetaId),
        IndexedColumn(AdSpendDaysCols.day),
      ]),
    ],
  ),
  Table(Tables.adFxRates, <Column>[
    Column.text(AdFxRatesCols.month),
    Column.text(AdFxRatesCols.fromCurrency),
    Column.text(AdFxRatesCols.toCurrency),
    Column.integer(AdFxRatesCols.ratePpm),
    Column.text(AdFxRatesCols.note),
    ..._serverStamps,
  ]),
];
