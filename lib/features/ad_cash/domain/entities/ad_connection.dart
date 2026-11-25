import 'package:equatable/equatable.dart';

/// The clinic's ad connection as the report needs it (specs/018 ui-contract "States"): the mode and state, when
/// spend last arrived, the accounts' currency and zone, and the clinic's own currency and zone.
class AdConnection extends Equatable {
  const AdConnection({
    this.mode = 'off',
    this.state = 'not_connected',
    this.spendUpdatedAt,
    this.accountCurrencies = const <String>[],
    this.accountZones = const <String>[],
    this.clinicCurrency = 'EGP',
    this.clinicZone = 'Africa/Cairo',
  });

  /// `off`, `sample` or `live`.
  final String mode;

  /// `not_connected`, `connected` or `broken`.
  final String state;
  final DateTime? spendUpdatedAt;
  final List<String> accountCurrencies;
  final List<String> accountZones;
  final String clinicCurrency;
  final String clinicZone;

  /// No ad account at all: the report shows its empty state.
  bool get isConnected => mode != 'off' && accountCurrencies.isNotEmpty;
  bool get isSample => mode == 'sample';
  bool get isBroken => state == 'broken';

  /// Spend older than 36 hours (or never) on a connected clinic: the report shows its warning banner (FR-041).
  bool isStale(DateTime nowUtc) =>
      isConnected && (spendUpdatedAt == null || nowUtc.difference(spendUpdatedAt!).inHours > 36);

  /// The ad account's zone when it differs from the clinic's (the report's muted line).
  String? get otherZone {
    for (final String z in accountZones) {
      if (z != clinicZone) {
        return z;
      }
    }
    return null;
  }

  @override
  List<Object?> get props => <Object?>[
    mode,
    state,
    spendUpdatedAt,
    accountCurrencies,
    accountZones,
    clinicCurrency,
    clinicZone,
  ];
}
