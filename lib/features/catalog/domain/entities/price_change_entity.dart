import 'package:equatable/equatable.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';

/// Where a price change applies (research R8).
enum PriceScope {
  clinic('clinic'),
  branch('branch'),
  doctor('doctor');

  const PriceScope(this.value);

  final String value;

  static PriceScope fromValue(String? value) {
    for (final PriceScope s in PriceScope.values) {
      if (s.value == value) {
        return s;
      }
    }
    return PriceScope.clinic;
  }
}

/// One row of the price history: what the price was, what it became, who changed it and why.
class PriceChangeEntity extends Equatable {
  const PriceChangeEntity({
    required this.id,
    required this.itemId,
    required this.scope,
    required this.changedAt,
    this.oldPrice,
    this.newPrice,
    this.bulkId,
    this.note,
    this.changedByName,
  });

  final String id;
  final String itemId;
  final PriceScope scope;
  final Money? oldPrice;
  final Money? newPrice;
  final String? bulkId;
  final String? note;
  final DateTime changedAt;
  final String? changedByName;

  @override
  List<Object?> get props => <Object?>[
    id,
    itemId,
    scope,
    oldPrice,
    newPrice,
    bulkId,
    note,
    changedAt,
  ];

  static Money? money(int? minor, CurrencyCode currency) =>
      minor == null ? null : Money(minor, currency);
}
