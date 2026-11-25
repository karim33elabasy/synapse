import 'package:equatable/equatable.dart';

/// The alert kinds of FR-031 and the weekly notice.
enum GrowthAlertKind { adNoResult, lateMessages, noshowRising, tracking, waQuality, weeklyReady }

/// One alert (`growth_alerts`), of the member's audience only.
class GrowthAlert extends Equatable {
  const GrowthAlert({
    required this.id,
    required this.kind,
    required this.moneyAds,
    required this.subjectKey,
    required this.openedDay,
    this.subjectLabel,
    this.reason,
    this.numbers = const <String, Object?>{},
    this.closedAt,
    this.hiddenUntil,
    this.checkedHere = false,
  });

  final String id;
  final GrowthAlertKind kind;

  /// The audience: true for reports.money_ads alerts.
  final bool moneyAds;
  final String subjectKey;
  final String? subjectLabel;
  final String? reason;
  final Map<String, Object?> numbers;
  final DateTime openedDay;
  final DateTime? closedAt;
  final DateTime? hiddenUntil;

  /// Found by this PC from its own data, not yet written by the server (research R19).
  final bool checkedHere;

  bool isShown(DateTime now) =>
      closedAt == null && (hiddenUntil == null || !hiddenUntil!.isAfter(now));

  @override
  List<Object?> get props => <Object?>[
    id,
    kind,
    moneyAds,
    subjectKey,
    openedDay,
    reason,
    numbers,
    closedAt,
    hiddenUntil,
    checkedHere,
  ];
}
