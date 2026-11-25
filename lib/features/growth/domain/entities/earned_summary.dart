import 'package:equatable/equatable.dart';

/// The three parts of "Synapse earned you" (specs/019 FR-009 to FR-012), in the order they are tried.
enum EarnedPart {
  ads('ads'),
  flowsNew('flows_new'),
  broughtBack('brought_back');

  const EarnedPart(this.key);

  /// The server's and the prepared months' name of the part.
  final String key;

  static EarnedPart? of(String? key) {
    for (final EarnedPart p in values) {
      if (p.key == key) {
        return p;
      }
    }
    return null;
  }
}

/// One part's figure for a period: net money (may be negative after refunds), the people behind it and whether its
/// window is still open.
class EarnedFigure extends Equatable {
  const EarnedFigure({required this.amountMinor, required this.people, this.stillCounting = false});

  static const EarnedFigure zero = EarnedFigure(amountMinor: 0, people: 0);

  final int amountMinor;
  final int people;
  final bool stillCounting;

  @override
  List<Object?> get props => <Object?>[amountMinor, people, stillCounting];
}

/// How the message cost was converted (research R9).
enum MessageRate {
  /// No message cost in the period.
  none,

  /// Each month with a cost used its own rate.
  ofTheMonth,

  /// At least one month used an earlier month's rate ("last month's rate").
  lastMonth,

  /// A month with a cost has no rate at all: the cost is in dollars only and "after spending" is a dash.
  missing,
}

/// "Synapse earned you" for one period: the parts, the total, and (reports.money_ads) what was spent.
class EarnedSummary extends Equatable {
  const EarnedSummary({
    required this.parts,
    required this.totalPeople,
    this.nets = const <EarnedPart, Map<String, int>>{},
    this.spendAdsMinor,
    this.messageCostMinor,
    this.messageUsdMicro = 0,
    this.messageRate = MessageRate.none,
    this.adsConnected = true,
  });

  static const EarnedSummary empty = EarnedSummary(
    parts: <EarnedPart, EarnedFigure>{},
    totalPeople: 0,
    spendAdsMinor: 0,
    messageCostMinor: 0,
  );

  final Map<EarnedPart, EarnedFigure> parts;

  /// Distinct people over the parts (one person in two parts counts once).
  final int totalPeople;

  /// Each counted person's net per part (contact id → minor units), so periods can be joined exactly (R8).
  final Map<EarnedPart, Map<String, int>> nets;

  /// Ad spend of the period in the clinic's currency; null when a month has no rate.
  final int? spendAdsMinor;

  /// Null when no USD rate exists yet ([messageRate] missing).
  final int? messageCostMinor;
  final int messageUsdMicro;
  final MessageRate messageRate;

  /// False when the clinic has no ad connection (the spend line says so instead of 0).
  final bool adsConnected;

  EarnedFigure part(EarnedPart p) => parts[p] ?? EarnedFigure.zero;

  int get totalMinor => parts.values.fold(0, (int a, EarnedFigure f) => a + f.amountMinor);

  bool get stillCounting => parts.values.any((EarnedFigure f) => f.stillCounting);

  /// Ad spend and message cost together; null while either is unknown.
  int? get spentMinor =>
      spendAdsMinor == null || messageCostMinor == null ? null : spendAdsMinor! + messageCostMinor!;

  /// The total after ad spend and message cost; null while a cost is unknown.
  int? get afterSpendMinor => spentMinor == null ? null : totalMinor - spentMinor!;

  @override
  List<Object?> get props => <Object?>[
    parts,
    totalPeople,
    nets,
    spendAdsMinor,
    messageCostMinor,
    messageUsdMicro,
    messageRate,
    adsConnected,
  ];
}

/// One month of "Synapse earned you" for the months table (FR-016): prepared by the server for closed months, worked
/// out on this PC for the current one.
class EarnedMonth extends Equatable {
  const EarnedMonth({required this.month, required this.summary, required this.fromServer});

  /// The first day of the month.
  final DateTime month;
  final EarnedSummary summary;

  /// True for a month the server prepared (`growth_months`), false for the PC's own month.
  final bool fromServer;

  @override
  List<Object?> get props => <Object?>[month, summary, fromServer];
}

/// The card's two figures: the chosen period and since the start (spec US1, FR-008).
class EarnedCard extends Equatable {
  const EarnedCard({
    required this.period,
    this.sinceStart,
    this.startDate,
    this.preparedAt,
    this.sinceStartFromPc,
  });

  final EarnedSummary period;

  /// Null while the clinic has no start date.
  final EarnedSummary? sinceStart;
  final DateTime? startDate;

  /// When the server last prepared the closed months; null when none are prepared yet.
  final DateTime? preparedAt;

  /// The first day "since the start" was worked out on this PC (the server's months cover the days before it).
  final DateTime? sinceStartFromPc;

  @override
  List<Object?> get props => <Object?>[period, sinceStart, startDate, preparedAt, sinceStartFromPc];
}
