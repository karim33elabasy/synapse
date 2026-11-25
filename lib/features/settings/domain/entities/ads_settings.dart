import 'package:equatable/equatable.dart';

/// How Settings › Ads shows the connection (specs/018 ui-contract "Settings › Ads").
enum AdsConnection { notConnected, connected, sample, broken }

/// A Meta ad account connected to the clinic: its name, currency and time zone. No money, no token.
class AdsAccount extends Equatable {
  const AdsAccount({
    required this.metaAccountId,
    required this.name,
    required this.currency,
    required this.timezoneName,
  });

  final String metaAccountId;
  final String name;
  final String currency;
  final String timezoneName;

  @override
  List<Object?> get props => <Object?>[metaAccountId, name, currency, timezoneName];
}

/// The clinic's `ad_settings` row with its connected accounts (specs/018 data-model). Everything is the server's
/// except [sendOutcomes], which the owner (reports.money_ads) changes from a PC through `merge_row`.
class AdsSettings extends Equatable {
  const AdsSettings({
    required this.id,
    this.mode = 'off',
    this.state = 'not_connected',
    this.brokenReason,
    this.datasetName,
    this.datasetId,
    this.sendOutcomes = true,
    this.sendOutcomesChanged = false,
    this.testMode = false,
    this.lastPullAt,
    this.accounts = const <AdsAccount>[],
  });

  /// The reasons a broken connection can have, each with its words on the screen.
  static const List<String> brokenReasons = <String>[
    'token_expired',
    'token_revoked',
    'no_ads_read',
    'no_events_permission',
    'account_not_assigned',
    'dataset_not_found',
  ];

  final String id;

  /// `off`, `sample` or `live`.
  final String mode;

  /// `not_connected`, `connected` or `broken`.
  final String state;
  final String? brokenReason;
  final String? datasetName;
  final String? datasetId;

  /// "Send outcomes to Meta" (FR-037).
  final bool sendOutcomes;

  /// Someone has changed the switch at least once (`send_outcomes_at`). A switch that is off and was never touched
  /// is the Gulf default (decision 2): "Off until you turn it on".
  final bool sendOutcomesChanged;

  /// The Synapse team's test mode (outcomes go to Meta's test page only).
  final bool testMode;
  final DateTime? lastPullAt;
  final List<AdsAccount> accounts;

  AdsConnection get connection {
    if (state == 'broken') {
      return AdsConnection.broken;
    }
    if (state != 'connected' || mode == 'off' || accounts.isEmpty) {
      return AdsConnection.notConnected;
    }
    return mode == 'sample' ? AdsConnection.sample : AdsConnection.connected;
  }

  /// The Gulf line under the switch.
  bool get offUntilTurnedOn => !sendOutcomes && !sendOutcomesChanged;

  AdsSettings withSendOutcomes(bool on) => AdsSettings(
    id: id,
    mode: mode,
    state: state,
    brokenReason: brokenReason,
    datasetName: datasetName,
    datasetId: datasetId,
    sendOutcomes: on,
    sendOutcomesChanged: true,
    testMode: testMode,
    lastPullAt: lastPullAt,
    accounts: accounts,
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    mode,
    state,
    brokenReason,
    datasetName,
    datasetId,
    sendOutcomes,
    sendOutcomesChanged,
    testMode,
    lastPullAt,
    accounts,
  ];
}
