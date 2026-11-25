/// Columns of ad spend and the ad-to-cash report (specs/018). Never write a column name as a literal elsewhere.
library;

/// One row per clinic: the connection's state, the dataset, the owner's "send outcomes" switch and the last pull.
/// Only `send_outcomes` is written by a PC (merge_row, reports.money_ads); everything else by the server.
abstract class AdSettingsCols {
  static const String mode = 'mode';
  static const String state = 'state';
  static const String brokenReason = 'broken_reason';
  static const String datasetId = 'dataset_id';
  static const String datasetName = 'dataset_name';
  static const String pageId = 'page_id';
  static const String sendOutcomes = 'send_outcomes';
  static const String sendOutcomesAt = 'send_outcomes_at';
  static const String sendOutcomesBy = 'send_outcomes_by';
  static const String testMode = 'test_mode';
  static const String blockedEvents = 'blocked_events';
  static const String sampleVariant = 'sample_variant';
  static const String tokenExpiresAt = 'token_expires_at';
  static const String spendUpdatedAt = 'spend_updated_at';
  static const String lastPullAt = 'last_pull_at';
  static const String lastPullState = 'last_pull_state';
}

/// A Meta ad account connected to the clinic. No money and no token.
abstract class AdAccountsCols {
  static const String metaAccountId = 'meta_account_id';
  static const String name = 'name';
  static const String currency = 'currency';
  static const String timezoneName = 'timezone_name';
  static const String metaStatus = 'meta_status';
  static const String state = 'state';
  static const String connectedAt = 'connected_at';
  static const String disconnectedAt = 'disconnected_at';
  static const String firstPullFrom = 'first_pull_from';
  static const String pulledThrough = 'pulled_through';
  static const String isSample = 'is_sample';
}

/// A campaign, ad set or ad as Meta names it on the last pull (reports.money_ads only).
abstract class AdObjectsCols {
  static const String accountId = 'account_id';
  static const String level = 'level';
  static const String metaId = 'meta_id';
  static const String parentMetaId = 'parent_meta_id';
  static const String name = 'name';
  static const String firstDay = 'first_day';
  static const String lastDay = 'last_day';
  static const String removedAtMeta = 'removed_at_meta';
}

/// Spend per ad per ad-account day, in integer minor units of the account's currency (reports.money_ads only;
/// the last 13 months on a PC).
abstract class AdSpendDaysCols {
  static const String accountId = 'account_id';
  static const String adMetaId = 'ad_meta_id';
  static const String adsetMetaId = 'adset_meta_id';
  static const String campaignMetaId = 'campaign_meta_id';
  static const String day = 'day';
  static const String spendMinor = 'spend_minor';
  static const String impressions = 'impressions';
  static const String clicks = 'clicks';
  static const String metaConversations = 'meta_conversations';
}

/// The monthly rate from the ad account's currency to the clinic's, × 1,000,000 per minor unit (reports.money_ads
/// only; entered by the Synapse team).
abstract class AdFxRatesCols {
  static const String month = 'month';
  static const String fromCurrency = 'from_currency';
  static const String toCurrency = 'to_currency';
  static const String ratePpm = 'rate_ppm';
  static const String note = 'note';
}
