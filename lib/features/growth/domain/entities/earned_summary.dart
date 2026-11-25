import 'package:equatable/equatable.dart';

/// The three parts of "Synapse earned you" (specs/019 FR-009 to FR-012).
enum EarnedPart { ads, flowsNew, broughtBack }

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
enum MessageRate { ofTheMonth, lastMonth, missing }

/// "Synapse earned you" for one period: the parts, the total, and (reports.money_ads) what was spent.
class EarnedSummary extends Equatable {
  const EarnedSummary({
    required this.parts,
    required this.totalPeople,
    this.spendAdsMinor,
    this.messageCostMinor,
    this.messageUsdMicro = 0,
    this.messageRate = MessageRate.ofTheMonth,
  });

  final Map<EarnedPart, EarnedFigure> parts;

  /// Distinct people over the parts (one person in two parts counts once).
  final int totalPeople;
  final int? spendAdsMinor;

  /// Null when no USD rate exists yet ([messageRate] missing).
  final int? messageCostMinor;
  final int messageUsdMicro;
  final MessageRate messageRate;

  EarnedFigure part(EarnedPart p) => parts[p] ?? EarnedFigure.zero;

  int get totalMinor => parts.values.fold(0, (int a, EarnedFigure f) => a + f.amountMinor);

  bool get stillCounting => parts.values.any((EarnedFigure f) => f.stillCounting);

  /// The total after ad spend and message cost; null while a cost is unknown.
  int? get afterSpendMinor => spendAdsMinor == null || messageCostMinor == null
      ? null
      : totalMinor - spendAdsMinor! - messageCostMinor!;

  @override
  List<Object?> get props => <Object?>[
    parts,
    totalPeople,
    spendAdsMinor,
    messageCostMinor,
    messageUsdMicro,
    messageRate,
  ];
}
